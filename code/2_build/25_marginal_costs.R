################################################################################
# Master's thesis: The Carbon Cost of Gas Dependence
# Script: 2_build/25_marginal_costs.R
# Purpose: Daily short-run marginal costs of gas- and hard-coal-fired power
#          per country (Liebensteiner & Kimani 2026, eq. 1):
#            MC_f = (p_f + eta_f * p_EUA) / rho_f        [EUR/MWh_el]
#
# Decisions (decisions_log.md, 7 Dec 2026):
#   p_gas  = TTF front month, EUR/MWh, unchanged (as L&K; TTF is GCV-based,
#            eta and rho are NCV-based: known simplification)
#   p_coal = API2 EUR/t / 6.978 MWh_th/t (6,000 kcal/kg NAR, Argus API 2)
#   eta    = 0.2008 (gas), 0.3382 (hard coal) tCO2/MWh_th (L&K; IPCC 2006,
#            UBA 2022)
#   rho    = data/processed/efficiency.rds (2_build/23_efficiency.R)
#   Lignite is not in the formula (option A, as L&K).
#
# The price variable (binary switch vs continuous spread) is NOT decided
# yet: both are stored here, the choice is made in the estimation.
#   gas_dearer = 1(MC_gas > MC_coal)  as L&K eq. (2)
#   spread     = MC_gas - MC_coal     EUR/MWh_el
# Robustness: the switch with rho from the 25 % / 75 % rule and with the
# L&K mean for all countries.
#
# Input:  data/processed/prices_daily.rds, data/processed/efficiency.rds
# Output: data/processed/mc_daily.rds   country x day
################################################################################

source("code/00_setup.R")

coal_mwh_per_t <- 6000 * 4.1868 / 3600   # kcal/kg -> MWh_th/t = 6.978
eta <- c(gas = 0.2008, hard_coal = 0.3382)

prices <- readRDS(file.path(dir_processed, "prices_daily.rds")) |>
  filter(!is.na(ttf_eur_mwh), !is.na(api2_eur_t), !is.na(eua_eur_t)) |>
  mutate(p_gas  = ttf_eur_mwh,
         p_coal = api2_eur_t / coal_mwh_per_t) |>
  select(date, p_gas, p_coal, p_eua = eua_eur_t, any_filled)

rho <- readRDS(file.path(dir_processed, "efficiency.rds")) |>
  filter(fuel %in% names(eta)) |>
  select(iso_3_code, fuel, rho, rho_cov25, rho_cov75, rho_lk_mean) |>
  pivot_wider(names_from = fuel, values_from = starts_with("rho"))


mc_daily <- expand_grid(iso_3_code = rho$iso_3_code, date = prices$date) |>
  left_join(prices, by = "date") |>
  left_join(rho,    by = "iso_3_code") |>
  mutate(
    cost_gas_th  = p_gas  + eta["gas"]       * p_eua,   # EUR/MWh_th incl. CO2
    cost_coal_th = p_coal + eta["hard_coal"] * p_eua,
    mc_gas  = cost_gas_th  / rho_gas,
    mc_coal = cost_coal_th / rho_hard_coal,
    spread  = mc_gas - mc_coal,
    gas_dearer       = as.integer(mc_gas > mc_coal),
    gas_dearer_cov25 = as.integer(cost_gas_th / rho_cov25_gas > cost_coal_th / rho_cov25_hard_coal),
    gas_dearer_cov75 = as.integer(cost_gas_th / rho_cov75_gas > cost_coal_th / rho_cov75_hard_coal),
    gas_dearer_lkmean = as.integer(cost_gas_th / rho_lk_mean_gas > cost_coal_th / rho_lk_mean_hard_coal)
  ) |>
  select(iso_3_code, date, p_gas, p_coal, p_eua, price_filled = any_filled,
         rho_gas, rho_coal = rho_hard_coal, mc_gas, mc_coal, spread,
         gas_dearer, gas_dearer_cov25, gas_dearer_cov75, gas_dearer_lkmean)

stopifnot(!anyNA(mc_daily$mc_gas), !anyNA(mc_daily$mc_coal),
          !anyDuplicated(mc_daily[c("iso_3_code", "date")]))

saveRDS(mc_daily, file.path(dir_processed, "mc_daily.rds"))
message("Saved mc_daily.rds: ", nrow(mc_daily), " country-days, ",
        n_distinct(mc_daily$iso_3_code), " countries")

# Overview ----------------------------------------------------------------------
cat("\nShare of days with gas dearer than coal, by year (main rho):\n")
mc_daily |>
  group_by(year = year(date)) |>
  summarise(mean = mean(gas_dearer), min_country = min(tapply(gas_dearer, iso_3_code, mean)),
            max_country = max(tapply(gas_dearer, iso_3_code, mean)),
            lk_mean_rho = mean(gas_dearer_lkmean)) |>
  mutate(across(-year, \(x) round(x, 2))) |>
  print(n = 20)

cat("\nAgreement of the switch with the robustness versions:\n")
mc_daily |>
  summarise(cov25 = mean(gas_dearer == gas_dearer_cov25),
            cov75 = mean(gas_dearer == gas_dearer_cov75),
            lk_mean = mean(gas_dearer == gas_dearer_lkmean)) |>
  print()

cat("\nSix L&K countries, switching days 2022 (share):\n")
mc_daily |> filter(year(date) == 2022, iso_3_code %in% c("CZE", "DEU", "IRL", "ITA", "NLD", "POL")) |>
  group_by(iso_3_code) |> summarise(share = round(mean(gas_dearer), 2), mean_spread = round(mean(spread), 1)) |>
  print()
