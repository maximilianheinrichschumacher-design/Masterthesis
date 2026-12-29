################################################################################
# Master's thesis: The Carbon Cost of Gas Dependence
# Script: 2_build/29_daily_panel.R
# Purpose: Daily panel, country x day, 2015-2024: joins
#            daily CI and generation totals   26_daily_ci.R      (PROVISIONAL:
#                                             draft ENTSO-E -> Ember mapping)
#            daily weather                    27_weather_daily.R
#            demand, net imports (+ coverage) 28_daily_load_flows.R (16 Dec 2026)
#            prices, marginal costs, switch   25_marginal_costs.R
#            country variables (G_i, Cap_i, E_i, pre-war shares)
#                                             22_monthly_panel.R (country_vars)
#          Joins only. Not in here yet (open decisions, thesis_outline.md):
#            - sample rule for the daily data (decision 2)
#            - crisis indicator / event time (specification step)
#            - Cap_i is the current version (rebuild with oil-only and
#              peat-only plants, GBR and CHE pending)
#
# Base: daily_ci (one row per country and UTC day with ENTSO-E data);
#       CYP: Ember monthly CI on every day (29 Dec 2026, flag ci_ember_monthly).
# Output: data/processed/daily_panel.rds
################################################################################

source("code/00_setup.R")

daily_ci      <- readRDS(file.path(dir_processed, "daily_ci.rds"))
weather_daily <- readRDS(file.path(dir_processed, "weather_daily.rds"))
mc_daily      <- readRDS(file.path(dir_processed, "mc_daily.rds"))
load_flows    <- readRDS(file.path(dir_processed, "daily_load_flows.rds"))
country_vars  <- readRDS(file.path(dir_processed, "country_vars.rds"))

# ---- CYP: Ember monthly fallback (decision 29 Dec 2026) ---------------------------
# ENTSO-E reports for Cyprus only oil and onshore wind (no solar, no biomass),
# 24 Jul 2015 - 9 Jun 2022, and no generation at all afterwards (API checked
# 29 Dec 2026; load is still reported). CYP therefore takes Ember's monthly
# CI for every day of the month (2015-2024); daily generation = Ember monthly
# total generation / days in month; emissions = CI x generation. Flag
# ci_ember_monthly. Robustness: leave-one-out without CYP (estimation).
ember_cyp <- readRDS(file.path(dir_processed, "final_panel.rds")) |>
  filter(iso_3_code == "CYP", year %in% 2015:2024) |>
  transmute(ym = date, ci_m = ci_gen, gen_m = generation_t_wh_total_generation)
stopifnot(nrow(ember_cyp) == 120, !anyNA(ember_cyp$ci_m), !anyNA(ember_cyp$gen_m))
cyp_daily <- tibble(iso_3_code = "CYP",
                    date = seq(as.Date("2015-01-01"), as.Date("2024-12-31"), by = "day")) |>
  mutate(ym = floor_date(date, "month")) |>
  left_join(ember_cyp, by = "ym") |>
  transmute(iso_3_code, date,
            gen_twh = gen_m / days_in_month(date), ci = ci_m,
            emis_kt = ci * gen_twh,                 # g/kWh x TWh = kt
            share_ef_fallback = NA_real_, hours = 24, complete = TRUE,
            ci_ember_monthly = TRUE)
daily_ci <- daily_ci |>
  filter(iso_3_code != "CYP") |>
  mutate(ci_ember_monthly = FALSE) |>
  bind_rows(cyp_daily)

key <- c("iso_3_code", "date")
for (d in list(daily_ci, weather_daily, mc_daily, load_flows)) stopifnot(!anyDuplicated(d[, key]))
stopifnot(!anyDuplicated(country_vars$iso_3_code))

daily_panel <- daily_ci |>
  left_join(weather_daily, by = key) |>
  left_join(mc_daily,      by = key) |>
  left_join(load_flows,    by = key) |>
  left_join(country_vars,  by = "iso_3_code") |>
  mutate(year = year(date), month = month(date), .after = date) |>
  arrange(iso_3_code, date)

stopifnot(nrow(daily_panel) == nrow(daily_ci))


# ---- Checks: what did not match -----------------------------------------------
match_check <- daily_panel |>
  group_by(iso_3_code) |>
  summarise(days          = n(),
            first         = min(date),
            last          = max(date),
            no_weather    = sum(is.na(hdd)),
            no_wind_solar = sum(is.na(wind_pot)),
            no_precip     = sum(is.na(precip)),
            no_mc         = sum(is.na(mc_gas)),
            no_demand     = sum(is.na(demand_mwh)),
            no_net_imp    = sum(is.na(net_imports_mwh)),
            no_country_vars = sum(is.na(gas_share_gen_pre)),
            .groups = "drop")
print(match_check, n = Inf)

saveRDS(daily_panel, file.path(dir_processed, "daily_panel.rds"))
