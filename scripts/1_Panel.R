################################################################################
# Master's thesis: Russian gas exposure and carbon intensity of electricity
# Script: build_panel.R
# Purpose: Build the country x month estimation panel (2015-2024)
#
# Output: final_panel, one row per country x month, with
#   - outcomes (Ember, monthly)
#   - pre-war exposure and controls (2017-2019 averages, time-invariant)
#
# Structure:
#   0. Setup
#   1. Eurostat data (annual)
#   2. Ember electricity data (monthly)
#   3. Monthly panel (wide)
#   4. Pre-war variables from Ember (2017-2019)
#   5. Pre-war variables from Eurostat (2017-2019)
#   6. Exposure index and country-level table
#   7. Final panel
#   8. Checks
#   9. Save
################################################################################


################################################################################
# 0. Setup
################################################################################

library(eurostat)
library(dplyr)
library(tidyr)
library(readr)
library(janitor)
library(lubridate)
library(countrycode)

# Sample period and pre-war base period (see exposé)
sample_years <- 2015:2024
prewar_years <- 2017:2019

# Countries excluded as directly affected by the war (ISO-3)
excluded_countries <- c("RUS", "UKR", "BLR")


################################################################################
# 1. Eurostat data (annual)
################################################################################
# All downloads use type = "code", so column names are built from Eurostat
# codes (e.g. gas_dep_ru, cap_c0000) and are stable and predictable.
# Country codes are Eurostat codes (e.g. EL for Greece) and are converted
# to ISO-3 at the end of this section.

# ---- 1.1 Natural gas balance (TJ, gross calorific value) ---------------------
# NRG_E: energy sector use, FC: final consumption, FC_E / FC_NE: energy /
# non-energy use, ID: inland deliveries, IC_CAL / IC_OBS: gross inland
# consumption (calculated / observed). Used for robustness exposure measures.
gas_consumption <- get_eurostat(
  id = "nrg_cb_gas",
  filters = list(
    nrg_bal = c("NRG_E", "FC", "FC_E", "FC_NE", "ID", "IC_CAL", "IC_OBS"),
    siec    = "G3000",
    unit    = "TJ_GCV",
    time    = 2010:2024
  ),
  type = "code",
  time_format = "num"
) |>
  select(geo, time, nrg_bal, values) |>
  pivot_wider(names_from = nrg_bal, values_from = values,
              names_prefix = "gas_") |>
  clean_names()

# ---- 1.2 Oil and petroleum product imports (thousand tonnes) -----------------
# Imports from Russia and total imports; robustness exposure measure.
oil_import <- get_eurostat(
  id = "nrg_ti_oil",
  filters = list(
    partner = c("RU", "TOTAL"),
    siec    = "O4000",
    unit    = "THS_T",
    time    = 2010:2024
  ),
  type = "code",
  time_format = "num"
) |>
  select(geo, time, partner, values) |>
  pivot_wider(names_from = partner, values_from = values,
              names_prefix = "oil_import_") |>
  clean_names()

# ---- 1.3 Solid fossil fuel imports (thousand tonnes) -------------------------
# Imports from Russia and total imports; robustness exposure measure.
coal_import <- get_eurostat(
  id = "nrg_ti_sff",
  filters = list(
    partner = c("RU", "TOTAL"),
    siec    = "C0000X0350-0370",
    unit    = "THS_T",
    time    = 2010:2024
  ),
  type = "code",
  time_format = "num"
) |>
  select(geo, time, partner, values) |>
  pivot_wider(names_from = partner, values_from = values,
              names_prefix = "coal_import_") |>
  clean_names()

# ---- 1.4 Natural gas import dependency by country of origin (%) --------------
# Share of a country's gas supply originating in each partner country,
# corrected for transit. gas_dep_ru is the first factor of the exposure index.
gas_import_dependency <- get_eurostat(
  id = "nrg_ind_idogas",
  filters = list(
    partner = c("RU", "TOTAL", "NO", "QA", "US", "UK", "NG", "DZ"),
    siec    = "G3000",
    unit    = "PC",
    time    = 2015:2020
  ),
  type = "code",
  time_format = "num"
) |>
  select(geo, time, partner, values) |>
  pivot_wider(names_from = partner, values_from = values,
              names_prefix = "gas_dep_") |>
  clean_names()

