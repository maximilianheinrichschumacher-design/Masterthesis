################################################################################
# Master's thesis: The Carbon Cost of Gas Dependence
# Script: 2_build/25_marginal_costs.R
# Purpose: Daily short-run marginal costs of gas- and hard-coal-fired power
#          per country (Liebensteiner & Kimani 2026, eq. 1):
#            MC_f = (p_f + eta_f * p_CO2,i) / rho_f      [EUR/MWh_el]
#
# Decisions (decisions_log.md, 7 Dec 2026):
#   p_gas  = TTF front month, EUR/MWh, unchanged (as L&K; TTF is GCV-based,
#            eta and rho are NCV-based: known simplification)
#   p_coal = API2 EUR/t / 6.978 MWh_th/t (6,000 kcal/kg NAR, Argus API 2)
#   eta    = 0.2008 (gas), 0.3382 (hard coal) tCO2/MWh_th (L&K; IPCC 2006,
#            UBA 2022)
#   rho    = data/processed/efficiency.rds (2_build/23_efficiency.R), by
#            country, fuel and YEAR (21 Dec 2026): L&K Table A2 annual
#            values where available, else Eurostat fixed 2017-19, else the
#            annual L&K mean
#   Lignite is not in the formula (option A, as L&K).
#   p_CO2,i (21 Dec 2026): country-specific carbon price.
#     - countries and days under the EU ETS (ets_periods, 00_setup.R): EUA
#     - outside the EU ETS: 0 (user decision 21 Dec 2026: no carbon cost;
#       their marginal costs are driven by the fuel price alone). This
#       covers BIH, MKD, MNE, SRB, TUR, XKX for the whole sample and CHE
#       before 2020 (Swiss ETS linked from 1 Jan 2020; no fossil
#       generation in CHE from 2016 anyway).
#     - GBR: EUA until 31 Dec 2020 (transition period, EU law applies);
#       1 Jan - 18 May 2021 EUA as an approximation (UK ETS applies, but no
#       UKA market price before 19 May 2021; flag co2_gap_gbr);
#       from 19 May 2021 UKA; plus Carbon Price Support throughout
#       (Great Britain only; GBR generation data is NESO = Great Britain).
#   Robustness: EUA for every country and day, as L&K (*_eua columns).
#
# The price variable (binary switch vs continuous spread) is NOT decided
# yet: both are stored here, the choice is made in the estimation.
#   gas_dearer = 1(MC_gas > MC_coal)  as L&K eq. (2)
#   spread     = MC_gas - MC_coal     EUR/MWh_el
# Robustness: the switch with rho from the 25 % / 75 % rule, with the
# L&K mean for all countries, and with the order of 7 Dec (Eurostat first).
#
# Version 2 of the gas price (22 Dec 2026): hub front month.
#   hub = data/processed/hub_assignment.rds (24c_hub_assignment.R, flow rule,
#   base 2021); hub price = data/processed/hub_prices_daily.rds
#   (24b_hub_prices.R). Days without a hub price (before a hub's first quote,
#   PEG gap 2023, PVB before 2018) take TTF: flag hub_ttf_fallback. TTF
#   countries have p_gas_hub = p_gas. Same rho and p_CO2 as version 1.
#   Columns: hub, p_gas_hub, mc_gas_hub, spread_hub, gas_dearer_hub,
#   hub_ttf_fallback, the_pre_merger (THE before 1 Oct 2021, open point).
#   Iberian exception (RDL 10/2022): NOT adjusted (same compensation per
#   MWh_el for gas and coal, cancels in spread and switch); flag
#   iberian_cap_binding (ESP, PRT, 15 Jun 2022 - 26 Feb 2023; main control,
#   decided 29 Dec 2026) and iberian_comp_eur_mwh (daily compensation per
#   MWh_el, 24b_hub_prices.R section 6; robustness).
#
# Input:  data/processed/prices_daily.rds, data/processed/efficiency.rds,
#         data/processed/hub_assignment.rds, data/processed/hub_prices_daily.rds
# Output: data/processed/mc_daily.rds   country x day
################################################################################

source("code/00_setup.R")

coal_mwh_per_t <- 6000 * 4.1868 / 3600   # kcal/kg -> MWh_th/t = 6.978
uka_start      <- as.Date("2021-05-19")   # first UKA secondary-market trade
eta <- c(gas = 0.2008, hard_coal = 0.3382)

prices <- readRDS(file.path(dir_processed, "prices_daily.rds")) |>
  filter(!is.na(ttf_eur_mwh), !is.na(api2_eur_t), !is.na(eua_eur_t)) |>
  mutate(p_gas  = ttf_eur_mwh,
         p_coal = api2_eur_t / coal_mwh_per_t,
         # GB carbon price: allowance price (EUA before UKA trading) + CPS
         p_co2_gbr = if_else(date >= uka_start, uka_eur_t, eua_eur_t) + cps_eur_t) |>
  select(date, p_gas, p_coal, p_eua = eua_eur_t, p_co2_gbr, any_filled)
