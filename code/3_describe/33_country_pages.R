################################################################################
# Master's thesis: The Carbon Cost of Gas Dependence
# Script: 3_describe/33_country_pages.R  (was section 2 of 03_descriptives.R)
# Purpose: Two pages per country (style: code/theme_thesis.R, rules in
#          docs/figures_README.md)
#
# Input:  data/processed/final_panel.rds (2_build/22_monthly_panel.R)
#         data/processed/gas_origin_eurostat_long.rds (2_build/21_gas_network.R)
# Output: output/figures/country/<ISO3>.pdf                 two pages per country
#         output/figures/country/all_countries.pdf          all pages (appendix)
#
# Page 1 (overview 2015-2024)
#   A carbon intensity (monthly and 12-month mean)
#   B Russian share of gas supply: flows (monthly), Eurostat (annual)
#   C generation by fuel, TWh per year, with demand
#   D generation mix, shares per year
#   E coal and gas generation (12-month mean)
# Page 2 (2022 in detail and weather)
#   F generation by fuel per month in 2022, with demand
#   G heating degree days per month: 2022 vs 2017-2019 mean
#   H heating degree days per month, 2015-2024
################################################################################

source("code/00_setup.R")
source("code/theme_thesis.R")
library(patchwork)

panel <- readRDS(file.path(dir_processed, "final_panel.rds"))
# Annual Eurostat-based Russian share of gas supply, 2015-2024 (descriptive)
eurostat_long <- readRDS(file.path(dir_processed, "gas_origin_eurostat_long.rds"))

dir_country <- fig_dir("country")

roll12 <- function(x) as.numeric(stats::filter(x, rep(1 / 12, 12), sides = 2))


################################################################################
# 2. Country pages
################################################################################
# Missing generation by fuel is 0 in the panel already (2_build/22_monthly_panel.R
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

# All panel countries (23 Nov 2026): one PDF per country, and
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
save_thesis_pages(all_pages, "all_countries", width = 11, height = 10.5, dir = dir_country, notes = FALSE)
cat("Country pages written:", length(all_pages) / 2, "of", length(country_list), "\n")


################################################################################