# ---- 1.5 Net maximum electrical capacity (MW) --------------------------------
# Used for the pre-war coal capacity share (control).
capacity <- get_eurostat(
  id = "nrg_inf_epc",
  filters = list(
    plant_tec = "CAP_NET_ELC",
    operator  = "TOTAL",
    unit      = "MW",
    siec = c(
      "TOTAL",        # total
      "G3000",        # natural gas
      "C0000",        # coal and manufactured gases
      "O4000",        # oil and petroleum products
      "N9000",        # nuclear fuels
      "RA100",        # hydro
      "RA200",        # geothermal
      "RA300",        # wind
      "RA420",        # solar photovoltaic
      "R5000_W6000"   # biofuels and waste
    ),
    time = 2010:2024
  ),
  type = "code",
  time_format = "num"
) |>
  select(geo, time, siec, values) |>
  pivot_wider(names_from = siec, values_from = values,
              names_prefix = "cap_") |>
  clean_names()

# ---- 1.6 Merge Eurostat datasets ---------------------------------------------
eurostat_panel <- gas_consumption |>
  full_join(oil_import,            by = c("geo", "time")) |>
  full_join(coal_import,           by = c("geo", "time")) |>
  full_join(capacity,              by = c("geo", "time")) |>
  full_join(gas_import_dependency, by = c("geo", "time")) |>
  arrange(geo, time)

# ---- 1.7 Russian shares of oil and coal imports (%) --------------------------
# Set to NA where total imports are zero (avoids NaN / Inf).
eurostat_panel <- eurostat_panel |>
  mutate(
    oil_share_ru_pct  = ifelse(oil_import_total  > 0,
                               oil_import_ru  / oil_import_total  * 100, NA),
    coal_share_ru_pct = ifelse(coal_import_total > 0,
                               coal_import_ru / coal_import_total * 100, NA)
  )

# ---- 1.8 Convert Eurostat country codes to ISO-3 -----------------------------
# Aggregates (EU27_2020, EA20, ...) have no ISO code and are dropped.
# Check the warning: it should list aggregates only.
eurostat_panel <- eurostat_panel |>
  mutate(iso3 = countrycode(geo, origin = "eurostat", destination = "iso3c",
                            custom_match = c("XK" = "XKX"))) |>
  filter(!is.na(iso3))


################################################################################
# 2. Ember electricity data (monthly)
################################################################################
# Ember monthly generation data, downloaded as CSV (semicolon-separated,
# comma as decimal mark for most numeric columns).

electricity_data <- read_delim(
  "C:/Masterarbeit_Daten/01. European Electricity Generation and Emissions 2015–2026/release_generation_monthly_lower.csv",
  delim = ";"
) |>
  clean_names() |>
  rename(geo = area) |>
  mutate(
    date  = dmy(date),   # text date to Date (first of month)
    year  = year(date),
    month = month(date)  # calendar month 1-12, used for country x month FE
  )

# Keep individual countries only: drops EU and regional aggregates,
# war-affected countries, and months outside the sample period.
country_rows <- electricity_data |>
  filter(area_type == "Country or economy",
         !iso_3_code %in% excluded_countries,
         year %in% sample_years)


################################################################################
# 3. Monthly panel (wide)
################################################################################

# Sources kept as panel variables (values of electricity_source).
# Note: "Total generation" is spelled with a lowercase g in Ember.
sources <- c("Coal", "Gas", "Wind", "Solar", "Hydro", "Nuclear",
             "Fossil", "Renewables", "Total generation",
             "Net imports", "Demand")

# Individual, non-overlapping sources. Only used for summation checks and a
# possible direct-combustion intensity, never for the panel itself.
# Note: is_aggregated_source is unreliable for coal (Hard coal is flagged
# TRUE, Lignite FALSE), and Net imports is flagged FALSE although it is not
# generation. Hence this explicit list instead of the flag.
individual_sources <- c("Coal", "Gas", "Other fossil", "Nuclear", "Hydro",
                        "Bioenergy", "Onshore wind", "Offshore wind",
                        "Solar", "Other renewables")

# Metrics kept per source (stored as text with comma decimals in Ember)
metrics <- c("generation_t_wh", "share_of_generation_percent")

