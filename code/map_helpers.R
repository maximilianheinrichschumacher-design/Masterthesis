################################################################################
# Master's thesis: Russian gas exposure and carbon intensity of electricity
# Script: map_helpers.R
# Purpose: Shared map building blocks for 3_describe/31_maps.R and 32_pipeline_maps.R:
#          country geometry (Natural Earth, EPSG:3035), label points, text
#          colour on fills, and draw_map() for one choropleth.
# Needs: sf, rnaturalearth, theme_thesis.R loaded.
################################################################################

# ---- Map geometry ------------------------------------------------------------
# Natural Earth 1:50m; adm0_a3 is used because iso_a3 is -99 for France,
# Norway and Kosovo. Kosovo is KOS in Natural Earth and XKX in Ember.
# Projection: ETRS89 / LAEA Europe (EPSG:3035), the EU standard for maps.
europe <- ne_countries(scale = 50, returnclass = "sf") |>
  transmute(iso_3_code = ifelse(adm0_a3 == "KOS", "XKX", adm0_a3)) |>
  st_transform(3035)

map_xlim <- c(2.55e6, 7.45e6)
map_ylim <- c(1.35e6, 5.45e6)

# Label points: largest polygon's interior point (avoids labels in the sea)
label_points <- europe |>
  st_cast("POLYGON", warn = FALSE) |>
  mutate(area = st_area(geometry)) |>
  group_by(iso_3_code) |>
  slice_max(area, n = 1, with_ties = FALSE) |>
  ungroup() |>
  mutate(geometry = st_point_on_surface(geometry)) |>
  select(iso_3_code)

# Hand-placed labels where the automatic point collides or falls on a thin
# coastal strip (lon, lat); LUX is too small for a label at this scale.
label_fix <- tibble::tribble(
  ~iso_3_code, ~lon, ~lat,
  "HRV", 16.3, 45.65,
  "MNE", 19.1, 42.75,
  "XKX", 21.0, 42.55,
  "BIH", 17.8, 44.25,
  "SVN", 14.8, 46.1,
  "BEL", 4.6,  50.65
)
label_points <- label_points |>
  filter(!iso_3_code %in% c(label_fix$iso_3_code, "LUX")) |>
  bind_rows(st_as_sf(label_fix, coords = c("lon", "lat"), crs = 4326) |>
              st_transform(3035))

# Text colour readable on a given fill: white on dark fills, black otherwise
text_on <- function(hex) {
  rgb <- grDevices::col2rgb(hex) / 255
  lum <- 0.2126 * rgb[1, ] + 0.7152 * rgb[2, ] + 0.0722 * rgb[3, ]
  ifelse(lum < 0.45, "white", th_col$ink)
}

# One choropleth: `breaks`/`labels` define the classes, `pal` one colour each
draw_map <- function(var, breaks, labels, pal, title, subtitle, legend_title,
                     caption, data = country_map_data, label_size = 2.1) {
  d <- europe |>
    left_join(data, by = "iso_3_code") |>
    mutate(cls = cut(.data[[var]], breaks = breaks, labels = labels,
                     include.lowest = TRUE, right = TRUE),
           cls = factor(ifelse(is.na(cls), "No data", as.character(cls)),
                        levels = c(labels, "No data")))
  lab <- label_points |>
    inner_join(st_drop_geometry(d) |> filter(cls != "No data") |> select(iso_3_code, cls),
               by = "iso_3_code") |>
    mutate(txt = text_on(pal[as.integer(cls)]))
  malta <- lab |> filter(iso_3_code == "MLT")   # too small: drawn as a dot

  ggplot() +
    geom_sf(data = d, aes(fill = cls), colour = "white", linewidth = 0.25,
            show.legend = TRUE) +
    geom_sf(data = malta, aes(fill = cls), shape = 21, size = 2.2,
            colour = th_col$ink3, stroke = 0.3, show.legend = FALSE) +
    geom_sf_text(data = lab |> filter(iso_3_code != "MLT"),
                 aes(label = iso_3_code, colour = txt),
                 size = label_size, family = th_font, show.legend = FALSE) +
    scale_colour_identity() +
    scale_fill_manual(values = setNames(c(pal, th_col$nodata), c(labels, "No data")),
                      limits = c(labels, "No data"), drop = FALSE,
                      name = legend_title) +
    coord_sf(xlim = map_xlim, ylim = map_ylim, expand = FALSE, datum = NA) +
    labs(title = title, subtitle = subtitle, caption = caption) +
    theme_thesis_map()
}

