################################################################################
# Master's thesis: Russian gas exposure and carbon intensity of electricity
# Script: 03_descriptives.R
# Purpose: Descriptive figures
#
# Input:  data/processed/final_panel.rds (02_build_panel.R)
# Output: output/figures/map_*.pdf/.png        maps of exposure and intensity
#         output/figures/country/<ISO3>.pdf/.png  one page per country
#
# Structure:
#   0. Setup: data, colours, map geometry
#   1. Maps (exposure, pre-war carbon intensity, change 2019 -> 2022)
#   2. Country page (template, run for one country until approved)
#
# Colours follow one rule per job: sequential (one hue, light -> dark) for
# magnitudes, diverging (blue - grey - red) for changes, a fixed categorical
# order for fuels (same fuel = same colour in every figure).
################################################################################


################################################################################
# 0. Setup
################################################################################

source("code/00_setup.R")
library(ggplot2)
library(sf)
library(rnaturalearth)
library(patchwork)

panel <- readRDS(file.path(dir_processed, "final_panel.rds"))
# Annual Eurostat-based Russian share of gas supply, 2015-2024 (descriptive)
eurostat_long <- readRDS(file.path(dir_processed, "gas_origin_eurostat_long.rds"))

dir_country <- file.path(dir_figures, "country")
dir.create(dir_country, showWarnings = FALSE)

# ---- Colours -----------------------------------------------------------------
col_text   <- "#0b0b0b"
col_text2  <- "#52514e"
col_grid   <- "#e4e3df"
col_nodata <- "#d9d8d4"   # countries outside the sample
col_border <- "#fcfcfb"   # thin light borders between countries

# Sequential blue (exposure), steps 100 -> 650
seq_blue   <- c("#cde2fb", "#9ec5f4", "#6da7ec", "#3987e5", "#256abf", "#104281")
# Sequential orange (carbon intensity level), light -> dark
seq_orange <- c("#fde6da", "#f8c2a6", "#f29b72", "#eb6834", "#c24d1f", "#8a3511")
# Diverging blue - grey - red (change; blue = fall, red = rise)
div_br     <- c("#104281", "#2a78d6", "#9ec5f4", "#f0efec", "#f4b8b7", "#e34948", "#a32524")

# Fuels: fixed categorical order, "Other" in neutral grey
fuel_cols <- c(Coal = "#2a78d6", Gas = "#eb6834", Nuclear = "#1baf7a",
               Hydro = "#eda100", `Wind & solar` = "#e87ba4", Other = "#b5b4ae")

theme_thesis <- function() {
  theme_minimal(base_size = 10) +
    theme(plot.title      = element_text(face = "bold", colour = col_text, size = 11),
          plot.subtitle   = element_text(colour = col_text2, size = 9),
          plot.caption    = element_text(colour = col_text2, size = 7.5, hjust = 0),
          plot.title.position   = "plot",
          plot.caption.position = "plot",
          axis.text       = element_text(colour = col_text2),
          axis.title      = element_text(colour = col_text2, size = 9),
          panel.grid.minor = element_blank(),
          panel.grid.major = element_line(colour = col_grid, linewidth = 0.3),
          legend.title    = element_text(colour = col_text2, size = 8.5),
          legend.text     = element_text(colour = col_text, size = 8))
}

save_fig <- function(plot, name, width, height, dir = dir_figures) {
  ggsave(file.path(dir, paste0(name, ".pdf")), plot, width = width, height = height)
  ggsave(file.path(dir, paste0(name, ".png")), plot, width = width, height = height,
         dpi = 200, bg = "white")
}

# ---- Map geometry ------------------------------------------------------------
# Natural Earth 1:50m; adm0_a3 is used because iso_a3 is -99 for France,
# Norway and Kosovo. Kosovo is KOS in Natural Earth and XKX in Ember.
# Projection: ETRS89 / LAEA Europe (EPSG:3035), the EU standard for maps.
europe <- ne_countries(scale = 50, returnclass = "sf") |>
  transmute(iso_3_code = ifelse(adm0_a3 == "KOS", "XKX", adm0_a3)) |>
  st_transform(3035)

map_xlim <- c(2.55e6, 7.45e6)
map_ylim <- c(1.35e6, 5.45e6)