# ---- 3.1 Generation and shares by source -------------------------------------
# One row per country x month, one column per metric x source,
# e.g. generation_t_wh_coal, share_of_generation_percent_gas.
electricity_wide <- country_rows |>
  filter(electricity_source %in% sources) |>
  mutate(across(all_of(metrics), ~ as.numeric(gsub(",", ".", .)))) |>
  pivot_wider(id_cols     = c(geo, iso_3_code, date, year, month),
              names_from  = electricity_source,
              values_from = all_of(metrics)) |>
  clean_names() |>
  # Shares are not meaningful for net imports and demand
  select(-any_of(c("share_of_generation_percent_net_imports",
                   "share_of_generation_percent_demand")))

# ---- 3.2 Carbon intensity and total emissions --------------------------------
# Taken from the "Total generation" row: intensity of the whole power mix.
# The intensity on individual source rows is Ember's lifecycle emission
# factor per technology and is not used.
# ci_gen is already numeric; emissions are stored as text with comma decimals.
intensity <- country_rows |>
  filter(electricity_source == "Total generation") |>
  transmute(geo, date,
            ci_gen       = emissions_intensity_g_co2e_k_wh,              # gCO2e/kWh, lifecycle
            emissions_mt = as.numeric(gsub(",", ".", emissions_mt_co2e)))  # MtCO2e

monthly <- electricity_wide |>
  left_join(intensity, by = c("geo", "date"))

# ---- 3.3 Weather controls (ERA5, Copernicus) ---------------------------------
# One CSV per variable; the variable code follows "T639_" in the file name.
# Each file has a Date column and one column per country (ISO-2 codes).
#   HDD / CDD / EDD: heating / cooling / energy degree days (°C)
#   WON: onshore wind potential, SPV: solar PV potential
#   IWP: capacity-weighted precipitation

era5_files <- list.files("C:/Masterarbeit_Daten/06. Era5/",
                         pattern = "\\.csv$", full.names = TRUE)

weather_raw <- era5_files |>
  set_names(basename(era5_files)) |>
  map_dfr(~ read_csv(.x, comment = "#", show_col_types = FALSE), .id = "file") |>
  mutate(variable = str_extract(file, "(?<=T639_)[A-Z]{3}")) |>
  pivot_longer(cols = -c(file, Date, variable),
               names_to = "iso2", values_to = "value") |>
  mutate(year = year(Date), month = month(Date)) |>
  filter(year %in% sample_years)

# Aggregate to country x month. If the files are already monthly, this
# leaves the values unchanged (one value per group). If they are daily,
# degree days and precipitation are summed and potentials are averaged.
# No na.rm: a missing day gives NA for the month instead of a biased value.
weather <- weather_raw |>
  group_by(iso2, year, month, variable) |>
  summarise(value = if (first(variable) %in% c("HDD", "CDD", "EDD", "IWP"))
    sum(value) else mean(value),
    n_obs = n(),
    .groups = "drop")

# Check: n_obs = 1 for monthly files, 28-31 for daily files
weather |> count(variable, n_obs)

weather <- weather |>
  select(-n_obs) |>
  pivot_wider(names_from = variable, values_from = value) |>
  rename(hdd       = HDD,
         cdd       = CDD,
         edd       = EDD,
         wind_pot  = WON,
         solar_pot = SPV,
         precip    = IWP) |>
  # ISO-2 to ISO-3 for the join with Ember (Kosovo has no official code)
  mutate(iso_3_code = countrycode(iso2, origin = "iso2c", destination = "iso3c",
                                  custom_match = c("XK" = "XKX"))) |>
  filter(!is.na(iso_3_code)) |>
  select(-iso2)

monthly <- monthly |>
  left_join(weather, by = c("iso_3_code", "year", "month"))


################################################################################
# 4. Pre-war variables from Ember (2017-2019)
################################################################################
# Generation-weighted shares: total TWh over the three years divided by
# total generation, rather than the mean of monthly percentages.

