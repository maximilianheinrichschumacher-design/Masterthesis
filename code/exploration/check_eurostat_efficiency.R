################################################################################
# Master's thesis: The Carbon Cost of Gas Dependence
# Script: exploration/check_eurostat_efficiency.R
# Purpose: Decision 7 Dec 2026 (decisions_log.md, "Wirkungsgrade"): plant
#          efficiencies rho for the marginal-cost formula come from the
#          Eurostat energy balances. This script checks coverage and
#          plausibility before anything goes into the pipeline.
#
# rho = gross electricity production of main-activity electricity-only plants
#       (nrg_bal_peh, GEP_MAPE, GWh) * 3.6
#     / transformation input of the same plants, energy use
#       (nrg_bal_c, TI_EHG_MAPE_E, TJ)
# per country, year and fuel: natural gas G3000, hard coal = anthracite C0110
# + coking coal C0121 + other bituminous coal C0129 (Eurostat reports these
# grades for power plants, not the aggregate C0100), lignite C0220.
# Electricity-only plants, so CHP heat does not distort rho.
# coverage = GEP_MAPE / GEP (all plants): share of the fuel's power that the
# electricity-only plants represent. Low in CHP-heavy systems (e.g. POL).
#
# Validation: Liebensteiner & Kimani (2026), Table A2 (capacity-weighted
# efficiencies, CZ DE IE IT NL PL, 2015-2023; columns gas, hard coal,
# lignite).
#
# Output: output/tables/checks/eurostat_efficiency.csv      all cells
#         output/tables/checks/eurostat_efficiency_vs_lk.csv  6 countries
################################################################################

source("code/00_setup.R")
dir_checks <- file.path(dir_tables, "checks")

fuels <- c(G3000 = "gas", C0110 = "hard_coal", C0121 = "hard_coal",
           C0129 = "hard_coal", C0220 = "lignite")
iso3 <- function(geo) countrycode(geo, "eurostat", "iso3c", warn = FALSE,
                                  custom_match = c(XK = "XKX", UK = "GBR", EL = "GRC"))

out_raw <- get_eurostat_frozen(
  "nrg_bal_peh",
  filters = list(nrg_bal = c("GEP_MAPE", "GEP"), unit = "GWH", siec = names(fuels),
                 time = 2015:2024),
  type = "code", time_format = "num"
)
in_raw <- get_eurostat_frozen(
  "nrg_bal_c",
  filters = list(nrg_bal = "TI_EHG_MAPE_E", unit = "TJ", siec = names(fuels),
                 time = 2015:2024),
  type = "code", time_format = "num"
)

sum_fuel <- function(x, value_name) {
  x |> mutate(fuel = fuels[siec]) |>
    group_by(geo, year = time, fuel, nrg_bal) |>
    summarise(v = sum(values, na.rm = TRUE), .groups = "drop") |>
    pivot_wider(names_from = nrg_bal, values_from = v)
}
eff <- full_join(
  sum_fuel(out_raw) |> rename(out_gwh = GEP_MAPE, gep_all_gwh = GEP),
  sum_fuel(in_raw)  |> rename(in_tj = TI_EHG_MAPE_E),
  by = c("geo", "year", "fuel")
) |>
  mutate(iso_3_code = iso3(geo),
         rho = if_else(in_tj > 0 & out_gwh > 0, out_gwh * 3.6 / in_tj, NA_real_),
         coverage = if_else(gep_all_gwh > 0, out_gwh / gep_all_gwh, NA_real_)) |>
  filter(!is.na(iso_3_code)) |>
  select(iso_3_code, year, fuel, out_gwh, gep_all_gwh, coverage, in_tj, rho) |>
  arrange(fuel, iso_3_code, year)

write_csv(eff, file.path(dir_checks, "eurostat_efficiency.csv"))

# Coverage and plausibility ----------------------------------------------------
cat("\nCountries with rho available (2017-19, any year):\n")
eff |> filter(year %in% 2017:2019, !is.na(rho)) |>
  distinct(fuel, iso_3_code) |> count(fuel) |> print()

cat("\nDistribution of rho by fuel (all years with input > 0):\n")
eff |> filter(!is.na(rho)) |> group_by(fuel) |>
  summarise(n = n(), p05 = quantile(rho, .05), p25 = quantile(rho, .25),
            median = median(rho), p75 = quantile(rho, .75),
            p95 = quantile(rho, .95), max = max(rho)) |>
  print()

cat("\nMean rho 2017-19 by country (gas | hard coal | lignite):\n")
eff |> filter(year %in% 2017:2019) |> group_by(iso_3_code, fuel) |>
  summarise(rho = mean(rho, na.rm = TRUE), out_twh = sum(out_gwh, na.rm = TRUE) / 3000,
            cov = sum(out_gwh, na.rm = TRUE) / sum(gep_all_gwh, na.rm = TRUE),
            .groups = "drop") |>
  filter(cov > 0) |>
  mutate(cell = sprintf("%.2f (%.1f TWh, %3.0f%%)", rho, out_twh, 100 * cov)) |>
  select(iso_3_code, fuel, cell) |>
  pivot_wider(names_from = fuel, values_from = cell) |>
  print(n = 50)

# Comparison with L&K Table A2 ------------------------------------------------
lk <- tribble(
  ~iso_3_code, ~year, ~gas, ~hard_coal, ~lignite,
  "CZE", 2017, 0.551, 0.394, 0.368, "CZE", 2018, 0.551, 0.394, 0.370, "CZE", 2019, 0.551, 0.394, 0.370,
  "DEU", 2017, 0.512, 0.405, 0.390, "DEU", 2018, 0.514, 0.412, 0.390, "DEU", 2019, 0.514, 0.413, 0.394,
  "IRL", 2017, 0.544, 0.415, NA,    "IRL", 2018, 0.544, 0.415, NA,    "IRL", 2019, 0.544, 0.415, NA,
  "ITA", 2017, 0.582, 0.429, 0.320, "ITA", 2018, 0.582, 0.431, 0.320, "ITA", 2019, 0.582, 0.431, 0.320,
  "NLD", 2017, 0.542, 0.455, NA,    "NLD", 2018, 0.541, 0.467, NA,    "NLD", 2019, 0.539, 0.467, NA,
  "POL", 2017, 0.585, 0.378, 0.366, "POL", 2018, 0.592, 0.379, 0.370, "POL", 2019, 0.589, 0.396, 0.370
) |> pivot_longer(c(gas, hard_coal, lignite), names_to = "fuel", values_to = "rho_lk")

cmp <- lk |> left_join(eff, by = c("iso_3_code", "year", "fuel")) |>
  group_by(iso_3_code, fuel) |>
  summarise(rho_lk = mean(rho_lk), rho_eurostat = mean(rho, na.rm = TRUE),
            out_twh = sum(out_gwh, na.rm = TRUE) / 3000,
            coverage = sum(out_gwh, na.rm = TRUE) / sum(gep_all_gwh, na.rm = TRUE),
            .groups = "drop") |>
  mutate(diff = rho_eurostat - rho_lk)
write_csv(cmp, file.path(dir_checks, "eurostat_efficiency_vs_lk.csv"))
cat("\nEurostat vs L&K Table A2 (means 2017-19):\n")
print(cmp |> mutate(across(where(is.numeric), \(x) round(x, 3))), n = 30)
