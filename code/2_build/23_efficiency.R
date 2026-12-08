################################################################################
# Master's thesis: The Carbon Cost of Gas Dependence
# Script: 2_build/23_efficiency.R
# Purpose: Plant efficiencies rho (electricity output / fuel input) per
#          country and fuel for the marginal-cost formula
#          MC = (p_fuel + eta * p_CO2) / rho  (Liebensteiner & Kimani 2026,
#          eq. 1). Decision 7 Dec 2026, decisions_log.md, "Wirkungsgrade".
#
# Rule (one fixed value per country and fuel, pre-war 2017-19):
#   1. Eurostat: rho = sum GEP_MAPE (GWh) * 3.6 / sum TI_EHG_MAPE_E (TJ) over
#      2017-19, main-activity electricity-only plants (no CHP). Used only if
#      these plants produce >= 50 % of the fuel's gross electricity (GEP, all
#      plants) AND >= 1 TWh per year on average.
#   2. Else Liebensteiner & Kimani (2026) Table A2 for the country (mean
#      2017-19): CZE DEU IRL ITA NLD POL.
#   3. Else the mean of the L&K countries (2017-19).
#   The 50 % / 1 TWh thresholds are our own choice (not from the
#   literature); robustness columns for 25 % / 75 % and the L&K mean.
#
# Fuels: natural gas G3000; hard coal = anthracite C0110 + coking coal C0121
#   + other bituminous coal C0129 (Eurostat reports these grades for power
#   plants, not the aggregate C0100); lignite C0220.
# Why fixed pre-war values: Eurostat measures actual operation, so values
#   for 2022 would already contain the dispatch response to the crisis
#   (part load, fewer hours); yearly values of small systems are noisy;
#   L&K's values barely change over time.
#
# Input:  Eurostat nrg_bal_peh, nrg_bal_c (frozen, data/raw/eurostat)
#         data/processed/final_panel.rds (country list)
# Output: data/processed/efficiency.rds          country x fuel
#         output/tables/checks/efficiency.csv     same, for reading
# Check:  code/checks/check_eurostat_efficiency.R (same queries)
################################################################################

source("code/00_setup.R")

pre_years   <- 2017:2019
min_cov     <- 0.50   # share of the fuel's power from electricity-only plants
min_twh_pa  <- 1      # TWh per year from electricity-only plants
rob_cov     <- c(0.25, 0.75)

fuels <- c(G3000 = "gas", C0110 = "hard_coal", C0121 = "hard_coal",
           C0129 = "hard_coal", C0220 = "lignite")
iso3 <- function(geo) countrycode(geo, "eurostat", "iso3c", warn = FALSE,
                                  custom_match = c(XK = "XKX", UK = "GBR", EL = "GRC"))

# 1. Eurostat ------------------------------------------------------------------
# Same queries as the check script, so the same frozen files are read.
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

sum_fuel <- function(x) {
  x |>
    filter(time %in% pre_years) |>
    mutate(fuel = fuels[siec]) |>
    group_by(geo, fuel, nrg_bal) |>
    summarise(v = sum(values, na.rm = TRUE), .groups = "drop") |>
    pivot_wider(names_from = nrg_bal, values_from = v)
}

eurostat_pre <- full_join(sum_fuel(out_raw), sum_fuel(in_raw), by = c("geo", "fuel")) |>
  transmute(
    iso_3_code = iso3(geo), fuel,
    out_twh_pa   = GEP_MAPE / 1000 / length(pre_years),
    coverage     = if_else(GEP > 0, GEP_MAPE / GEP, NA_real_),
    rho_eurostat = if_else(TI_EHG_MAPE_E > 0 & GEP_MAPE > 0,
                           GEP_MAPE * 3.6 / TI_EHG_MAPE_E, NA_real_)
  ) |>
  filter(!is.na(iso_3_code))

