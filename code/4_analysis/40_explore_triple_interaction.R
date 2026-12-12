################################################################################
# Master's thesis: The Carbon Cost of Gas Dependence
# Script: 4_analysis/40_explore_triple_interaction.R
# Purpose: EXPLORATORY first look (11 Dec 2026, user request "test it"):
#          does daily CI rise more in the crisis where gas dependence G and
#          switching capacity Cap are both high?
#            y_it = b G_i Cap_i X_t + g1 G_i X_t + g2 Cap_i X_t
#                   + weather_it (country-specific slopes)
#                   + day FE + country x calendar-month FE + e
#          G, Cap centred (country means over the estimation sample).
#          NOT the final specification: the crisis periods, the controls and
#          the sample are open (thesis_outline.md, strategy write-up
#          postponed). X_t used here (illustrations only):
#            K_2022      calendar year 2022
#            K_wide      Sep 2021 - Mar 2023 (gas price surge to normalisation)
#            gas_dearer  daily L&K switch (country-specific via rho)
#            spread      MC_gas - MC_coal, per 10 EUR/MWh_el (11 Dec, power:
#                        every price movement identifies, not only 2022)
#          Outcomes: ci (g/kWh); coal_share and gas_share of generation in
#          percent (11 Dec, power: the mechanism directly, less noise than CI).
#          Weather: country-specific slopes of hdd, cdd, wind, solar,
#          precipitation (same day, 30-day and 90-day means) (11 Dec: one
#          common coefficient wrongly assumes rain matters as much in POL as
#          in NOR).
#          Known data issue: NLD 2020-24 still ~50 g/kWh above Ember
#          (decision A open).
#
# Input:  data/processed/daily_panel.rds, daily_generation.rds, weather_daily.rds
# Output: printed only (exploratory; nothing is saved)
################################################################################

source("code/00_setup.R")
library(fixest)

shares <- readRDS(file.path(dir_processed, "daily_generation.rds")) |>
  group_by(iso_3_code, date) |>
  summarise(coal_share = 100 * sum(twh[category %in% c("Hard coal", "Lignite")]) / sum(twh),
            gas_share  = 100 * sum(twh[category == "Gas"]) / sum(twh), .groups = "drop")
rain <- readRDS(file.path(dir_processed, "weather_daily.rds")) |>
  arrange(iso_3_code, date) |>
  group_by(iso_3_code) |>
  mutate(precip30 = zoo::rollmeanr(precip, 30, fill = NA),
         precip90 = zoo::rollmeanr(precip, 90, fill = NA)) |>
  ungroup() |>
  select(iso_3_code, date, precip30, precip90)

p <- readRDS(file.path(dir_processed, "daily_panel.rds")) |>
  filter(!is.na(ci), gen_twh > 0, complete,
         !is.na(gas_share_gen_pre), !is.na(cap_dirty_share_pre), !is.na(hdd)) |>
  left_join(shares, by = c("iso_3_code", "date")) |>
  left_join(rain,   by = c("iso_3_code", "date")) |>
  filter(!is.na(precip90), !is.na(spread)) |>
  mutate(G = gas_share_gen_pre, Cap = cap_dirty_share_pre)
cm <- p |> distinct(iso_3_code, G, Cap)
p <- p |> mutate(Gc = G - mean(cm$G), Cc = Cap - mean(cm$Cap), GC = Gc * Cc,
                 K_2022 = as.integer(year == 2022),
                 K_wide = as.integer(date >= as.Date("2021-09-01") & date <= as.Date("2023-03-31")),
                 spread10 = spread / 10)
sd_G <- sd(cm$G); sd_C <- sd(cm$Cap)
cat("Countries:", n_distinct(p$iso_3_code), " country-days:", nrow(p),
    " sd(G) =", round(sd_G, 3), " sd(Cap) =", round(sd_C, 3), "\n")
cat("spread (EUR/MWh_el): mean", round(mean(p$spread), 1), " sd", round(sd(p$spread), 1),
    " 2022 mean", round(mean(p$spread[p$year == 2022]), 1), "\n\n")

fe <- "date + iso_3_code^month + iso_3_code[hdd, cdd, wind_pot, solar_pot, precip, precip30, precip90]"
run <- function(y, x, data = p) {
  f <- as.formula(paste0(y, " ~ GC:", x, " + Gc:", x, " + Cc:", x, " | ", fe))
  feols(f, data = data, cluster = ~iso_3_code)
}
xs <- c("K_2022", "K_wide", "gas_dearer", "spread10")
size <- function(m) {                         # effects per 1 sd, outcome units
  b <- coef(m); s <- se(m)
  tibble(term = c("G x Cap x X (1 sd each)", "G x X (1 sd)", "Cap x X (1 sd)"),
         est = c(b[grep("^GC", names(b))] * sd_G * sd_C,
                 b[grep("Gc$|:Gc|Gc:", names(b))] * sd_G,
                 b[grep("Cc$|:Cc|Cc:", names(b))] * sd_C),
         se  = c(s[grep("^GC", names(s))] * sd_G * sd_C,
                 s[grep("Gc$|:Gc|Gc:", names(s))] * sd_G,
                 s[grep("Cc$|:Cc|Cc:", names(s))] * sd_C)) |>
    mutate(t = est / se, across(c(est, se, t), ~ round(.x, 2)))
}

for (y in c("ci", "coal_share", "gas_share")) {
  cat("\n=====", y, "=====\n")
  ms <- setNames(lapply(xs, \(x) run(y, x)), xs)
  etable(ms, keep = c("GC", "Gc", "Cc"), digits = 2, fitstat = ~ n + r2) |> print()
  cat("\nPer standard deviation (", y, "units ):\n")
  print(bind_rows(lapply(names(ms), \(n) size(ms[[n]]) |> mutate(X = n, .before = 1))), n = Inf)
}

# spread: also without NLD (data issue) and with the 2022 spike excluded
cat("\n===== spread robustness =====\n")
rob <- list(
  "ci all"            = run("ci", "spread10"),
  "ci no NLD"         = run("ci", "spread10", filter(p, iso_3_code != "NLD")),
  "ci excl. 2022"     = run("ci", "spread10", filter(p, year != 2022)),
  "coal all"          = run("coal_share", "spread10"),
  "coal no NLD"       = run("coal_share", "spread10", filter(p, iso_3_code != "NLD")),
  "coal excl. 2022"   = run("coal_share", "spread10", filter(p, year != 2022)))
etable(rob, keep = c("GC", "Gc", "Cc"), digits = 2, fitstat = ~ n) |> print()
