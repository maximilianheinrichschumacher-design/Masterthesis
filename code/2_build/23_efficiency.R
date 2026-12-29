################################################################################
# Master's thesis: The Carbon Cost of Gas Dependence
# Script: 2_build/23_efficiency.R
# Purpose: Plant efficiencies rho (electricity output / fuel input) per
#          country, fuel and year for the marginal-cost formula
#          MC = (p_fuel + eta * p_CO2) / rho  (Liebensteiner & Kimani 2026,
#          eq. 1). Decisions 7 Dec 2026 and 21 Dec 2026, decisions_log.md,
#          "Wirkungsgrade".
#
# Rule (decision 21 Dec 2026; one value per country, fuel and year 2015-24):
#   1. Liebensteiner & Kimani (2026) Table A2, the country's value for each
#      year 2015-2024, where available: CZE DEU IRL ITA NLD POL. L&K values
#      are capacity-weighted engineering efficiencies (Platts PowerVision x
#      their Table A1); they change only when units come online or retire,
#      not with dispatch, so annual values are not endogenous to operation.
#   2. Else Eurostat, fixed 2017-19: rho = sum GEP_MAPE (GWh) * 3.6 /
#      sum TI_EHG_MAPE_E (TJ), main-activity electricity-only plants (no
#      CHP). Used only if these plants produce >= 50 % of the fuel's gross
#      electricity (GEP, all plants) AND >= 1 TWh per year on average.
#      Fixed pre-war because Eurostat measures realised operation: values
#      for 2022 would already contain the dispatch response to the crisis.
#   3. Else the mean of the L&K countries in that year.
#   Table A2 ends in 2024; 2025 carries the 2024 L&K values forward
#   (flag rho_carried), so marginal costs cover all price days 2015-2025.
#   The 50 % / 1 TWh thresholds are our own choice (not from the
#   literature). Robustness columns: 25 % / 75 % thresholds, the annual L&K
#   mean for all countries, and the order of 7 Dec (Eurostat before L&K).
#
# Fuels: natural gas G3000; hard coal = anthracite C0110 + coking coal C0121
#   + other bituminous coal C0129 (Eurostat reports these grades for power
#   plants, not the aggregate C0100); lignite C0220.
#
# Input:  Eurostat nrg_bal_peh, nrg_bal_c (frozen, data/raw/eurostat)
#         data/processed/final_panel.rds (country list)
# Output: data/processed/efficiency.rds          country x fuel x year
#         output/tables/checks/efficiency.csv     same, for reading
# Check:  code/checks/check_eurostat_efficiency.R (same queries)
################################################################################

source("code/00_setup.R")

years       <- 2015:2025   # years with prices
lk_years    <- 2015:2024   # years in L&K Table A2
pre_years   <- 2017:2019
min_cov     <- 0.50   # share of the fuel's power from electricity-only plants
min_twh_pa  <- 1      # TWh per year from electricity-only plants
rob_cov     <- c(0.25, 0.75)

fuels <- c(G3000 = "gas", C0110 = "hard_coal", C0121 = "hard_coal",
           C0129 = "hard_coal", C0220 = "lignite")
iso3 <- function(geo) countrycode(geo, "eurostat", "iso3c", warn = FALSE,
                                  custom_match = c(XK = "XKX", UK = "GBR", EL = "GRC"))

# 1. Eurostat (fixed, 2017-19) ---------------------------------------------------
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

