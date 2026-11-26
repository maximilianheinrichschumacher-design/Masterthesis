################################################################################
# Exploration: three styles for the pipeline map (2019 only, for choosing)
# Loads the data objects of code/03c_pipeline_maps.R (without writing its
# figures) and draws:
#   A  network: real routes, cross-border pipelines coloured, domestic light
#   B  countries + border pipelines: choropleth + cross-border pipelines only
#   C  schematic flow map: curved lines between countries, country circles
# Output: output/figures/pipelines/style_test/style_<A|B|C>_2019.png
################################################################################

ex <- parse("code/03c_pipeline_maps.R")
for (e in ex) {
  if (grepl("^pages <- list", paste(deparse(e), collapse = ""))) break
  eval(e, globalenv())
}

dir_test <- file.path(dir_pipes, "style_test")
dir.create(dir_test, showWarnings = FALSE)
yr <- 2019
sc_ru <- scale_colour_gradientn(colours = ru_cols, limits = c(0, 1), labels = scales::percent,
                                name = "Russian share\nof the gas", aesthetics = c("colour", "fill"),
                                guide = guide_colourbar(barheight = unit(30, "mm"),
                                                        barwidth = unit(3, "mm"), order = 1))
base_coord <- coord_sf(xlim = map_xlim, ylim = map_ylim, expand = FALSE, datum = NA, crs = 3035)
p_yr <- pipes_for_year(yr)

# Russian share of gas supply per country in 2019 (panel, flows)
supply_share <- readRDS(file.path(dir_processed, "final_panel.rds")) |>
  filter(year == yr) |>
  group_by(iso_3_code) |>
  summarise(ru_supply = mean(ru_sup_flow_m, na.rm = TRUE), .groups = "drop") |>
  mutate(ru_supply = ifelse(is.nan(ru_supply), NA, ru_supply))


################################################################################
# A  Network (refined current version)
################################################################################
# idle = data and ~0 flow (dashed); no data = background grey; netted
# two-way pairs = thin coloured line

cross_a <- p_yr$cross |>
  mutate(state = case_when(is.na(bcm) ~ "no data",
                           bcm >= idle_bcm ~ "active",
                           TRUE ~ "idle"))

style_a <- ggplot() +
  geom_sf(data = europe, fill = "#f7f7f5", colour = "#c9c9c4", linewidth = 0.25) +
  geom_sf(data = p_yr$domestic |> filter(is.na(ru_share)), colour = idle_col, linewidth = 0.15) +
  geom_sf(data = p_yr$domestic |> filter(!is.na(ru_share)), aes(colour = ru_share),
          linewidth = 0.18, alpha = 0.7) +
  geom_sf(data = p_yr$offshore |> filter(!is.na(ru_share)), aes(colour = ru_share), linewidth = 0.4) +
  geom_sf(data = cross_a |> filter(state == "no data"), colour = idle_col, linewidth = 0.2) +
  geom_sf(data = cross_a |> filter(state == "idle"), colour = "#9a9a9a",
          linewidth = 0.45, linetype = "22") +
  geom_sf(data = cross_a |> filter(state == "active") |> arrange(bcm_seg),
          aes(colour = ru_share, linewidth = pmin(bcm_seg, 60)), lineend = "butt") +
  sc_ru +
  scale_linewidth_continuous(range = c(0.5, 4.5), limits = c(0, 60), breaks = c(5, 20, 50),
                             name = "Cross-border flow\nbcm per year") +
  base_coord +
  labs(title = "A  Network: real routes, all pipelines coloured",
       subtitle = "Cross-border pipelines: colour = Russian share, width = flow. Domestic lines: Russian share of imports. Dashed: no flow; plain grey: no data") +
  theme_thesis_map()
save_thesis(style_a, "style_A_2019", width = 10, height = 8, dir = dir_test)


################################################################################
# B  Countries + border pipelines
################################################################################

ctry_b <- europe |> left_join(supply_share, by = "iso_3_code")

style_b <- ggplot() +
  geom_sf(data = ctry_b, aes(fill = ru_supply), colour = "white", linewidth = 0.3) +
  scale_fill_gradientn(colours = c("#eef1f4", "#f3dcc2", "#e2a874", "#c8742c", "#7a3f12"),
                       limits = c(0, 1), labels = scales::percent, na.value = "#ececea",
                       name = "Russian share\nof gas supply",
                       guide = guide_colourbar(barheight = unit(30, "mm"), barwidth = unit(3, "mm"),
                                               order = 1)) +
  geom_sf(data = pipes |> filter(type == "domestic"), colour = "white", linewidth = 0.15, alpha = 0.6) +
  ggnewscale::new_scale_colour() +
  geom_sf(data = cross_a |> filter(state == "active") |> arrange(bcm_seg),
          aes(colour = ru_share, linewidth = pmin(bcm_seg, 60)), lineend = "butt") +
  scale_colour_gradientn(colours = c("#3b75af", "#9dbbdc", "#c3a088", "#7a3f12", "#3d1f08"),
                         limits = c(0, 1), labels = scales::percent, name = "Russian share\nof the flow",
                         guide = guide_colourbar(barheight = unit(30, "mm"), barwidth = unit(3, "mm"),
                                                 order = 2)) +
  scale_linewidth_continuous(range = c(0.6, 5), limits = c(0, 60), breaks = c(5, 20, 50),
                             name = "Cross-border flow\nbcm per year") +
  base_coord +
  labs(title = "B  Countries + border pipelines",
       subtitle = "Countries: Russian share of gas supply. Lines: only pipelines that cross a border; colour = Russian share of the flow, width = flow") +
  theme_thesis_map()
