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
              Wind = sum(generation_t_wh_wind), Solar = sum(generation_t_wh_solar),
              total  = sum(generation_t_wh_total_generation),
              demand = sum(generation_t_wh_demand), .groups = "drop") |>
    mutate(Other = pmax(total - Coal - Gas - Nuclear - Hydro - Wind - Solar, 0)) |>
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
  # Every second year; every year for short series (e.g. XKX from 2022)
  yrs_data <- sort(unique(d$year[!is.na(d$ci_gen)]))
  year_breaks <- as.character(if (length(yrs_data) <= 5) yrs_data else seq(2015, 2024, 2))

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
  # Label only fuels that were generated (CHE, XKX: labels would overlap at 0)
  cg_zero <- cg |> group_by(fuel) |> summarise(none = all(twh == 0)) |>
    filter(none) |> pull(fuel)
  cg_lab <- cg |> filter(!fuel %in% cg_zero) |>
    group_by(fuel) |> slice_max(date, n = 1) |> ungroup()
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
         subtitle = paste0("TWh per month, 12-month centred mean",
                           if (length(cg_zero) > 0)
                             paste0("; no ", tolower(paste(cg_zero, collapse = " or ")),
                                    " generation")),
         x = NULL, y = NULL) +
    theme_thesis()

  header <- sprintf("%s (%s)", info$geo, iso)
  # Missing values print as "n/a" (CHE: no Eurostat; XKX: no pre-war data)
  num <- function(x, digits) ifelse(is.na(x), "n/a", formatC(x, format = "f", digits = digits))
  pct <- function(x) ifelse(is.na(x), "n/a", paste0(round(100 * x), "%"))
  sub <- paste0(
    "Exposure ", num(info$exposure_flow, 3), " (flows), ",
    num(info$exposure_eurostat, 3), " (Eurostat); rank ", info$rank, " of ", info$n, "  ·  ",
    "gas share of generation 2017–19: ", pct(info$gas_share_gen_pre), "  ·  ",
    "Russian share of gas supply 2017–19: ", pct(info$ru_sup_flow_pre), " (flows), ",
    pct(info$ru_sup_eurostat_pre), " (Eurostat)")
  if (iso %in% eurostat_from_flow)
    sub <- sub("\\(Eurostat\\)$", "(Eurostat = flows)", sub)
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

# All panel countries (23 Nov 2026): one PDF + PNG previews per country, and
# all pages in one file for the appendix (alphabetical by ISO-3 code).
# Countries with short series (XKX from 2022, BIH from 2019, HRV, LUX, TUR,
# MKD, MLT, SRB) show gaps; a failing country is reported, not fatal.
country_list <- sort(unique(panel$iso_3_code[panel$flow_sample]))
all_pages <- list()
for (iso in country_list) {
  pages <- tryCatch(country_pages(iso), error = function(e) {
    message("Country page failed for ", iso, ": ", conditionMessage(e)); NULL
  })
  if (is.null(pages)) next
  save_thesis_pages(pages, iso, width = 11, height = 10.5, dir = dir_country)
  all_pages <- c(all_pages, pages)
}
grDevices::cairo_pdf(file.path(dir_country, "all_countries.pdf"), width = 11,
                     height = 10.5, onefile = TRUE, family = th_font)
for (p in all_pages) print(p)
grDevices::dev.off()
cat("Country pages written:", length(all_pages) / 2, "of", length(country_list), "\n")


################################################################################
# 3. Cross-country descriptives by exposure group (focal country highlighted)
################################################################################
# Exposure groups: thirds of the main sample by exposure_flow (2017-2019).
# Group lines are unweighted means over countries (each country counts once).
# Quarterly values, as planned for the main event study.
#   Fig 4  Russian share of gas supply by group (did the shock hit as expected?)
#   Fig 5  carbon intensity, deviation from each country's 2017-2019 mean of
#          the same calendar month (removes seasons and country levels)
#   Fig 6  change in carbon intensity (2022 vs 2017-2019) against exposure

library(ggrepel)

grp <- panel |>
  filter(main_sample) |>
  distinct(iso_3_code, geo, exposure_flow) |>
  mutate(group = cut(exposure_flow,
                     breaks = quantile(exposure_flow, c(0, 1/3, 2/3, 1)),
                     labels = names(th_group_cols), include.lowest = TRUE))
grp_ranges <- grp |> group_by(group) |>
  summarise(n = n(), lo = min(exposure_flow), hi = max(exposure_flow), .groups = "drop")
grp_label <- with(grp_ranges, setNames(
  sprintf("%s (n = %d, %.3f–%.3f)", group, n, lo, hi), group))