# 2. Liebensteiner & Kimani (2026), Table A2, 2015-2024 -------------------------
# Columns natural gas, hard coal, lignite (IE and NL have no lignite plants).
lk <- tribble(
  ~iso_3_code, ~year, ~gas, ~hard_coal, ~lignite,
  "CZE", 2015, 0.551, 0.394, 0.360,  "CZE", 2016, 0.551, 0.394, 0.360,
  "CZE", 2017, 0.551, 0.394, 0.368,  "CZE", 2018, 0.551, 0.394, 0.370,
  "CZE", 2019, 0.551, 0.394, 0.370,  "CZE", 2020, 0.551, 0.394, 0.384,
  "CZE", 2021, 0.551, 0.394, 0.390,  "CZE", 2022, 0.551, 0.394, 0.390,
  "CZE", 2023, 0.551, 0.394, 0.390,  "CZE", 2024, 0.551, 0.394, 0.390,
  "DEU", 2015, 0.503, 0.401, 0.390,  "DEU", 2016, 0.511, 0.404, 0.390,
  "DEU", 2017, 0.512, 0.405, 0.390,  "DEU", 2018, 0.514, 0.412, 0.390,
  "DEU", 2019, 0.514, 0.413, 0.394,  "DEU", 2020, 0.514, 0.415, 0.394,
  "DEU", 2021, 0.516, 0.415, 0.394,  "DEU", 2022, 0.506, 0.416, 0.397,
  "DEU", 2023, 0.524, 0.419, 0.402,  "DEU", 2024, 0.529, 0.419, 0.408,
  "IRL", 2015, 0.544, 0.415, NA,     "IRL", 2016, 0.544, 0.415, NA,
  "IRL", 2017, 0.544, 0.415, NA,     "IRL", 2018, 0.544, 0.415, NA,
  "IRL", 2019, 0.544, 0.415, NA,     "IRL", 2020, 0.544, 0.415, NA,
  "IRL", 2021, 0.541, 0.415, NA,     "IRL", 2022, 0.531, 0.415, NA,
  "IRL", 2023, 0.546, 0.415, NA,     "IRL", 2024, 0.566, 0.415, NA,
  "ITA", 2015, 0.582, 0.429, 0.320,  "ITA", 2016, 0.582, 0.429, 0.320,
  "ITA", 2017, 0.582, 0.429, 0.320,  "ITA", 2018, 0.582, 0.431, 0.320,
  "ITA", 2019, 0.582, 0.431, 0.320,  "ITA", 2020, 0.583, 0.434, 0.320,
  "ITA", 2021, 0.583, 0.434, 0.320,  "ITA", 2022, 0.583, 0.434, 0.320,
  "ITA", 2023, 0.583, 0.434, 0.320,  "ITA", 2024, 0.583, 0.434, 0.320,
  "NLD", 2015, 0.547, 0.437, NA,     "NLD", 2016, 0.543, 0.455, NA,
  "NLD", 2017, 0.542, 0.455, NA,     "NLD", 2018, 0.541, 0.467, NA,
  "NLD", 2019, 0.539, 0.467, NA,     "NLD", 2020, 0.537, 0.467, NA,
  "NLD", 2021, 0.537, 0.467, NA,     "NLD", 2022, 0.537, 0.467, NA,
  "NLD", 2023, 0.544, 0.467, NA,     "NLD", 2024, 0.544, 0.467, NA,
  "POL", 2015, 0.592, 0.370, 0.366,  "POL", 2016, 0.592, 0.372, 0.366,
  "POL", 2017, 0.585, 0.378, 0.366,  "POL", 2018, 0.592, 0.379, 0.370,
  "POL", 2019, 0.589, 0.396, 0.370,  "POL", 2020, 0.587, 0.400, 0.375,
  "POL", 2021, 0.587, 0.401, 0.375,  "POL", 2022, 0.588, 0.404, 0.375,
  "POL", 2023, 0.588, 0.410, 0.375,  "POL", 2024, 0.588, 0.410, 0.375
) |>
  pivot_longer(c(gas, hard_coal, lignite), names_to = "fuel", values_to = "rho_lk_country") |>
  filter(!is.na(rho_lk_country))
stopifnot(setequal(unique(lk$year), lk_years),
          all(count(lk, iso_3_code, fuel)$n == length(lk_years)))
# Table A2 ends in 2024: later years carry the 2024 value forward (L&K values
# change only when units come online or retire). Flag rho_carried.
lk <- bind_rows(
  lk,
  expand_grid(lk |> filter(year == max(lk_years)) |> select(-year),
              year = setdiff(years, lk_years))
)

lk_mean <- lk |> group_by(fuel, year) |>
  summarise(rho_lk_mean = mean(rho_lk_country), .groups = "drop")
