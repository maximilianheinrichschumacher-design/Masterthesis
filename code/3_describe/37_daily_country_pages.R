################################################################################
# Master's thesis: The Carbon Cost of Gas Dependence
# Script: 3_describe/37_daily_country_pages.R
# Purpose: One page per country from the DAILY data (2_build/26_daily_ci.R),
#          plus an overview of the monthly check against Ember.
#          Style: code/theme_thesis.R.
#
# Mapping: decision 1 (10 Dec 2026), ENTSO-E "Other" as Ember allocates it,
# see 26_daily_ci.R.
#
# Page panels
#   A  daily CI (grey), 30-day centred mean (black), Ember monthly CI (ochre)
#   B  generation by fuel, 7-day mean, TWh per day (stacked)
#   C  coal and gas generation in 2022 vs the 2017-2019 mean of the same
#      calendar day (7-day means)
#   D  daily CI in 2022 vs the 2017-2019 mean of the same calendar day
# Page 2 (21 Dec 2026, from the daily panel): E marginal costs, F spread,
#   G share of days gas dearer, H demand and net imports, I CI generation vs
#   consumption; key figures (efficiencies, CI and switch 2019 -> 2022).
#
# Input:  data/processed/daily_ci.rds, daily_generation.rds,
#         daily_ci_check_monthly.rds, final_panel.rds (G_i, Cap_i, E_i),
#         daily_panel.rds, efficiency.rds (page 2)
# Output: output/figures/country_daily/<ISO3>.pdf, all_countries_daily.pdf
#         output/figures/country_daily/daily_ci_check.pdf  (check vs Ember)
################################################################################

source("code/00_setup.R")
source("code/theme_thesis.R")
library(ggplot2)
library(patchwork)

dir_cd <- fig_dir("country_daily")

daily_ci  <- readRDS(file.path(dir_processed, "daily_ci.rds"))
daily_gen <- readRDS(file.path(dir_processed, "daily_generation.rds"))
check     <- readRDS(file.path(dir_processed, "daily_ci_check_monthly.rds"))
panel     <- readRDS(file.path(dir_processed, "final_panel.rds"))

info_all <- panel |>
  filter(main_sample | flow_sample) |>
  distinct(iso_3_code, geo, gas_share_gen_pre, solid_cap_share_pre, exposure_flow)

roll <- function(x, k) as.numeric(stats::filter(x, rep(1 / k, k), sides = 2))

# Ember category -> figure fuel group (colours in theme_thesis.R)
fuel_group <- c("Hard coal" = "Coal", "Lignite" = "Coal", "Gas" = "Gas",
                "Nuclear" = "Nuclear", "Hydro" = "Hydro",
                "Onshore wind" = "Wind", "Offshore wind" = "Wind", "Solar" = "Solar",
                "Bioenergy" = "Other", "Other fossil" = "Other",
                "Other renewables" = "Other")

from <- as.Date("2015-01-01"); to <- as.Date("2024-12-31")
x_dates <- scale_x_date(breaks = seq(as.Date("2016-01-01"), to, by = "2 years"),
                        date_labels = "%Y", limits = c(from, to),
                        expand = expansion(mult = 0.01))
doy_scale <- scale_x_continuous(breaks = c(1, 91, 182, 274), labels = c("Jan", "Apr", "Jul", "Oct"),
                                expand = expansion(mult = 0.01))

