################################################################################
# Master's thesis: Russian gas exposure and carbon intensity of electricity
# Script: 03_descriptives.R
# Purpose: Descriptive figures (style: code/theme_thesis.R, rules in
#          docs/figures_README.md)
#
# Input:  data/processed/final_panel.rds (02_build_panel.R)
#         data/processed/gas_origin_eurostat_long.rds (01_gas_origin_flows.R)
# Output: output/figures/map_*.pdf/.png             maps
#         output/figures/country/<ISO3>.pdf          two pages per country
#         output/figures/country/<ISO3>_p1/_p2.png   page previews
#
# Structure:
#   0. Setup: data, map geometry
#   1. Maps (exposure, pre-war carbon intensity, change 2019 -> 2022)
#   2. Country pages
#      Page 1 (overview 2015-2024)
#        A carbon intensity (monthly and 12-month mean)
#        B Russian share of gas supply: flows (monthly), Eurostat (annual)
#        C generation by fuel, TWh per year, with demand
#        D generation mix, shares per year
#        E coal and gas generation (12-month mean)
#      Page 2 (2022 in detail and weather)
#        F generation by fuel per month in 2022, with demand
#        G heating degree days per month: 2022 vs 2017-2019 mean
#        H heating degree days per month, 2015-2024
################################################################################


################################################################################
# 0. Setup
################################################################################

source("code/00_setup.R")
source("code/theme_thesis.R")
library(sf)
library(rnaturalearth)
library(patchwork)

panel <- readRDS(file.path(dir_processed, "final_panel.rds"))
# Annual Eurostat-based Russian share of gas supply, 2015-2024 (descriptive)
eurostat_long <- readRDS(file.path(dir_processed, "gas_origin_eurostat_long.rds"))

dir_country <- file.path(dir_figures, "country")
dir.create(dir_country, showWarnings = FALSE)

roll12 <- function(x) as.numeric(stats::filter(x, rep(1 / 12, 12), sides = 2))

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

# One choropleth: `breaks`/`labels` define the classes, `pal` one colour each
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
  malta <- lab |> filter(iso_3_code == "MLT")   # too small: drawn as a dot

  ggplot() +
    geom_sf(data = d, aes(fill = cls), colour = "white", linewidth = 0.25,
            show.legend = TRUE) +
    geom_sf(data = malta, aes(fill = cls), shape = 21, size = 2.2,
            colour = th_col$ink3, stroke = 0.3, show.legend = FALSE) +
    geom_sf_text(data = lab |> filter(iso_3_code != "MLT"),
                 aes(label = iso_3_code, colour = txt),
                 size = 2.1, family = th_font, show.legend = FALSE) +
    scale_colour_identity() +
    scale_fill_manual(values = setNames(c(pal, th_col$nodata), c(labels, "No data")),
                      limits = c(labels, "No data"), drop = FALSE,
                      name = legend_title) +
    coord_sf(xlim = map_xlim, ylim = map_ylim, expand = FALSE, datum = NA) +
    labs(title = title, subtitle = subtitle, caption = caption) +
    theme_thesis_map()
}


################################################################################
# 1. Maps
################################################################################

# ---- 1.1 Exposure (flow-based, main base period) -------------------------------
# Classes chosen for the skewed distribution (median 0.03, max 0.34).
map_exposure <- draw_map(
  var    = "exposure_flow",
  breaks = c(-Inf, 0, 0.02, 0.05, 0.10, 0.20, Inf),
  labels = c("0", "0 – 0.02", "0.02 – 0.05", "0.05 – 0.10", "0.10 – 0.20", "> 0.20"),
  pal    = th_seq_blue,
  title  = "Exposure to Russian gas in power generation",
  subtitle = "Russian share of gas supply × gas share of generation, 2017–2019 (flow-based)",
  legend_title = "Exposure",
  caption = "Sources: IEA Gas Trade Flows, ENTSOG, Eurostat, Ember. 0 = no Russian gas or no gas generation (CYP, MNE, XKX: no gas network)."
)
save_thesis(map_exposure, "map_exposure_flow", width = 7.5, height = 6.2)