# 2. Liebensteiner & Kimani (2026), Table A2, 2017-19 ---------------------------
# Columns gas, hard coal, lignite (IE and NL have no lignite).
lk <- tribble(
  ~iso_3_code, ~year, ~gas, ~hard_coal, ~lignite,
  "CZE", 2017, 0.551, 0.394, 0.368, "CZE", 2018, 0.551, 0.394, 0.370, "CZE", 2019, 0.551, 0.394, 0.370,
  "DEU", 2017, 0.512, 0.405, 0.390, "DEU", 2018, 0.514, 0.412, 0.390, "DEU", 2019, 0.514, 0.413, 0.394,
  "IRL", 2017, 0.544, 0.415, NA,    "IRL", 2018, 0.544, 0.415, NA,    "IRL", 2019, 0.544, 0.415, NA,
  "ITA", 2017, 0.582, 0.429, 0.320, "ITA", 2018, 0.582, 0.431, 0.320, "ITA", 2019, 0.582, 0.431, 0.320,
  "NLD", 2017, 0.542, 0.455, NA,    "NLD", 2018, 0.541, 0.467, NA,    "NLD", 2019, 0.539, 0.467, NA,
  "POL", 2017, 0.585, 0.378, 0.366, "POL", 2018, 0.592, 0.379, 0.370, "POL", 2019, 0.589, 0.396, 0.370
) |>
  pivot_longer(c(gas, hard_coal, lignite), names_to = "fuel", values_to = "rho") |>
  filter(!is.na(rho))

lk_country <- lk |> group_by(iso_3_code, fuel) |>
  summarise(rho_lk_country = mean(rho), .groups = "drop")
lk_mean <- lk_country |> group_by(fuel) |>
  summarise(rho_lk_mean = mean(rho_lk_country), .groups = "drop")

# 3. Apply the rule to all panel countries -------------------------------------
countries <- readRDS(file.path(dir_processed, "final_panel.rds")) |>
  distinct(iso_3_code) |> pull()

pick_rho <- function(d, cov_threshold) {
  ok <- !is.na(d$rho_eurostat) & !is.na(d$coverage) &
        d$coverage >= cov_threshold & d$out_twh_pa >= min_twh_pa
  case_when(ok ~ d$rho_eurostat,
            !is.na(d$rho_lk_country) ~ d$rho_lk_country,
            TRUE ~ d$rho_lk_mean)
}

efficiency <- expand_grid(iso_3_code = countries, fuel = unique(fuels)) |>
  left_join(eurostat_pre, by = c("iso_3_code", "fuel")) |>
  left_join(lk_country,   by = c("iso_3_code", "fuel")) |>
  left_join(lk_mean,      by = "fuel")

efficiency <- efficiency |>
  mutate(
    eurostat_ok = !is.na(rho_eurostat) & !is.na(coverage) &
                  coverage >= min_cov & out_twh_pa >= min_twh_pa,
    rho_source  = case_when(eurostat_ok ~ "eurostat",
                            !is.na(rho_lk_country) ~ "lk_country",
                            TRUE ~ "lk_mean"),
    rho         = pick_rho(efficiency, min_cov),
    rho_cov25   = pick_rho(efficiency, rob_cov[1]),
    rho_cov75   = pick_rho(efficiency, rob_cov[2])
  ) |>
  select(iso_3_code, fuel, rho, rho_source, rho_eurostat, coverage, out_twh_pa,
         rho_lk_country, rho_lk_mean, rho_cov25, rho_cov75) |>
  arrange(fuel, iso_3_code)

# Sanity checks -----------------------------------------------------------------
stopifnot(!anyNA(efficiency$rho),
          all(efficiency$rho > 0.25 & efficiency$rho < 0.65))

saveRDS(efficiency, file.path(dir_processed, "efficiency.rds"))
write_csv(efficiency, file.path(dir_tables, "checks", "efficiency.csv"))

cat("\nSource of rho by fuel:\n")
print(count(efficiency, fuel, rho_source) |>
        pivot_wider(names_from = rho_source, values_from = n, values_fill = 0))
cat("\nCountry values (rho, source):\n")
efficiency |>
  mutate(cell = sprintf("%.3f %s", rho, c(eurostat = "E", lk_country = "LK", lk_mean = "m")[rho_source])) |>
  select(iso_3_code, fuel, cell) |>
  pivot_wider(names_from = fuel, values_from = cell) |>
  print(n = 50)