country_page <- function(iso) {
  ci <- daily_ci |> filter(iso_3_code == iso, date >= from, date <= to) |>
    tidyr::complete(date = seq(from, to, by = "day")) |>
    arrange(date) |>
    mutate(ci_30 = roll(ci, 30), doy = yday(date), year = year(date))
  em <- check |> filter(iso_3_code == iso) |> mutate(date = date + 14)

  # A  daily CI
  pA <- ggplot(ci, aes(date)) +
    layer_base_period() + layer_invasion() +
    geom_line(aes(y = ci), colour = th_col$line_raw, linewidth = 0.2, na.rm = TRUE) +
    geom_line(aes(y = ci_30), colour = th_col$line, linewidth = 0.8, na.rm = TRUE) +
    geom_point(data = em, aes(y = ci_ember), colour = th_focal, size = 0.7) +
    x_dates +
    scale_y_continuous(limits = c(0, NA), expand = expansion(mult = c(0, 0.05))) +
    labs(title = "A  Carbon intensity of generation, daily",
         subtitle = "gCO2e/kWh; daily (grey), 30-day centred mean (black), Ember monthly (ochre dots)",
         x = NULL, y = NULL) +
    theme_thesis()

  # B  generation mix, 7-day mean
  gen <- daily_gen |>
    filter(iso_3_code == iso, date >= from, date <= to) |>
    mutate(fuel = fuel_group[category]) |>
    group_by(date, fuel) |> summarise(twh = sum(twh), .groups = "drop") |>
    tidyr::complete(date = seq(from, to, by = "day"), fuel = names(fuel_cols),
                    fill = list(twh = NA)) |>
    group_by(fuel) |> arrange(date) |>
    mutate(twh7 = roll(twh, 7)) |> ungroup() |>
    mutate(fuel = factor(fuel, levels = rev(names(fuel_cols))))
  pB <- ggplot(gen, aes(date, twh7, fill = fuel)) +
    layer_base_period() + layer_invasion() +
    geom_area(na.rm = TRUE, linewidth = 0) +
    scale_fill_manual(values = fuel_cols, breaks = names(fuel_cols), name = NULL) +
    x_dates +
    scale_y_continuous(expand = expansion(mult = c(0, 0.04))) +
    labs(title = "B  Generation by fuel", subtitle = "TWh per day, 7-day centred mean",
         x = NULL, y = NULL) +
    theme_thesis() + theme(legend.position = "right")

  # C  coal and gas: 2022 vs 2017-2019 by calendar day
  cg <- gen |> filter(fuel %in% c("Coal", "Gas")) |>
    mutate(year = year(date), doy = yday(date),
           fuel = factor(as.character(fuel), levels = c("Coal", "Gas")))
  cg_base <- cg |> filter(year %in% 2017:2019) |>
    group_by(fuel, doy) |> summarise(twh7 = mean(twh7, na.rm = TRUE), .groups = "drop") |>
    mutate(period = "2017–2019 mean")
  cg_22 <- cg |> filter(year == 2022) |> select(fuel, doy, twh7) |> mutate(period = "2022")
  pC <- ggplot(bind_rows(cg_base, cg_22), aes(doy, twh7, colour = period)) +
    geom_line(linewidth = 0.6, na.rm = TRUE) +
    facet_wrap(~ fuel, nrow = 1, scales = "free_y") +
    scale_colour_manual(values = c("2017–2019 mean" = th_col$base, "2022" = th_col$current),
                        name = NULL) +
    doy_scale +
    scale_y_continuous(limits = c(0, NA), expand = expansion(mult = c(0, 0.05))) +
    labs(title = "C  Coal and gas generation in 2022",
         subtitle = "TWh per day, 7-day mean; 2022 against the 2017–2019 mean of the same calendar day",
         x = NULL, y = NULL) +
    theme_thesis() + legend_inside(0.99, 0.99)

  # D  CI 2022 vs 2017-2019
  ci_base <- ci |> filter(year %in% 2017:2019) |> group_by(doy) |>
    summarise(v = mean(roll(ci, 1), na.rm = TRUE), .groups = "drop")
  ci_base$v <- roll(ci_base$v, 7)
  ci_22 <- ci |> filter(year == 2022) |> transmute(doy, v = roll(ci, 7))
  pD <- ggplot(mapping = aes(doy, v)) +
    geom_line(data = ci_base |> mutate(period = "2017–2019 mean"),
              aes(colour = period), linewidth = 0.6, na.rm = TRUE) +
    geom_line(data = ci_22 |> mutate(period = "2022"),
              aes(colour = period), linewidth = 0.6, na.rm = TRUE) +
    scale_colour_manual(values = c("2017–2019 mean" = th_col$base, "2022" = th_col$current),
                        name = NULL) +
    doy_scale +
    scale_y_continuous(limits = c(0, NA), expand = expansion(mult = c(0, 0.05))) +
    labs(title = "D  Carbon intensity in 2022",
         subtitle = "gCO2e/kWh, 7-day mean; 2022 against the 2017–2019 mean of the same calendar day",
         x = NULL, y = NULL) +
    theme_thesis() + legend_inside(0.99, 0.99)

  info <- info_all |> filter(iso_3_code == iso)
  chk  <- check |> filter(iso_3_code == iso)
  pct  <- function(x) ifelse(is.na(x), "n/a", sprintf("%.0f%%", 100 * x))
  sub  <- paste0(
    "Gas share of generation 2017–19 (G): ", pct(info$gas_share_gen_pre[1]),
    "  ·  solid-fuel capacity share (Cap): ", pct(info$solid_cap_share_pre[1]),
    "  ·  exposure E: ", ifelse(nrow(info), sprintf("%.3f", info$exposure_flow[1]), "n/a"),
    "  ·  check vs Ember (monthly): mean difference ",
    ifelse(nrow(chk), sprintf("%+.0f g/kWh, generation ratio %.2f",
                              mean(chk$ci_daily - chk$ci_ember),
                              sum(chk$gen_daily) / sum(chk$gen_ember)), "n/a"))
  title <- paste0(ifelse(nrow(info), info$geo[1], iso), " (", iso, ")  ·  daily data")

  (pA / pB / (pC | pD)) +
    plot_layout(heights = c(1, 1, 1)) +
    plot_annotation(
      title = title, subtitle = sub,
      caption = paste("ENTSO-E 'Other' allocated as Ember does (ITA gas, SWE bioenergy, NLD split, else other fossil).",
                      "Shaded: 2017–2019. Dashed: invasion (Feb 2022). Days in UTC.",
                      "Sources: ENTSO-E (TUR: EPİAŞ; GBR: NESO), Ember emission factors."),
      theme = theme_thesis() + theme(plot.title = element_text(size = 16, face = "bold"),
                                     plot.subtitle = element_text(size = 9)))
}