# Group lines use a balanced sample, so countries entering or leaving do not
# move the averages: from 2017 (start of the base period), without the
# short-pre-period countries (BIH, HRV, LUX, TUR, XKX). Fig 4 additionally
# needs a flow value in every quarter (drops e.g. EST, LVA, NOR, MLT, whose
# monthly flows are missing or unreliable, and countries with flow gaps).
fig_from <- as.Date("2017-01-01"); fig_to <- as.Date("2024-12-01")

dq <- panel |>
  filter(main_sample, !short_pre, date >= fig_from, date <= fig_to) |>
  inner_join(grp |> select(iso_3_code, group), by = "iso_3_code") |>
  group_by(iso_3_code, month) |>
  mutate(ci_dev = ci_gen - mean(ci_gen[year %in% base_periods$main$years], na.rm = TRUE)) |>
  ungroup() |>
  mutate(quarter = floor_date(date, "quarter"))
n_quarters <- n_distinct(dq$quarter)

# Quarterly country values; keep countries observed in every quarter
country_quarters <- function(var) {
  dq |>
    group_by(iso_3_code, group, quarter) |>
    summarise(v = mean(.data[[var]], na.rm = TRUE), .groups = "drop") |>
    filter(is.finite(v)) |>
    group_by(iso_3_code) |>
    filter(n() == n_quarters) |>
    ungroup()
}

# Quarterly group means plus the focal country as its own series
group_series <- function(var, focal) {
  cq <- country_quarters(var)
  by_group <- cq |>
    group_by(group, quarter) |>
    summarise(v = mean(v), n = n_distinct(iso_3_code), .groups = "drop") |>
    mutate(series = as.character(group))
  foc <- dq |>
    filter(iso_3_code == focal) |>
    group_by(quarter) |>
    summarise(v = mean(.data[[var]], na.rm = TRUE), .groups = "drop") |>
    mutate(series = focal, n = 1L)
  out <- bind_rows(by_group, foc) |> filter(is.finite(v))
  attr(out, "countries") <- sort(unique(cq$iso_3_code))
  out
}

group_plot <- function(s, focal, title, subtitle, y_scale) {
  cols <- c(th_group_cols, setNames(th_focal, focal))
  ends <- s |> group_by(series) |> slice_max(quarter, n = 1) |> ungroup() |>
    mutate(lab = ifelse(series == focal, grp$geo[grp$iso_3_code == focal],
                        sprintf("%s (n = %d)", series, n)))
  ggplot(s, aes(quarter, v, colour = series)) +
    layer_base_period() + layer_invasion() +
    geom_hline(yintercept = 0, colour = th_col$ink3, linewidth = 0.3) +
    geom_line(data = filter(s, series != focal), linewidth = 0.9) +
    geom_line(data = filter(s, series == focal), linewidth = 1.1) +
    geom_point(data = filter(s, series == focal), size = 1.3) +
    geom_text_repel(data = ends, aes(label = lab), direction = "y", hjust = 0,
                    nudge_x = 60, segment.colour = NA, size = 3.2, family = th_font,
                    show.legend = FALSE) +
    scale_colour_manual(values = cols, guide = "none") +
    scale_x_date(breaks = seq(fig_from, fig_to, by = "1 year"), date_labels = "%Y",
                 expand = expansion(mult = c(0.01, 0.16))) +
    y_scale +
    coord_cartesian(clip = "off") +
    labs(title = title, subtitle = subtitle, x = NULL, y = NULL) +
    theme_thesis()
}