# ---- 1.2 Carbon intensity before the war ---------------------------------------
map_ci_pre <- draw_map(
  var    = "ci_pre",
  breaks = c(-Inf, 100, 200, 300, 400, 600, Inf),
  labels = c("< 100", "100 – 200", "200 – 300", "300 – 400", "400 – 600", "> 600"),
  pal    = th_seq_ochre,
  title  = "Carbon intensity of electricity before the war",
  subtitle = "Mean of monthly values, 2017–2019, gCO2e per kWh (lifecycle)",
  legend_title = "gCO2e/kWh",
  caption = "Source: Ember monthly electricity data. Kosovo: no data before 2022."
)
save_thesis(map_ci_pre, "map_ci_pre", width = 7.5, height = 6.2)

# ---- 1.3 Change in carbon intensity, 2019 -> 2022 -------------------------------
map_ci_change <- draw_map(
  var    = "ci_change",
  breaks = c(-Inf, -100, -50, -10, 10, 50, 100, Inf),
  labels = c("< −100", "−100 to −50", "−50 to −10", "−10 to +10",
             "+10 to +50", "+50 to +100", "> +100"),
  pal    = th_div,
  title  = "Change in carbon intensity, 2019 to 2022",
  subtitle = "Annual mean 2022 minus annual mean 2019, gCO2e per kWh",
  legend_title = "Change",
  caption = "Source: Ember monthly electricity data. Blue = cleaner, orange = dirtier. Countries without 12 months in 2019 not shown."
)
save_thesis(map_ci_change, "map_ci_change_2019_2022", width = 7.5, height = 6.2)


################################################################################
# 2. Country pages
################################################################################
# Missing generation by fuel is 0 in the panel already (02_build_panel.R
# section 3.1b); coalesce() only guards months without Ember data.

month_lab <- c("J", "F", "M", "A", "M", "J", "J", "A", "S", "O", "N", "D")

# Annual or monthly generation by fuel in long form, plus demand
fuel_long <- function(d, by) {
  d |>
    group_by(across(all_of(by))) |>
    summarise(Coal = sum(generation_t_wh_coal), Gas = sum(generation_t_wh_gas),
              Nuclear = sum(generation_t_wh_nuclear), Hydro = sum(generation_t_wh_hydro),
              `Wind & solar` = sum(generation_t_wh_wind + generation_t_wh_solar),
              total  = sum(generation_t_wh_total_generation),
              demand = sum(generation_t_wh_demand), .groups = "drop") |>
    mutate(Other = pmax(total - Coal - Gas - Nuclear - Hydro - `Wind & solar`, 0)) |>
    tidyr::pivot_longer(all_of(names(fuel_cols)), names_to = "fuel", values_to = "twh") |>
    mutate(fuel = factor(fuel, levels = names(fuel_cols)))
}

# Stacked generation bars with a demand mark per bar
gen_bars <- function(long, x, x_breaks = waiver(), x_labels = waiver()) {
  dem <- long |> distinct(.data[[x]], demand)
  ggplot(long, aes(factor(.data[[x]]), twh)) +
    geom_col(aes(fill = fuel), width = 0.72, colour = "white", linewidth = 0.3) +
    geom_errorbar(data = dem, aes(x = factor(.data[[x]]), ymin = demand, ymax = demand,
                                  linetype = "Demand"),
                  inherit.aes = FALSE, width = 0.9, linewidth = 0.7, colour = th_col$ink) +
    scale_fill_manual(values = fuel_cols) +
    scale_linetype_manual(values = c(Demand = "solid")) +
    scale_x_discrete(breaks = x_breaks, labels = x_labels) +
    scale_y_continuous(expand = expansion(mult = c(0, 0.04)))
}