prewar_ember <- monthly |>
  filter(year %in% prewar_years) |>
  group_by(iso_3_code) |>
  summarise(
    gas_share_gen_pre  = sum(generation_t_wh_gas,        na.rm = TRUE) /
      sum(generation_t_wh_total_generation, na.rm = TRUE),
    coal_share_gen_pre = sum(generation_t_wh_coal,       na.rm = TRUE) /
      sum(generation_t_wh_total_generation, na.rm = TRUE),
    ren_share_gen_pre  = sum(generation_t_wh_renewables, na.rm = TRUE) /
      sum(generation_t_wh_total_generation, na.rm = TRUE),
    n_months_pre       = n(),   # should be 36
    .groups = "drop"
  )


################################################################################
# 5. Pre-war variables from Eurostat (2017-2019)
################################################################################
# Annual values averaged over the base period. Shares converted to 0-1.

prewar_eurostat <- eurostat_panel |>
  filter(time %in% prewar_years) |>
  group_by(iso3) |>
  summarise(
    ru_share_gas_pre   = mean(gas_dep_ru, na.rm = TRUE) / 100,
    coal_cap_share_pre = mean(cap_c0000 / cap_total, na.rm = TRUE),
    oil_share_ru_pre   = mean(oil_share_ru_pct,  na.rm = TRUE) / 100,
    coal_share_ru_pre  = mean(coal_share_ru_pct, na.rm = TRUE) / 100,
    .groups = "drop"
  ) |>
  # mean() of only NAs returns NaN; convert to NA
  mutate(across(where(is.numeric), ~ ifelse(is.nan(.), NA, .)))


################################################################################
# 6. Exposure index and country-level table
################################################################################

# Countries with no Russian gas dependence for structural reasons
# (e.g. net exporters). Fill in after inspecting the NA list in section 8.
structural_zero <- c()   # e.g. c("NOR")

country_vars <- prewar_ember |>
  inner_join(prewar_eurostat, by = c("iso_3_code" = "iso3")) |>
  mutate(
    exp_zero_flag    = iso_3_code %in% structural_zero,
    ru_share_gas_pre = ifelse(exp_zero_flag, 0, ru_share_gas_pre),
    # Exposure E_i = RU_i x G_i
    exposure         = ru_share_gas_pre * gas_share_gen_pre
  ) |>
  # Main sample: countries with non-missing exposure
  filter(!is.na(exposure)) |>
  # Standardise on the main sample: mean 0, SD 1
  mutate(exposure_std = as.numeric(scale(exposure)))


################################################################################
# 7. Final panel
################################################################################
# inner_join keeps only countries with both Ember and Eurostat data
# (main sample as defined in the exposé).

final_panel <- monthly |>
  inner_join(country_vars, by = "iso_3_code") |>
  arrange(geo, date)


################################################################################
# 8. Checks
################################################################################

# 8.1 Duplicated country-months: should return zero rows
final_panel |> count(iso_3_code, date) |> filter(n > 1)

# 8.2 Months per country: should be 120 (2015-2024)
final_panel |> count(geo) |> print(n = Inf)

# 8.3 Countries dropped when joining Ember and Eurostat
setdiff(unique(monthly$iso_3_code), country_vars$iso_3_code)

# 8.4 Countries with missing Russian gas share before the structural-zero
#     decision: candidates for structural_zero (section 6)
prewar_eurostat |> filter(is.na(ru_share_gas_pre)) |> pull(iso3)

# 8.5 Pre-war months per country: should be 36
prewar_ember |> filter(n_months_pre != 36)

# 8.6 Missing values per column
final_panel |> summarise(across(everything(), ~ sum(is.na(.)))) |> t()

# 8.7 Plausibility of the main variables
summary(final_panel$ci_gen)
summary(country_vars$exposure)

# 8.8 Individual sources add up to total generation (diff close to 0)
country_rows |>
  mutate(gen = as.numeric(gsub(",", ".", generation_t_wh))) |>
  group_by(iso_3_code, date) |>
  summarise(sum_individual = sum(gen[electricity_source %in% individual_sources], na.rm = TRUE),
            total          = sum(gen[electricity_source == "Total generation"], na.rm = TRUE),
            .groups = "drop") |>
  mutate(diff = sum_individual - total) |>
  summary()


################################################################################
# 9. Save
################################################################################

dir.create("data/processed", recursive = TRUE, showWarnings = FALSE)
saveRDS(final_panel,  "data/processed/final_panel.rds")
saveRDS(country_vars, "data/processed/country_vars.rds")