group_figures <- function(focal = "DEU") {
  # Fig 4
  p4 <- group_plot(group_series("ru_sup_flow_m", focal), focal,
    title = "Russian share of gas supply by exposure group",
    subtitle = "Quarterly mean of monthly shares (physical flows); groups = thirds of exposure 2017–2019",
    y_scale = scale_y_continuous(labels = scales::percent, limits = c(0, 1),
                                 expand = expansion(mult = c(0, 0.02))))

  # Fig 5
  p5 <- group_plot(group_series("ci_dev", focal), focal,
    title = "Carbon intensity relative to the base period",
    subtitle = "gCO2e/kWh, deviation from each country's 2017–2019 mean of the same calendar month; quarterly means",
    y_scale = scale_y_continuous(expand = expansion(mult = 0.05)))

  # Fig 6
  chg <- panel |>
    filter(main_sample) |>
    group_by(iso_3_code, geo) |>
    summarise(exposure = first(exposure_flow),
              ci_base = mean(ci_gen[year %in% base_periods$main$years], na.rm = TRUE),
              ci_2022 = mean(ci_gen[year == 2022], na.rm = TRUE),
              n_base  = sum(year %in% base_periods$main$years & !is.na(ci_gen)),
              .groups = "drop") |>
    filter(n_base >= 12) |>
    mutate(change = ci_2022 - ci_base, focal = iso_3_code == focal) |>
    left_join(grp |> select(iso_3_code, group), by = "iso_3_code")
  fit <- lm(change ~ exposure, data = chg)
  r   <- cor(chg$exposure, chg$change)
  p6 <- ggplot(chg, aes(exposure, change)) +
    geom_hline(yintercept = 0, colour = th_col$ink3, linewidth = 0.3) +
    geom_smooth(method = "lm", formula = y ~ x, se = TRUE, colour = th_col$ink3,
                fill = th_col$shade, linewidth = 0.6, linetype = "dashed") +
    geom_point(data = filter(chg, !focal), aes(colour = group), size = 2.3) +
    geom_point(data = filter(chg, focal), colour = th_focal, size = 3.2) +
    geom_text_repel(aes(label = iso_3_code, fontface = ifelse(focal, "bold", "plain")),
                    size = 2.9, family = th_font, colour = th_col$ink2,
                    min.segment.length = 0.2, segment.colour = "#bbbbbb",
                    max.overlaps = 30, seed = 1) +
    scale_colour_manual(values = th_group_cols, labels = grp_label) +
    scale_x_continuous(expand = expansion(mult = c(0.02, 0.05))) +
    labs(title = "Change in carbon intensity against exposure",
         subtitle = sprintf(paste0("gCO2e/kWh, mean 2022 minus mean 2017–2019; dashed: linear fit ",
                                   "(slope %.0f per unit of exposure, correlation %.2f, n = %d)"),
                            coef(fit)[2], r, nrow(chg)),
         x = "Exposure 2017–2019 (flows)", y = NULL) +
    theme_thesis() + legend_inside(0.99, 0.99)

  list(p4 = p4, p5 = p5, p6 = p6)
}

gf <- group_figures("DEU")
cap_groups <- function(countries) str_wrap(paste0(
  "Groups: thirds of the 35 main-sample countries by exposure (flows), 2017–2019; lines are unweighted means over the ",
  length(countries), " countries observed in every quarter (", paste(countries, collapse = ", "),
  "). Shaded: base period; dashed line: invasion. Sources: Ember, IEA Gas Trade Flows, ENTSOG, Eurostat."), 170)
save_thesis(gf$p4 + labs(caption = cap_groups(attr(gf$p4$data, "countries"))),
            "fig4_russian_share_groups", width = 8.5, height = 4.9)
save_thesis(gf$p5 + labs(caption = cap_groups(attr(gf$p5$data, "countries"))),
            "fig5_ci_deviation_groups", width = 8.5, height = 4.9)
save_thesis(gf$p6 + labs(caption = "Countries with at least 12 months in 2017–2019. Sources: Ember, IEA Gas Trade Flows, ENTSOG, Eurostat."),
            "fig6_ci_change_vs_exposure", width = 8, height = 5.6)


################################################################################
# 4. Cut off vs. kept supply among exposed countries (Fig 8)
################################################################################
# Exposure (E_i) is the assigned dose; how much Russian gas a country actually
# lost differs a lot. Among countries with above-median exposure, split by
# what happened after the invasion:
#   Cut off      Russian share >= 30% in 2017-2019 and < 10% in 2023-2024 (flows)
#   Kept supply  Russian share still >= 10% in 2023-2024 (CZE: near 0 in 2023,
#                back to ~26% in 2024, so it counts as kept)
# Excluded: LTU (flow series attributes Kaliningrad transit to Lithuania and
# ends in April 2023; Lithuania stopped Russian imports in April 2022), and
# countries without monthly flows (LVA). Rule-based, descriptive only:
# the split is an outcome of the war, not a treatment assignment.
#   Panel A  Russian share of gas supply per country, by status
#   Panel B  carbon intensity deviation: cut off vs. kept vs. lowest exposure third

status_tab <- panel |>
  filter(main_sample) |>
  group_by(iso_3_code, geo) |>
  summarise(exposure = first(exposure_flow),
            ru_base  = mean(ru_sup_flow_m[year %in% base_periods$main$years], na.rm = TRUE),
            ru_post  = mean(ru_sup_flow_m[year %in% 2023:2024], na.rm = TRUE),
            .groups = "drop") |>
  filter(exposure > median(exposure), iso_3_code != "LTU", is.finite(ru_post)) |>
  mutate(status = case_when(ru_base >= 0.30 & ru_post < 0.10 ~ "Cut off",
                            ru_post >= 0.10                  ~ "Kept supply")) |>
  filter(!is.na(status)) |>
  arrange(status, desc(exposure))
print(status_tab, n = Inf)

status_cols <- c("Cut off" = th_focal, "Kept supply" = th_group_cols[["High"]],
                 "Low exposure" = th_group_cols[["Low"]])