save_thesis(style_b, "style_B_2019", width = 10, height = 8, dir = dir_test)


################################################################################
# C  Schematic flow map
################################################################################
# Country nodes at label points; exporters outside the map at their entry
# side (lon, lat). Curved line per country pair (net flow).

node_manual <- tibble::tribble(
  ~iso2, ~lon,  ~lat,
  "RU",  33.0,  56.5,
  "BY",  28.0,  53.5,
  "UA",  30.5,  49.0,
  "NO",   6.5,  60.0,
  "DZ",   3.0,  34.5,
  "LY",  14.0,  32.5,
  "TN",   9.5,  34.5,
  "MA",  -5.5,  34.5,
  "AZ",  38.0,  40.5,
  "TR",  33.0,  39.5,
  "GB",  -1.5,  52.8,
  "FR",   2.5,  46.8,
  "MD",  28.6,  47.2
)
node_xy <- st_as_sf(node_manual, coords = c("lon", "lat"), crs = 4326) |> st_transform(3035)
# Country points: interior point of the largest polygon
ctry_pts <- europe |>
  mutate(iso2 = countrycode::countrycode(iso_3_code, "iso3c", "iso2c", warn = FALSE),
         iso2 = ifelse(iso_3_code == "XKX", "XK", iso2)) |>
  filter(!is.na(iso2)) |>
  st_cast("POLYGON", warn = FALSE) |>
  mutate(area = st_area(geometry)) |>
  group_by(iso2) |>
  slice_max(area, n = 1, with_ties = FALSE) |>
  ungroup() |>
  mutate(geometry = st_point_on_surface(geometry))
ctry_xy <- cbind(st_drop_geometry(ctry_pts)["iso2"], st_coordinates(ctry_pts)) |>
  rename(cx = X, cy = Y)
nodes <- bind_rows(
  cbind(node_manual["iso2"], st_coordinates(node_xy)) |> rename(cx = X, cy = Y),
  ctry_xy |> mutate(iso2 = ifelse(iso2 == "UK", "GB", iso2)) |>
    filter(!iso2 %in% node_manual$iso2) |> rename(cx = cx, cy = cy)
)

flows_c <- pipe_pair |>
  filter(year == yr, bcm >= 1) |>
  mutate(to = ifelse(stringr::word(key, 1) == from, stringr::word(key, 2), stringr::word(key, 1))) |>
  left_join(nodes |> rename(from = iso2, x0 = cx, y0 = cy), by = "from") |>
  left_join(nodes |> rename(to = iso2, x1 = cx, y1 = cy), by = "to") |>
  filter(!is.na(x0), !is.na(x1)) |>
  arrange(bcm)

node_c <- nodes |>
  mutate(iso_3_code = countrycode::countrycode(ifelse(iso2 == "XK", "XK", iso2), "iso2c", "iso3c",
                                               warn = FALSE)) |>
  inner_join(supply_share, by = "iso_3_code") |>
  filter(!is.na(ru_supply))

style_c <- ggplot() +
  geom_sf(data = europe, fill = "#f7f7f5", colour = "#d6d6d1", linewidth = 0.25) +
  geom_curve(data = flows_c, aes(x = x0, y = y0, xend = x1, yend = y1,
                                 colour = ru_share, linewidth = pmin(bcm, 60)),
             curvature = 0.25, lineend = "round",
             arrow = arrow(length = unit(1.6, "mm"), type = "closed")) +
  geom_point(data = node_c, aes(cx, cy, fill = ru_supply), shape = 21, size = 3.2,
             colour = "white", stroke = 0.6) +
  sc_ru +
  scale_linewidth_continuous(range = c(0.3, 4), limits = c(0, 60), breaks = c(5, 20, 50),
                             name = "Flow\nbcm per year") +
  base_coord +
  labs(title = "C  Schematic flow map",
       subtitle = "Curved lines: net flow between two countries (≥ 1 bcm); colour = Russian share, width = flow. Dots: Russian share of the country's gas supply",
       x = NULL, y = NULL) +
  theme_thesis_map()
save_thesis(style_c, "style_C_2019", width = 10, height = 8, dir = dir_test)