# ---- Page 2: prices, marginal costs, switch, demand, trade (21 Dec 2026) -------
# From the daily panel (29_daily_panel.R). Efficiencies: rule of 21 Dec 2026
# (L&K annual, else Eurostat 2017-19, else annual L&K mean; 23_efficiency.R).
#   E  marginal costs gas and hard coal, 7-day mean
#   F  spread MC gas - MC coal, 7-day mean
#   G  share of days on which gas is dearer than coal, by month
#   H  demand and net imports, 7-day mean (two panels, one unit each)
#   I  carbon intensity of generation vs consumption, 30-day mean
dp  <- readRDS(file.path(dir_processed, "daily_panel.rds"))
eff <- readRDS(file.path(dir_processed, "efficiency.rds")) |>
  filter(fuel %in% c("gas", "hard_coal"), year <= 2024)
src_lab <- c(lk_country = "L&K", eurostat = "Eurostat", lk_mean = "L&K mean")

country_page2 <- function(iso, geo_name) {
  d <- dp |> filter(iso_3_code == iso) |>
    select(date, mc_gas, mc_coal, spread, gas_dearer, demand_mwh, net_imports_mwh, ci, ci_cons) |>
    tidyr::complete(date = seq(from, to, by = "day")) |>
    arrange(date) |>
    mutate(across(c(mc_gas, mc_coal, spread), \(x) roll(x, 7), .names = "{.col}_7"),
           demand_7 = roll(demand_mwh / 1000, 7), netimp_7 = roll(net_imports_mwh / 1000, 7),
           ci_30 = roll(ci, 30), ci_cons_30 = roll(ci_cons, 30))

  # E  marginal costs
  mc <- d |> select(date, Gas = mc_gas_7, Coal = mc_coal_7) |>
    pivot_longer(-date, names_to = "fuel", values_to = "mc") |>
    mutate(fuel = factor(fuel, levels = c("Gas", "Coal"), labels = c("Gas", "Hard coal")))
  pE <- ggplot(mc, aes(date, mc, colour = fuel)) +
    layer_base_period() + layer_invasion() +
    geom_line(linewidth = 0.6, na.rm = TRUE) +
    scale_colour_manual(values = c(Gas = fuel_cols[["Gas"]], "Hard coal" = fuel_cols[["Coal"]]), name = NULL) +
    x_dates +
    scale_y_continuous(limits = c(0, NA), expand = expansion(mult = c(0, 0.05))) +
    labs(title = "E  Short-run marginal costs",
         subtitle = "EUR/MWh_el, 7-day centred mean; MC = (fuel price + emission factor × EUA) / efficiency",
         x = NULL, y = NULL) +
    theme_thesis() + legend_inside(0.01, 0.99) + theme(legend.justification = c(0, 1))

  # F  spread
  pF <- ggplot(d, aes(date, spread_7)) +
    layer_base_period() + layer_invasion() +
    geom_hline(yintercept = 0, colour = th_col$ink3, linewidth = 0.3) +
    geom_line(colour = th_col$line, linewidth = 0.5, na.rm = TRUE) +
    x_dates +
    labs(title = "F  Spread: MC gas – MC coal",
         subtitle = "EUR/MWh_el, 7-day mean; above 0: gas dearer than coal",
         x = NULL, y = NULL) +
    theme_thesis()

  # G  share of days gas dearer, by month
  sw <- d |> filter(!is.na(gas_dearer)) |>
    mutate(month = floor_date(date, "month") + 14) |>
    group_by(month) |> summarise(share = mean(gas_dearer), .groups = "drop")
  pG <- ggplot(sw, aes(month, share)) +
    layer_base_period() + layer_invasion() +
    geom_col(fill = th_col$current, width = 25) +
    x_dates +
    scale_y_continuous(labels = scales::percent, limits = c(0, 1), expand = expansion(mult = c(0, 0.02))) +
    labs(title = "G  Days with gas dearer than coal",
         subtitle = "share of days per month", x = NULL, y = NULL) +
    theme_thesis()

  # H  demand and net imports (separate panels: different ranges)
  pH1 <- ggplot(d, aes(date, demand_7)) +
    layer_base_period() + layer_invasion() +
    geom_line(colour = th_col$line, linewidth = 0.5, na.rm = TRUE) +
    x_dates +
    scale_y_continuous(limits = c(0, NA), labels = scales::comma, expand = expansion(mult = c(0, 0.05))) +
    labs(title = "H  Electricity demand", subtitle = "GWh per day, 7-day mean (ENTSO-E actual total load)",
         x = NULL, y = NULL) +
    theme_thesis()
  pH2 <- ggplot(d, aes(date, netimp_7)) +
    layer_base_period() + layer_invasion() +
    geom_hline(yintercept = 0, colour = th_col$ink3, linewidth = 0.3) +
    geom_line(colour = th_col$current, linewidth = 0.5, na.rm = TRUE) +
    x_dates +
    scale_y_continuous(labels = scales::comma) +
    labs(title = "   Net imports", subtitle = "GWh per day, 7-day mean; below 0: net exports",
         x = NULL, y = NULL) +
    theme_thesis()

  # I  CI generation vs consumption
  ci2 <- d |> select(date, Generation = ci_30, Consumption = ci_cons_30) |>
    pivot_longer(-date, names_to = "basis", values_to = "ci") |>
    mutate(basis = factor(basis, levels = c("Generation", "Consumption")))
  pI <- ggplot(ci2, aes(date, ci, colour = basis)) +
    layer_base_period() + layer_invasion() +
    geom_line(linewidth = 0.6, na.rm = TRUE) +
    scale_colour_manual(values = c(Generation = th_col$line, Consumption = th_col$current), name = NULL) +
    x_dates +
    scale_y_continuous(limits = c(0, NA), expand = expansion(mult = c(0, 0.05))) +
    labs(title = "I  Carbon intensity: generation vs consumption",
         subtitle = "gCO2e/kWh, 30-day mean; consumption = generation plus imports at the exporters' CI, minus exports",
         x = NULL, y = NULL) +
    theme_thesis() + legend_inside(0.99, 0.99)

  # Key figures
  e   <- eff |> filter(iso_3_code == iso)
  rng <- function(f) {
    x <- e |> filter(fuel == f)
    v <- if (min(x$rho) == max(x$rho)) sprintf("%.3f", min(x$rho)) else sprintf("%.3f–%.3f", min(x$rho), max(x$rho))
    paste0(v, " (", src_lab[[first(x$rho_source)]], ")")
  }
  ym  <- function(v, y) mean(dp[[v]][dp$iso_3_code == iso & year(dp$date) == y], na.rm = TRUE)
  sub <- paste0(
    "Efficiency gas ", rng("gas"), "  ·  hard coal ", rng("hard_coal"),
    "  ·  CI 2019 → 2022: ", sprintf("%.0f → %.0f g/kWh", ym("ci", 2019), ym("ci", 2022)),
    "  ·  days gas dearer 2019 → 2022: ", sprintf("%.0f%% → %.0f%%", 100 * ym("gas_dearer", 2019), 100 * ym("gas_dearer", 2022)))

  # Key figures as a text row on the page (save_thesis_pages strips subtitles)
  pK <- wrap_elements(full = grid::textGrob(
    sub, x = 0, hjust = 0, gp = grid::gpar(fontsize = 9.5, col = th_col$ink2)))

  (pK / pE / (pF | pG) / (pH1 | pH2) / pI) +
    plot_layout(heights = c(0.06, 1, 0.9, 0.9, 1)) +
    plot_annotation(
      title = paste0(geo_name, " (", iso, ")  ·  prices, switching, demand and trade"),
      subtitle = sub,
      caption = paste("Prices: TTF front month, API2 (EUR via ECB rate, 6,000 kcal/kg), EUA; same for all countries.",
                      "Efficiencies: L&K (2026) Table A2 where available, else Eurostat electricity-only plants 2017–19, else annual L&K mean.",
                      "Shaded: 2017–2019. Dashed: invasion (Feb 2022). Days in UTC.",
                      "Sources: investing.com, ECB, Eurostat, Liebensteiner & Kimani (2026), ENTSO-E, Ember."),
      theme = theme_thesis() + theme(plot.title = element_text(size = 16, face = "bold"),
                                     plot.subtitle = element_text(size = 9)))
}