# Label points: largest polygon's interior point (avoids labels in the sea
# for countries with islands, e.g. NOR, GRC, HRV)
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
  ifelse(lum < 0.45, "white", col_text)
}

# Country-level values for the maps (one row per country)
country_map_data <- panel |>
  group_by(iso_3_code) |>
  summarise(
    exposure_flow = first(exposure_flow),
    ci_pre  = mean(ci_gen[year %in% base_periods$main$years], na.rm = TRUE),
    ci_2019 = mean(ci_gen[year == 2019], na.rm = TRUE),
    ci_2022 = mean(ci_gen[year == 2022], na.rm = TRUE),
    n_pre   = sum(year %in% base_periods$main$years & !is.na(ci_gen)),
    n_2019  = sum(year == 2019 & !is.na(ci_gen)),
    .groups = "drop"
  ) |>
  mutate(
    ci_pre    = ifelse(n_pre  < 12, NA, ci_pre),     # e.g. XKX: no pre-war data
    ci_change = ifelse(n_2019 < 12, NA, ci_2022 - ci_2019)
  )

# Draws one choropleth. `bins` and `labels` define the classes; `pal` gives
# one colour per class; `text_dark` = classes light enough for dark labels.
draw_map <- function(var, breaks, labels, pal, title, subtitle, legend_title,
                     caption) {
  d <- europe |>
    left_join(country_map_data, by = "iso_3_code") |>
    mutate(cls = cut(.data[[var]], breaks = breaks, labels = labels,
                     include.lowest = TRUE, right = TRUE),
           cls = factor(ifelse(is.na(cls), "No data", as.character(cls)),
                        levels = c(labels, "No data")))
  lab <- label_points |>
    inner_join(st_drop_geometry(d) |> filter(cls != "No data") |> select(iso_3_code, cls),
               by = "iso_3_code") |>
    mutate(txt = text_on(pal[as.integer(cls)]))
  # Malta is too small to see at this scale: a dot marks it
  malta <- lab |> filter(iso_3_code == "MLT")

  ggplot() +
    geom_sf(data = d, aes(fill = cls), colour = col_border, linewidth = 0.25,
            show.legend = TRUE) +
    geom_sf(data = malta, aes(fill = cls), shape = 21, size = 2.2,
            colour = col_text2, stroke = 0.3, show.legend = FALSE) +
    geom_sf_text(data = lab |> filter(iso_3_code != "MLT"),
                 aes(label = iso_3_code, colour = txt),
                 size = 2.1, show.legend = FALSE) +
    scale_colour_identity() +
    scale_fill_manual(values = setNames(c(pal, col_nodata), c(labels, "No data")),
                      limits = c(labels, "No data"), drop = FALSE,
                      name = legend_title) +
    coord_sf(xlim = map_xlim, ylim = map_ylim, expand = FALSE, datum = NA) +
    labs(title = title, subtitle = subtitle, caption = caption) +
    theme_thesis() +
    theme(axis.title = element_blank(), axis.text = element_blank(),
          panel.grid.major = element_blank(),
          legend.position = "right",
          legend.key.size = unit(0.42, "cm"))
}


################################################################################
# 1. Maps
################################################################################

# ---- 1.1 Exposure (flow-based, main base period) -------------------------------
# Exposure = Russian share of gas supply x gas share of generation, 2017-2019.
# Classes chosen for the skewed distribution (median 0.03, max 0.34).
map_exposure <- draw_map(
  var    = "exposure_flow",
  breaks = c(-Inf, 0, 0.02, 0.05, 0.10, 0.20, Inf),
  labels = c("0", "0 - 0.02", "0.02 - 0.05", "0.05 - 0.10", "0.10 - 0.20", "> 0.20"),
  pal    = seq_blue,
  title  = "Exposure to Russian gas in power generation",
  subtitle = "Russian share of gas supply × gas share of generation, 2017–2019 (flow-based)",
  legend_title = "Exposure",
  caption = "Sources: IEA Gas Trade Flows, ENTSOG, Eurostat, Ember. 0 = no Russian gas or no gas generation (CYP, MNE, XKX: no gas network)."
)
save_fig(map_exposure, "map_exposure_flow", width = 7.5, height = 6.2)