# Panel A: quarterly Russian share per country (2017-2024, all available quarters)
sa <- panel |>
  filter(date >= fig_from, date <= fig_to) |>
  inner_join(status_tab |> select(iso_3_code, status), by = "iso_3_code") |>
  mutate(quarter = floor_date(date, "quarter")) |>
  group_by(iso_3_code, status, quarter) |>
  summarise(v = mean(ru_sup_flow_m, na.rm = TRUE), .groups = "drop") |>
  mutate(v = ifelse(is.finite(v), v, NA_real_)) |>
  # explicit NA for missing quarters, so lines break at gaps
  tidyr::complete(tidyr::nesting(iso_3_code, status), quarter)
sa_ends <- sa |> filter(!is.na(v)) |> group_by(iso_3_code) |>
  slice_max(quarter, n = 1) |> ungroup()

p8a <- ggplot(sa, aes(quarter, v, group = iso_3_code, colour = status)) +
  layer_base_period() + layer_invasion() +
  geom_line(linewidth = 0.6, alpha = 0.85) +
  geom_line(data = filter(sa, iso_3_code == "DEU"), linewidth = 1.2) +
  geom_text_repel(data = sa_ends, aes(label = iso_3_code), direction = "y", hjust = 0,
                  nudge_x = 120, segment.colour = "#bbbbbb", segment.size = 0.25,
                  box.padding = 0.15, min.segment.length = 0, max.overlaps = Inf,
                  xlim = c(as.Date("2025-01-01"), NA),
                  size = 2.8, family = th_font, show.legend = FALSE, seed = 1) +
  facet_wrap(~status) +
  scale_colour_manual(values = status_cols, guide = "none") +
  scale_x_date(breaks = seq(fig_from, fig_to, by = "2 years"), date_labels = "%Y",
               expand = expansion(mult = c(0.01, 0.16))) +
  scale_y_continuous(labels = scales::percent, limits = c(0, 1),
                     expand = expansion(mult = c(0, 0.02))) +
  coord_cartesian(clip = "off") +
  labs(title = "A  Russian share of gas supply",
       subtitle = "Quarterly mean of monthly shares (physical flows); bold: Germany; gaps = missing flow data",
       x = NULL, y = NULL) +
  theme_thesis()

# Panel B: carbon intensity deviation, balanced sample as in Fig 5
cq <- country_quarters("ci_dev")
sb <- cq |>
  left_join(status_tab |> select(iso_3_code, status), by = "iso_3_code") |>
  mutate(series = case_when(!is.na(status) ~ status,
                            group == "Low" ~ "Low exposure")) |>
  filter(!is.na(series)) |>
  group_by(series, quarter) |>
  summarise(v = mean(v), n = n_distinct(iso_3_code),
            members = paste(sort(unique(iso_3_code)), collapse = ", "), .groups = "drop")
sb_members <- sb |> distinct(series, members)
sb_ends <- sb |> group_by(series) |> slice_max(quarter, n = 1) |> ungroup() |>
  mutate(lab = sprintf("%s (n = %d)", series, n))

p8b <- ggplot(sb, aes(quarter, v, colour = series)) +
  layer_base_period() + layer_invasion() +
  geom_hline(yintercept = 0, colour = th_col$ink3, linewidth = 0.3) +
  geom_line(linewidth = 1) +
  geom_text_repel(data = sb_ends, aes(label = lab), direction = "y", hjust = 0,
                  nudge_x = 60, segment.colour = NA, size = 3.1, family = th_font,
                  show.legend = FALSE) +
  scale_colour_manual(values = status_cols, guide = "none") +
  scale_x_date(breaks = seq(fig_from, fig_to, by = "1 year"), date_labels = "%Y",
               expand = expansion(mult = c(0.01, 0.17))) +
  scale_y_continuous(expand = expansion(mult = 0.05)) +
  coord_cartesian(clip = "off") +
  labs(title = "B  Carbon intensity relative to the base period",
       subtitle = "gCO2e/kWh, deviation from each country's 2017–2019 mean of the same calendar month; quarterly, unweighted means",
       x = NULL, y = NULL) +
  theme_thesis()

cap8 <- str_wrap(paste0(
  "Countries with above-median exposure (flows, 2017–2019). Cut off: Russian share at least 30% in 2017–2019 and below 10% in 2023–2024; ",
  "kept supply: at least 10% in 2023–2024. LTU excluded (flow series counts Kaliningrad transit), LVA has no monthly flows. ",
  "Panel B uses the balanced sample of Fig 5 (no countries with a short pre-period): ",
  paste(sprintf("%s: %s", sb_members$series, sb_members$members), collapse = "; "),
  ". Shaded: base period; dashed line: invasion. Sources: Ember, IEA Gas Trade Flows, ENTSOG."), 190)

save_thesis((p8a / p8b) + plot_layout(heights = c(1, 1.1)) +
              plot_annotation(caption = cap8, theme = theme_thesis()),
            "fig8_cutoff_vs_kept", width = 9, height = 9)