# ---- Country pages -----------------------------------------------------------
country_list <- sort(unique(daily_ci$iso_3_code))
pages <- list()
for (iso in country_list) {
  p <- tryCatch(country_page(iso), error = function(e) {
    message("Daily page failed for ", iso, ": ", conditionMessage(e)); NULL
  })
  if (is.null(p)) next
  geo_name <- info_all$geo[info_all$iso_3_code == iso][1]
  if (is.na(geo_name)) geo_name <- iso
  p2 <- if (iso %in% dp$iso_3_code) tryCatch(country_page2(iso, geo_name), error = function(e) {
    message("Page 2 failed for ", iso, ": ", conditionMessage(e)); NULL
  }) else NULL                                     # MLT: not in the daily panel
  pp <- c(list(p), if (!is.null(p2)) list(p2))
  save_thesis_pages(pp, iso, width = 11, height = 12, dir = dir_cd, notes = FALSE)
  pages <- c(pages, pp)
}
save_thesis_pages(pages, "all_countries_daily", width = 11, height = 12, dir = dir_cd,
                  notes = FALSE)

# ---- Overview: monthly check against Ember -------------------------------------
ov <- check |>
  group_by(iso_3_code) |>
  summarise(diff = mean(ci_daily - ci_ember), lo = quantile(ci_daily - ci_ember, 0.1),
            hi = quantile(ci_daily - ci_ember, 0.9), .groups = "drop") |>
  mutate(iso_3_code = reorder(iso_3_code, diff))
p_ov <- ggplot(ov, aes(diff, iso_3_code)) +
  geom_vline(xintercept = 0, colour = th_col$ink3, linewidth = 0.3) +
  geom_linerange(aes(xmin = lo, xmax = hi), colour = th_col$line_raw, linewidth = 1.2) +
  geom_point(colour = th_col$line, size = 1.8) +
  labs(title = "Daily CI against Ember, monthly",
       subtitle = "Daily-based monthly CI minus Ember monthly CI, gCO2e/kWh; dot = mean, bar = 10th–90th percentile of months",
       x = NULL, y = NULL) +
  theme_thesis(grid = "x")
save_thesis(p_ov, "daily_ci_check", width = 7, height = 7.5, dir = dir_cd, strip_text = FALSE)

cat("Daily country pages written:", length(pages), "pages for", length(country_list), "countries\n")