# ---- 1.2 Carbon intensity before the war ---------------------------------------
map_ci_pre <- draw_map(
  var    = "ci_pre",
  breaks = c(-Inf, 100, 200, 300, 400, 600, Inf),
  labels = c("< 100", "100 - 200", "200 - 300", "300 - 400", "400 - 600", "> 600"),
  pal    = seq_orange,
  title  = "Carbon intensity of electricity before the war",
  subtitle = "Mean of monthly values, 2017–2019, gCO2e per kWh (lifecycle)",
  legend_title = "gCO2e/kWh",
  caption = "Source: Ember monthly electricity data. Kosovo: no data before 2022."
)
save_fig(map_ci_pre, "map_ci_pre", width = 7.5, height = 6.2)

# ---- 1.3 Change in carbon intensity, 2019 -> 2022 -------------------------------
map_ci_change <- draw_map(
  var    = "ci_change",
  breaks = c(-Inf, -100, -50, -10, 10, 50, 100, Inf),
  labels = c("< -100", "-100 to -50", "-50 to -10", "-10 to +10",
             "+10 to +50", "+50 to +100", "> +100"),
  pal    = div_br,
  title  = "Change in carbon intensity, 2019 to 2022",
  subtitle = "Annual mean 2022 minus annual mean 2019, gCO2e per kWh",
  legend_title = "Change",
  caption = "Source: Ember monthly electricity data. Blue = cleaner, red = dirtier. Countries without 12 months in 2019 not shown."
)
save_fig(map_ci_change, "map_ci_change_2019_2022", width = 7.5, height = 6.2)


################################################################################
# 2. Country page (template)
################################################################################
# One page per country with five panels:
#   A carbon intensity (monthly and 12-month mean), base period shaded
#   B Russian share of gas supply: flows (monthly) and Eurostat (annual)
#   C generation by fuel in TWh per year, with demand (shows demand changes)
#   D generation mix by fuel (annual shares)
#   E coal and gas generation (12-month mean, TWh)
# Missing generation by fuel is set to 0 here: Ember leaves out fuels a
# country does not use (e.g. nuclear in Austria).

event_date <- as.Date("2022-02-01")
base_from  <- as.Date(paste0(min(base_periods$main$years), "-01-01"))
base_to    <- as.Date(paste0(max(base_periods$main$years), "-12-31"))

roll12 <- function(x) as.numeric(stats::filter(x, rep(1 / 12, 12), sides = 2))