country_pages <- function(iso, from = as.Date("2015-01-01"),
                          to = as.Date("2024-12-01"), focus_year = 2022) {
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

  x_dates <- scale_x_date(breaks = seq(as.Date("2016-01-01"), to, by = "2 years"),
                          date_labels = "%Y", limits = c(from, to),
                          expand = expansion(mult = 0.01))
  year_breaks <- as.character(seq(2015, 2024, 2))

  # ---- Page 1 ----------------------------------------------------------------
  pA <- ggplot(d, aes(date)) +
    layer_base_period() + layer_invasion() +
    geom_line(aes(y = ci_gen), colour = th_col$line_raw, linewidth = 0.4) +
    geom_line(aes(y = roll12(ci_gen)), colour = th_col$line, linewidth = 0.9, na.rm = TRUE) +
    annotate("text", x = base_from + 40, y = Inf, label = "Base period", hjust = 0,
             vjust = 1.5, size = 2.7, colour = th_col$ink3, family = th_font) +
    annotate("text", x = event_date + 40, y = Inf, label = "Invasion", hjust = 0,
             vjust = 1.5, size = 2.7, colour = th_col$ink3, family = th_font) +
    x_dates +
    scale_y_continuous(limits = c(0, NA), expand = expansion(mult = c(0, 0.08))) +
    labs(title = "A  Carbon intensity of generation",
         subtitle = "gCO2e/kWh; monthly (grey) and 12-month centred mean (black)",
         x = NULL, y = NULL) +
    theme_thesis()

  # Eurostat has no usable monthly partner data, so it enters as one level per
  # year; countries with wrong Eurostat origin data (AUT) show flows only.
  es <- eurostat_long |>
    filter(iso3 == iso, year >= year(from), year <= year(to),
           !iso %in% eurostat_from_flow) |>
    transmute(x0 = make_date(year, 1, 1), x1 = make_date(year, 12, 31),
              share = es_share_supply)
  pB <- ggplot() +
    layer_base_period() + layer_invasion() +
    geom_line(data = d, aes(date, ru_sup_flow_m, colour = "Flows (monthly)"),
              linewidth = 0.6, na.rm = TRUE) +
    geom_segment(data = es, aes(x = x0, xend = x1, y = share, yend = share,
                                colour = "Eurostat (annual)"),
                 linewidth = 1.3, lineend = "butt", na.rm = TRUE) +
    scale_colour_manual(values = c(`Flows (monthly)` = th_col$flows,
                                   `Eurostat (annual)` = th_col$eurostat),
                        breaks = c("Flows (monthly)", "Eurostat (annual)")) +
    x_dates +
    scale_y_continuous(labels = scales::percent, limits = c(0, 1),
                       expand = expansion(mult = c(0, 0.02))) +
    labs(title = "B  Russian share of gas supply",
         subtitle = if (iso %in% eurostat_from_flow)
           "Flows only: Eurostat reports no origin countries for this country"
         else "Physical flows (IEA, ENTSOG) and Eurostat formula (nrg_ti_gas, nrg_te_gas, nrg_cb_gas)",
         x = NULL, y = NULL) +
    theme_thesis() + legend_inside(0.99, 0.99)

  annual <- fuel_long(d, "year")
  pC <- gen_bars(annual, "year", x_breaks = year_breaks) +
    labs(title = "C  Generation by fuel",
         subtitle = "TWh per year; black mark = demand incl. net imports",
         x = NULL, y = NULL) +
    theme_thesis()

  pD <- ggplot(annual |> group_by(year) |> mutate(share = twh / sum(twh)) |> ungroup(),
               aes(factor(year), share, fill = fuel)) +
    geom_col(width = 0.72, colour = "white", linewidth = 0.3) +
    scale_fill_manual(values = fuel_cols) +
    scale_x_discrete(breaks = year_breaks) +
    scale_y_continuous(labels = scales::percent, expand = expansion(mult = c(0, 0.02))) +
    labs(title = "D  Generation mix", subtitle = "Share of annual generation",
         x = NULL, y = NULL) +
    theme_thesis()

  cg <- d |>
    transmute(date, Coal = roll12(generation_t_wh_coal), Gas = roll12(generation_t_wh_gas)) |>
    tidyr::pivot_longer(-date, names_to = "fuel", values_to = "twh") |>
    filter(!is.na(twh))
  cg_lab <- cg |> group_by(fuel) |> slice_max(date, n = 1) |> ungroup()
  pE <- ggplot(cg, aes(date, twh, colour = fuel)) +
    layer_base_period() + layer_invasion() +
    geom_line(linewidth = 0.9) +
    geom_text(data = cg_lab, aes(label = fuel), hjust = -0.15, size = 3,
              family = th_font, show.legend = FALSE) +
    scale_colour_manual(values = fuel_cols[c("Coal", "Gas")], guide = "none") +
    scale_x_date(breaks = seq(as.Date("2016-01-01"), to, by = "2 years"), date_labels = "%Y",
                 limits = c(from, to), expand = expansion(mult = c(0.01, 0.12))) +
    scale_y_continuous(limits = c(0, NA), expand = expansion(mult = c(0, 0.08))) +
    coord_cartesian(clip = "off") +
    labs(title = "E  Coal and gas generation",
         subtitle = "TWh per month, 12-month centred mean", x = NULL, y = NULL) +
    theme_thesis()

  header <- sprintf("%s (%s)", info$geo, iso)
  sub <- sprintf(paste0(
    "Exposure %.3f (flows), %.3f (Eurostat); rank %d of %d  ·  ",
    "gas share of generation 2017–19: %.0f%%  ·  ",
    "Russian share of gas supply 2017–19: %.0f%% (flows), %.0f%% (Eurostat)"),
    info$exposure_flow, coalesce(info$exposure_eurostat, NA_real_), info$rank, info$n,
    100 * info$gas_share_gen_pre, 100 * info$ru_sup_flow_pre,
    100 * info$ru_sup_eurostat_pre)
  if (iso %in% eurostat_from_flow)
    sub <- paste0(sub, " (Eurostat value taken from flows)")
  page_annotation <- function(caption) plot_annotation(
    title = header, subtitle = sub, caption = caption,
    theme = theme_thesis() + theme(plot.title = element_text(size = 16, face = "bold"),
                                   plot.subtitle = element_text(size = 9.5)))

  page1 <- (pA | pB) / ((pC | pD) + plot_layout(guides = "collect")) / (pE | plot_spacer()) +
    page_annotation("Shaded: base period 2017–2019. Dashed line: Russian invasion of Ukraine (Feb 2022). Sources: Ember, IEA Gas Trade Flows, ENTSOG, Eurostat.")

  # ---- Page 2 ----------------------------------------------------------------
  d_focus <- d |> filter(year == focus_year)
  monthly_focus <- fuel_long(d_focus, "month")
  pF <- gen_bars(monthly_focus, "month", x_labels = month_lab) +
    labs(title = sprintf("F  Generation by fuel in %d", focus_year),
         subtitle = "TWh per month; black mark = demand incl. net imports",
         x = NULL, y = NULL) +
    theme_thesis()

  hdd_base <- d |>
    filter(year %in% base_periods$main$years) |>
    group_by(month) |>
    summarise(hdd = mean(hdd, na.rm = TRUE), .groups = "drop")
  pG <- ggplot(d_focus, aes(factor(month), hdd)) +
    geom_col(aes(fill = as.character(focus_year)), width = 0.65) +
    geom_errorbar(data = hdd_base, aes(x = factor(month), ymin = hdd, ymax = hdd,
                                       linetype = "2017–2019 mean"),
                  inherit.aes = FALSE, width = 0.85, linewidth = 0.7, colour = th_col$base) +
    scale_fill_manual(values = setNames(th_col$current, as.character(focus_year))) +
    scale_linetype_manual(values = c(`2017–2019 mean` = "solid")) +
    scale_x_discrete(labels = month_lab) +
    scale_y_continuous(expand = expansion(mult = c(0, 0.05))) +
    labs(title = sprintf("G  Heating degree days in %d", focus_year),
         subtitle = "Per month; black mark = mean of the same month in 2017–2019",
         x = NULL, y = NULL) +
    theme_thesis() + legend_inside(0.5, 0.99)

  pH <- ggplot(d, aes(date, hdd)) +
    layer_base_period() + layer_invasion() +
    geom_line(colour = th_col$line, linewidth = 0.5, na.rm = TRUE) +
    x_dates +
    scale_y_continuous(limits = c(0, NA), expand = expansion(mult = c(0, 0.05))) +
    labs(title = "H  Heating degree days, 2015–2024", subtitle = "Per month",
         x = NULL, y = NULL) +
    theme_thesis()

  page2 <- ((pF | pG) + plot_layout(widths = c(1.25, 1))) / pH +
    plot_layout(heights = c(1.2, 1)) +
    page_annotation("Heating degree days: ERA5 energy indicators (Copernicus C3S), country level. Generation and demand: Ember.")

  list(page1, page2)
}

# Template run; after approval: walk over all countries (commented loop below)
for (iso in c("DEU", "AUT")) {
  save_thesis_pages(country_pages(iso), iso, width = 11, height = 10.5, dir = dir_country)
}

# for (iso in sort(unique(panel$iso_3_code[panel$flow_sample]))) {
#   save_thesis_pages(country_pages(iso), iso, width = 11, height = 10.5, dir = dir_country)
# }