stopifnot(!anyNA(prices$p_co2_gbr))

rho <- readRDS(file.path(dir_processed, "efficiency.rds")) |>
  filter(fuel %in% names(eta)) |>
  select(iso_3_code, fuel, year, rho, rho_cov25, rho_cov75, rho_lk_mean, rho_es_first) |>
  pivot_wider(names_from = fuel, values_from = starts_with("rho"))
# rho varies by year (L&K Table A2 values; Eurostat values fixed 2017-19).
# Efficiencies exist for 2015-2025 (2025 = L&K 2024 carried forward); prices outside are dropped.
n_out  <- sum(!year(prices$date) %in% rho$year)
prices <- filter(prices, year(date) %in% rho$year)
if (n_out > 0) message("Dropped ", n_out, " price days outside ", min(rho$year), "-", max(rho$year))

hub_assignment <- readRDS(file.path(dir_processed, "hub_assignment.rds")) |> select(iso_3_code, hub)
hub_prices <- readRDS(file.path(dir_processed, "hub_prices_daily.rds")) |>
  select(hub, date, p_hub = eur_mwh, the_pre_merger)
stopifnot(setequal(hub_assignment$iso_3_code, unique(rho$iso_3_code)))
iberian_cap <- c(as.Date("2022-06-15"), as.Date("2023-02-26"))   # last binding day: P_GN > cap
iberian_comp <- readRDS(file.path(dir_processed, "iberian_comp_daily.rds")) |> select(date, iberian_comp_eur_mwh)

mc_daily <- expand_grid(iso_3_code = unique(rho$iso_3_code), date = prices$date) |>
  left_join(prices, by = "date") |>
  mutate(year = year(date)) |>
  left_join(rho,    by = c("iso_3_code", "year")) |>
  left_join(hub_assignment, by = "iso_3_code") |>
  left_join(hub_prices, by = c("hub", "date")) |>
  mutate(hub_ttf_fallback = hub != "TTF" & is.na(p_hub),
         p_gas_hub        = if_else(hub == "TTF" | is.na(p_hub), p_gas, p_hub),
         the_pre_merger   = coalesce(the_pre_merger, FALSE) & !hub_ttf_fallback,
         iberian_cap_binding = iso_3_code %in% c("ESP", "PRT") &
                               date >= iberian_cap[1] & date <= iberian_cap[2]) |>
  left_join(iberian_comp, by = "date") |>
  mutate(iberian_comp_eur_mwh = if_else(iso_3_code %in% c("ESP", "PRT"), coalesce(iberian_comp_eur_mwh, 0), 0)) |>
  left_join(ets_periods, by = "iso_3_code") |>
  # ets_to is the first day of the last ETS month: covered up to its month end
  mutate(in_ets = !is.na(ets_from) & date >= ets_from & date < ets_to %m+% months(1)) |>
  mutate(
    p_co2        = case_when(iso_3_code == "GBR" ~ p_co2_gbr,
                             in_ets             ~ p_eua,
                             TRUE               ~ 0),
    co2_gap_gbr  = iso_3_code == "GBR" & date >= as.Date("2021-01-01") & date < uka_start,
    cost_gas_th  = p_gas  + eta["gas"]       * p_co2,   # EUR/MWh_th incl. CO2
    cost_coal_th = p_coal + eta["hard_coal"] * p_co2,
    mc_gas  = cost_gas_th  / rho_gas,
    mc_coal = cost_coal_th / rho_hard_coal,
    spread  = mc_gas - mc_coal,
    gas_dearer       = as.integer(mc_gas > mc_coal),
    # Robustness: EUA for every country (as L&K)
    mc_gas_eua  = (p_gas  + eta["gas"]       * p_eua) / rho_gas,
    mc_coal_eua = (p_coal + eta["hard_coal"] * p_eua) / rho_hard_coal,
    spread_eua  = mc_gas_eua - mc_coal_eua,
    gas_dearer_eua = as.integer(mc_gas_eua > mc_coal_eua),
    gas_dearer_cov25 = as.integer(cost_gas_th / rho_cov25_gas > cost_coal_th / rho_cov25_hard_coal),
    gas_dearer_cov75 = as.integer(cost_gas_th / rho_cov75_gas > cost_coal_th / rho_cov75_hard_coal),
    gas_dearer_lkmean = as.integer(cost_gas_th / rho_lk_mean_gas > cost_coal_th / rho_lk_mean_hard_coal),
    gas_dearer_esfirst = as.integer(cost_gas_th / rho_es_first_gas > cost_coal_th / rho_es_first_hard_coal),
    # Version 2: hub front month (same rho, same p_CO2)
    mc_gas_hub     = (p_gas_hub + eta["gas"] * p_co2) / rho_gas,
    spread_hub     = mc_gas_hub - mc_coal,
    gas_dearer_hub = as.integer(mc_gas_hub > mc_coal)
  ) |>
  select(iso_3_code, date, p_gas, p_coal, p_eua, p_co2, in_ets, co2_gap_gbr, price_filled = any_filled,
         rho_gas, rho_coal = rho_hard_coal, mc_gas, mc_coal, spread,
         gas_dearer, mc_gas_eua, mc_coal_eua, spread_eua, gas_dearer_eua, gas_dearer_cov25, gas_dearer_cov75, gas_dearer_lkmean, gas_dearer_esfirst,
         hub, p_gas_hub, hub_ttf_fallback, the_pre_merger, mc_gas_hub, spread_hub, gas_dearer_hub, iberian_cap_binding, iberian_comp_eur_mwh)