country_page <- function(iso, from = as.Date("2015-01-01"),
                         to = as.Date("2024-12-01")) {
  d <- panel |>
    filter(iso_3_code == iso, date >= from, date <= to) |>
    arrange(date) |>
    mutate(across(c(generation_t_wh_coal, generation_t_wh_gas,
                    generation_t_wh_nuclear, generation_t_wh_hydro,
                    generation_t_wh_wind, generation_t_wh_solar),
                  ~ coalesce(.x, 0)))
  stopifnot(nrow(d) > 0)

  info <- panel |>
    filter(main_sample | flow_sample) |>
    distinct(iso_3_code, geo, exposure_flow, exposure_eurostat,
             gas_share_gen_pre, ru_sup_flow_pre, ru_sup_eurostat_pre) |>
    mutate(rank = rank(-exposure_flow, ties.method = "min"), n = n()) |>
    filter(iso_3_code == iso)

  shade <- annotate("rect", xmin = base_from, xmax = base_to, ymin = -Inf, ymax = Inf,
                    fill = "#f0efec")
  war   <- geom_vline(xintercept = event_date, colour = col_text2,
                      linewidth = 0.4, linetype = "dashed")
  x_breaks <- seq(as.Date("2016-01-01"), to, by = "2 years")
  x_dates <- scale_x_date(breaks = x_breaks, date_labels = "%Y",
                          limits = c(from, to), expand = expansion(mult = 0.01))

  # A: carbon intensity
  pA <- ggplot(d, aes(date)) +
    shade + war +
    geom_line(aes(y = ci_gen), colour = "#9ec5f4", linewidth = 0.4) +
    geom_line(aes(y = roll12(ci_gen)), colour = "#256abf", linewidth = 0.9,
              na.rm = TRUE) +
    annotate("text", x = base_from + 30, y = Inf, label = "Base period",
             hjust = 0, vjust = 1.5, size = 2.6, colour = col_text2) +
    annotate("text", x = event_date + 30, y = Inf, label = "Invasion",
             hjust = 0, vjust = 1.5, size = 2.6, colour = col_text2) +
    x_dates +
    scale_y_continuous(limits = c(0, NA), expand = expansion(mult = c(0, 0.08))) +
    labs(title = "A  Carbon intensity of generation",
         subtitle = "Monthly (light) and 12-month centred mean (dark)",
         x = NULL, y = "gCO2e/kWh") +
    theme_thesis()

  # B: generation mix, annual shares
  mix <- d |>
    group_by(year) |>
    summarise(Coal = sum(generation_t_wh_coal), Gas = sum(generation_t_wh_gas),
              Nuclear = sum(generation_t_wh_nuclear), Hydro = sum(generation_t_wh_hydro),
              `Wind & solar` = sum(generation_t_wh_wind + generation_t_wh_solar),
              total = sum(generation_t_wh_total_generation), .groups = "drop") |>
    mutate(Other = pmax(total - Coal - Gas - Nuclear - Hydro - `Wind & solar`, 0)) |>
    tidyr::pivot_longer(c(Coal, Gas, Nuclear, Hydro, `Wind & solar`, Other),
                        names_to = "fuel", values_to = "twh") |>
    group_by(year) |>
    mutate(share = twh / sum(twh), fuel = factor(fuel, levels = names(fuel_cols))) |>
    ungroup()

  # Annual demand = generation + net imports (Ember "Demand"); a gap between
  # the bar top and the demand mark shows net imports (mark above) or net
  # exports (mark below)
  demand <- d |>
    group_by(year) |>
    summarise(demand = sum(generation_t_wh_demand), .groups = "drop")

  # C: generation mix in TWh, with demand
  pC <- ggplot(mix, aes(factor(year), twh)) +
    geom_col(aes(fill = fuel), width = 0.75, colour = "white", linewidth = 0.3) +
    geom_errorbar(data = demand, aes(x = factor(year), ymin = demand, ymax = demand,
                                     linetype = "Demand"),
                  inherit.aes = FALSE, width = 0.9, linewidth = 0.8, colour = col_text,
                  na.rm = TRUE) +
    scale_fill_manual(values = fuel_cols, name = NULL) +
    scale_linetype_manual(values = c(Demand = "solid"), name = NULL) +
    scale_y_continuous(expand = expansion(mult = c(0, 0.05))) +
    scale_x_discrete(breaks = as.character(seq(2015, 2024, 2))) +
    labs(title = "C  Generation by fuel",
         subtitle = "Annual generation (bars) and demand incl. net imports (line)",
         x = NULL, y = "TWh per year") +
    theme_thesis() +
    theme(panel.grid.major.x = element_blank())

  # D: generation mix, annual shares
  pB <- ggplot(mix, aes(factor(year), share, fill = fuel)) +
    geom_col(width = 0.75, colour = "white", linewidth = 0.3) +
    scale_fill_manual(values = fuel_cols, name = NULL) +
    scale_y_continuous(labels = scales::percent, expand = expansion(mult = c(0, 0.02))) +
    scale_x_discrete(breaks = as.character(seq(2015, 2024, 2))) +
    labs(title = "D  Generation mix",
         subtitle = "Share of annual generation by fuel", x = NULL, y = NULL) +
    theme_thesis() +
    theme(panel.grid.major.x = element_blank())

  # C: coal and gas generation
  cg <- d |>
    transmute(date, Coal = roll12(generation_t_wh_coal), Gas = roll12(generation_t_wh_gas)) |>
    tidyr::pivot_longer(-date, names_to = "fuel", values_to = "twh") |>
    filter(!is.na(twh))
  cg_lab <- cg |> group_by(fuel) |> slice_max(date, n = 1) |> ungroup()

  pE <- ggplot(cg, aes(date, twh, colour = fuel)) +
    shade + war +
    geom_line(linewidth = 0.9) +
    geom_text(data = cg_lab, aes(label = fuel), hjust = -0.15, size = 2.8,
              show.legend = FALSE) +
    scale_colour_manual(values = fuel_cols[c("Coal", "Gas")], guide = "none") +
    scale_x_date(breaks = x_breaks, date_labels = "%Y",
                 limits = c(from, to), expand = expansion(mult = c(0.01, 0.12))) +
    scale_y_continuous(limits = c(0, NA), expand = expansion(mult = c(0, 0.08))) +
    coord_cartesian(clip = "off") +
    labs(title = "E  Coal and gas generation",
         subtitle = "12-month centred mean of monthly generation",
         x = NULL, y = "TWh per month") +
    theme_thesis()

  # D: Russian share of gas supply, flows (monthly) and Eurostat (annual).
  # Eurostat has no usable monthly partner data (Data Cleaning Log Step 10),
  # so it enters as one level per calendar year. Countries whose Eurostat
  # origin data are wrong (eurostat_from_flow, e.g. AUT) show no Eurostat line.
  es <- eurostat_long |>
    filter(iso3 == iso, year >= year(from), year <= year(to),
           !iso %in% eurostat_from_flow) |>
    transmute(x0 = make_date(year, 1, 1), x1 = make_date(year, 12, 31),
              share = es_share_supply, series = "Eurostat (annual)")
  fl <- d |> transmute(date, share = ru_sup_flow_m, series = "Flows (monthly)")
  ser_cols <- c(`Flows (monthly)` = "#2a78d6", `Eurostat (annual)` = "#6250d6")

  pD <- ggplot() +
    shade + war +
    geom_line(data = fl, aes(date, share, colour = series), linewidth = 0.6,
              na.rm = TRUE) +
    geom_segment(data = es, aes(x = x0, xend = x1, y = share, yend = share,
                                colour = series),
                 linewidth = 1.3, lineend = "round", na.rm = TRUE) +
    scale_colour_manual(values = ser_cols, breaks = names(ser_cols), name = NULL) +
    x_dates +
    scale_y_continuous(labels = scales::percent, limits = c(0, 1),
                       expand = expansion(mult = c(0, 0.02))) +
    labs(title = "B  Russian share of gas supply",
         subtitle = if (iso %in% eurostat_from_flow)
           "Flows only: Eurostat reports no origin countries for this country"
         else "Physical flows (IEA, ENTSOG) and Eurostat formula (nrg_ti_gas)",
         x = NULL, y = NULL) +
    theme_thesis() +
    theme(legend.position = "inside", legend.position.inside = c(0.99, 0.99),
          legend.justification = c(1, 1),
          legend.background = element_rect(fill = "white", colour = NA),
          legend.key.width = unit(0.6, "cm"))

  header <- sprintf(
    "%s (%s)", info$geo, iso)
  sub <- sprintf(paste0(
    "Exposure %.3f (flows), %.3f (Eurostat); rank %d of %d  ·  ",
    "gas share of generation 2017–19: %.0f%%  ·  ",
    "Russian share of gas supply 2017–19: %.0f%% (flows), %.0f%% (Eurostat)"),
    info$exposure_flow, coalesce(info$exposure_eurostat, NA_real_), info$rank, info$n,
    100 * info$gas_share_gen_pre, 100 * info$ru_sup_flow_pre,
    100 * info$ru_sup_eurostat_pre)
  if (iso %in% eurostat_from_flow)
    sub <- paste0(sub, " (Eurostat value taken from flows)")

  ((pA | pD) / ((pC | pB) + plot_layout(guides = "collect")) / (pE | plot_spacer())) +
    plot_annotation(
      title = header, subtitle = sub,
      caption = "Shaded: base period 2017–2019. Dashed line: Russian invasion of Ukraine (Feb 2022). Sources: Ember, IEA Gas Trade Flows, ENTSOG, Eurostat.",
      theme = theme_thesis() + theme(plot.title = element_text(size = 14, face = "bold"))
    )
}

# Template run for one country; after approval: walk over all countries
example_country <- "DEU"
save_fig(country_page("AUT"), "AUT", width = 11, height = 10.5, dir = dir_country)  # check: no Eurostat line
save_fig(country_page(example_country), example_country, width = 11, height = 10.5,
         dir = dir_country)

# for (iso in sort(unique(panel$iso_3_code[panel$flow_sample]))) {
#   save_fig(country_page(iso), iso, width = 11, height = 10.5, dir = dir_country)
# }