# 2017-19 mean of the L&K country values, kept for the comparison with Eurostat
lk_pre <- lk |> filter(year %in% pre_years) |> group_by(iso_3_code, fuel) |>
  summarise(rho_lk_country_1719 = mean(rho_lk_country), .groups = "drop")

# 3. Apply the rule to all panel countries and years -----------------------------
countries <- readRDS(file.path(dir_processed, "final_panel.rds")) |>
  distinct(iso_3_code) |> pull()

eurostat_usable <- function(d, cov_threshold) {
  !is.na(d$rho_eurostat) & !is.na(d$coverage) &
    d$coverage >= cov_threshold & d$out_twh_pa >= min_twh_pa
}
pick_rho <- function(d, cov_threshold) {
  case_when(!is.na(d$rho_lk_country)       ~ d$rho_lk_country,
            eurostat_usable(d, cov_threshold) ~ d$rho_eurostat,
            TRUE                           ~ d$rho_lk_mean)
}
# Robustness: order of 7 Dec 2026, Eurostat before the L&K country value
pick_rho_es_first <- function(d) {
  case_when(eurostat_usable(d, min_cov)   ~ d$rho_eurostat,
            !is.na(d$rho_lk_country)       ~ d$rho_lk_country,
            TRUE                           ~ d$rho_lk_mean)
}

efficiency <- expand_grid(iso_3_code = countries, fuel = unique(fuels), year = years) |>
  left_join(eurostat_pre, by = c("iso_3_code", "fuel")) |>
  left_join(lk,           by = c("iso_3_code", "fuel", "year")) |>
  left_join(lk_pre,       by = c("iso_3_code", "fuel")) |>
  left_join(lk_mean,      by = c("fuel", "year"))

efficiency <- efficiency |>
  mutate(
    rho_source   = case_when(!is.na(rho_lk_country)            ~ "lk_country",
                             eurostat_usable(efficiency, min_cov) ~ "eurostat",
                             TRUE                               ~ "lk_mean"),
    rho          = pick_rho(efficiency, min_cov),
    rho_cov25    = pick_rho(efficiency, rob_cov[1]),
    rho_cov75    = pick_rho(efficiency, rob_cov[2]),
    rho_es_first = pick_rho_es_first(efficiency),
    rho_carried  = rho_source != "eurostat" & !year %in% lk_years
  ) |>
  select(iso_3_code, fuel, year, rho, rho_source, rho_carried, rho_eurostat, coverage, out_twh_pa,
         rho_lk_country, rho_lk_country_1719, rho_lk_mean, rho_cov25, rho_cov75, rho_es_first) |>
  arrange(fuel, iso_3_code, year)

# Sanity checks -----------------------------------------------------------------
stopifnot(!anyNA(efficiency$rho),
          all(efficiency$rho > 0.25 & efficiency$rho < 0.65),
          !anyDuplicated(efficiency[c("iso_3_code", "fuel", "year")]),
          # source is the same in every year of a country and fuel
          all(count(distinct(efficiency, iso_3_code, fuel, rho_source), iso_3_code, fuel)$n == 1))

saveRDS(efficiency, file.path(dir_processed, "efficiency.rds"))
write_csv(efficiency, file.path(dir_tables, "checks", "efficiency.csv"))

cat("\nSource of rho by fuel (countries):\n")
print(efficiency |> distinct(iso_3_code, fuel, rho_source) |> count(fuel, rho_source) |>
        pivot_wider(names_from = rho_source, values_from = n, values_fill = 0))
cat("\nCountry values (range 2015-24, source):\n")
efficiency |>
  group_by(iso_3_code, fuel) |>
  summarise(cell = paste(if (min(rho) == max(rho)) sprintf("%.3f", min(rho))
                         else sprintf("%.3f-%.3f", min(rho), max(rho)),
                         c(eurostat = "E", lk_country = "LK", lk_mean = "m")[[first(rho_source)]]),
            .groups = "drop") |>
  pivot_wider(names_from = fuel, values_from = cell) |>
  print(n = 50)