cat("Style tests written to", dir_test, "\n")


################################################################################
# D  Schematic flows (C) on the real network, network coloured by Russian
#    share only (constant width)
################################################################################

style_d <- function(yr) {
  p <- pipes_for_year(yr)
  # background network: one width, colour = Russian share
  net_dom <- p$domestic
  net_x   <- p$cross |> mutate(ru_share = ifelse(!is.na(bcm) & bcm >= idle_bcm, ru_share, NA))
  net_off <- p$offshore
  net <- bind_rows(net_dom |> select(ru_share), net_x |> select(ru_share), net_off |> select(ru_share))

  supply_yr <- readRDS(file.path(dir_processed, "final_panel.rds")) |>
    filter(year == yr) |>
    group_by(iso_3_code) |>
    summarise(ru_supply = mean(ru_sup_flow_m, na.rm = TRUE), .groups = "drop") |>
    mutate(ru_supply = ifelse(is.nan(ru_supply), NA, ru_supply))

  # nodes: panel countries (Russian share of supply) + exporters outside
  outside <- tibble::tribble(~iso2, ~ru_supply,
                             "RU", 1, "BY", 1, "NO", 0, "DZ", 0, "LY", 0,
                             "TN", 0, "MA", 0, "AZ", 0, "UA", NA, "MD", NA)
  node_d <- nodes |>
    mutate(iso_3_code = countrycode::countrycode(iso2, "iso2c", "iso3c", warn = FALSE,
                                                 custom_match = c(XK = "XKX"))) |>
    left_join(supply_yr, by = "iso_3_code") |>
    left_join(outside |> rename(ru_out = ru_supply), by = "iso2") |>
    mutate(ru_supply = coalesce(ru_supply, ru_out),
           outside = iso2 %in% outside$iso2) |>
    filter(!is.na(ru_supply) | outside)

  # flows: shorten both ends so arrowheads stay visible next to the dots
  shrink <- 9e4
  fl <- pipe_pair |>
    filter(year == yr, bcm >= 1) |>
    mutate(to = ifelse(stringr::word(key, 1) == from, stringr::word(key, 2), stringr::word(key, 1))) |>
    left_join(nodes |> rename(from = iso2, x0 = cx, y0 = cy), by = "from") |>
    left_join(nodes |> rename(to = iso2, x1 = cx, y1 = cy), by = "to") |>
    filter(!is.na(x0), !is.na(x1)) |>
    mutate(d = sqrt((x1 - x0)^2 + (y1 - y0)^2),
           ux = (x1 - x0) / d, uy = (y1 - y0) / d,
           x0 = x0 + ux * shrink, y0 = y0 + uy * shrink,
           x1 = x1 - ux * shrink, y1 = y1 - uy * shrink) |>
    filter(d > 2.5 * shrink) |>
    arrange(bcm)

  total_ru <- pair_flows |>
    filter(year == yr, from %in% c("RU", "BY", "LNG_RU")) |>
    summarise(bcm = sum(mcm) / 1000) |> pull(bcm)

  ggplot() +
    geom_sf(data = europe, fill = "#f7f7f5", colour = "#d6d6d1", linewidth = 0.25) +
    geom_sf(data = net |> filter(is.na(ru_share)), colour = "#dedede", linewidth = 0.2) +
    geom_sf(data = net |> filter(!is.na(ru_share)), aes(colour = ru_share),
            linewidth = 0.25, alpha = 0.55) +
    geom_curve(data = fl, aes(x = x0, y = y0, xend = x1, yend = y1,
                              colour = ru_share, linewidth = pmin(bcm, 60)),
               curvature = 0.22, lineend = "butt",
               arrow = arrow(length = unit(2, "mm"), type = "closed")) +
    geom_point(data = node_d |> filter(!is.na(ru_supply)), aes(cx, cy, fill = ru_supply),
               shape = 21, size = 3.4, colour = "white", stroke = 0.7) +
    geom_point(data = node_d |> filter(is.na(ru_supply)), aes(cx, cy),
               shape = 21, size = 3.4, fill = "#d9d9d9", colour = "white", stroke = 0.7) +
    sc_ru +
    scale_linewidth_continuous(range = c(0.35, 5), limits = c(0, 60), breaks = c(5, 20, 50),
                               name = "Flow between\ncountries\nbcm per year") +
    base_coord +
    labs(title = sprintf("D  Gas flows between countries on the pipeline network, %d", yr),
         subtitle = sprintf(paste0("Curved lines: net flow between two countries (≥ 1 bcm), width = flow. ",
                                   "Network and dots coloured by Russian share. Russian gas into the region: %.0f bcm"),
                            total_ru),
         x = NULL, y = NULL) +
    theme_thesis_map()
}
for (y in c(2019, 2023)) save_thesis(style_d(y), sprintf("style_D_%d", y), width = 10, height = 8, dir = dir_test)
cat("Style D written\n")