stopifnot(!anyNA(mc_daily$mc_gas), !anyNA(mc_daily$mc_coal), !anyNA(mc_daily$mc_gas_hub),
          with(filter(mc_daily, hub == "TTF"), all(p_gas_hub == p_gas)),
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

cat("\nGBR: country-specific carbon price vs EUA, by year:\n")
mc_daily |> filter(iso_3_code == "GBR") |>
  group_by(year = year(date)) |>
  summarise(p_co2 = mean(p_co2), p_eua = mean(p_eua),
            gas_dearer = mean(gas_dearer), gas_dearer_eua = mean(gas_dearer_eua),
            spread = mean(spread), spread_eua = mean(spread_eua)) |>
  mutate(across(-year, \(x) round(x, 2))) |>
  print(n = 20)
stopifnot(with(filter(mc_daily, iso_3_code != "GBR"), all(p_co2 == if_else(in_ets, p_eua, 0))),
          with(filter(mc_daily, iso_3_code %in% c("BIH", "MKD", "MNE", "SRB", "TUR", "XKX")), all(p_co2 == 0)))

cat("\nCountries/days without a carbon price (p_co2 = 0):\n")
mc_daily |> filter(p_co2 == 0) |> group_by(iso_3_code) |>
  summarise(from = min(date), to = max(date), days = n()) |> print()

cat("\nShare of days gas dearer, non-ETS countries: own price (0) vs EUA:\n")
mc_daily |> filter(iso_3_code %in% c("BIH", "MKD", "MNE", "SRB", "TUR", "XKX")) |>
  group_by(year = year(date)) |>
  summarise(gas_dearer = mean(gas_dearer), gas_dearer_eua = mean(gas_dearer_eua)) |>
  mutate(across(-year, \(x) round(x, 2))) |> print(n = 20)

cat("\nAgreement of the switch with the robustness versions:\n")
mc_daily |>
  summarise(cov25 = mean(gas_dearer == gas_dearer_cov25),
            cov75 = mean(gas_dearer == gas_dearer_cov75),
            lk_mean = mean(gas_dearer == gas_dearer_lkmean),
            es_first = mean(gas_dearer == gas_dearer_esfirst)) |>
  print()

cat("\nSix L&K countries, switching days 2022 (share):\n")
mc_daily |> filter(year(date) == 2022, iso_3_code %in% c("CZE", "DEU", "IRL", "ITA", "NLD", "POL")) |>
  group_by(iso_3_code) |> summarise(share = round(mean(gas_dearer), 2), mean_spread = round(mean(spread), 1)) |>
  print()

cat("\nVersion 2 (hub front month): share of days gas dearer and mean spread by hub, 2022:\n")
mc_daily |> filter(year(date) == 2022) |>
  group_by(hub) |>
  summarise(countries = n_distinct(iso_3_code), ttf_fallback = round(mean(hub_ttf_fallback), 2),
            p_gas = round(mean(p_gas), 1), p_gas_hub = round(mean(p_gas_hub), 1),
            gas_dearer = round(mean(gas_dearer), 2), gas_dearer_hub = round(mean(gas_dearer_hub), 2),
            spread = round(mean(spread), 1), spread_hub = round(mean(spread_hub), 1)) |>
  print()

cat("\nDays with TTF fallback in version 2, by hub country and year (non-TTF hubs):\n")
mc_daily |> filter(hub != "TTF", hub_ttf_fallback) |>
  count(hub, year = year(date)) |> pivot_wider(names_from = hub, values_from = n, values_fill = 0) |>
  print(n = 20)
