################################################################################
# Master's thesis: Russian gas exposure and carbon intensity of electricity
# Script: 02_build_panel.R
# Purpose: Build the country x month estimation panel
#
# Input from 01_gas_origin_flows.R (run first, see run_all.R):
#   gas_origin_eurostat.rds, gas_origin_flows.rds  Russian share of gas supply
#
# Column order of final_panel: identifiers and sample flags, main outcome
# (ci_gen), exposure from both data sources (Eurostat, flows), exposure
# ingredients, pre-war controls, weather, mechanism outcomes, robustness
# variables, then the other base periods.
#
# Output:
#   final_panel      one row per country x month, all available months, with
#                    outcomes, weather controls and country-level pre-war
#                    variables for several base periods
#   ember_annual     annual Ember ingredients per country x year
#   eurostat_annual  annual Eurostat ingredients per country x year
#   build_country_vars()  builds pre-war variables for any base period
#
# Design choices kept flexible (decided in the analysis, not here):
#   - base period of the exposure index and pre-war controls
#   - estimation period (main_period flags 2015-2024, data are not cut)
#
# Structure:
#   0. Setup
#   1. Eurostat data (annual)
#   2. Ember electricity data (monthly)
#   3. Monthly panel (wide) incl. weather
#   4. Annual ingredients from Ember (country x year)
#   5. Annual ingredients from Eurostat (country x year)
#   6. Country-level pre-war variables for chosen base periods
#   7. Final panel
#   8. Checks
#   9. Save
################################################################################


################################################################################
# 0. Setup
################################################################################

# Packages, paths and design settings (main_period_years, base_periods,
# excluded_countries, structural_zero) are defined in 00_setup.R.
source("code/00_setup.R")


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
gas_consumption <- get_eurostat_frozen(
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
oil_import <- get_eurostat_frozen(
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
coal_import <- get_eurostat_frozen(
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
gas_import_dependency <- get_eurostat_frozen(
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
# Used for the pre-war solid-fuel capacity share (control).
# C0000 counts only plants that burn coal and nothing else. Countries report
# coal plants differently: Italy, Czechia, Hungary and Ireland put (most of)
# theirs in the multi-fuel categories SF_LF, SF_G3000 and SF_LF_G3000, so
# C0000 alone is near zero there. The solid-fuel capacity share therefore
# adds the three multi-fuel categories that can burn solid fuels (section 5).
# Note: "solid fuels" also include oil shale (Estonia) and peat (Finland).
capacity <- get_eurostat_frozen(
  id = "nrg_inf_epc",
  filters = list(
    plant_tec = "CAP_NET_ELC",
    operator  = "TOTAL",
    unit      = "MW",
    siec = c(
      "TOTAL",        # total
      "G3000",        # natural gas
      "C0000",        # coal and manufactured gases (single-fuel plants)
      "SF_LF",        # multi-fuel: solid + liquid fuels
      "SF_G3000",     # multi-fuel: solid fuels + natural gas
      "SF_LF_G3000",  # multi-fuel: solid + liquid fuels + natural gas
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
    # No coal imports at all (e.g. Malta) means no Russian coal: 0, not NA
    # (19 Nov 2026; MLT dropped out of regressions with this control)
    coal_share_ru_pct = case_when(coal_import_total > 0 ~ coal_import_ru / coal_import_total * 100,
                                  coal_import_total == 0 ~ 0,
                                  TRUE ~ NA_real_)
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
# comma as decimal mark).
# The locale is essential: without it, readr treats the comma as a
# thousands separator and reads e.g. an intensity of "453,329" as 453329.

electricity_data <- read_delim(
  path_ember,
  delim  = ";",
  locale = locale(decimal_mark = ",", grouping_mark = ".")
) |>
  clean_names() |>
  rename(geo = area) |>
  mutate(
    date  = dmy(date),   # text date to Date
    year  = year(date),
    month = month(date)  # calendar month 1-12, used for country x month FE
  )

# Keep individual countries only: drops EU and regional aggregates and
# war-affected countries. All available months are kept.
country_rows <- electricity_data |>
  filter(area_type == "Country or economy",
         !iso_3_code %in% excluded_countries)


################################################################################
# 3. Monthly panel (wide) incl. weather
################################################################################

# Sources kept as panel variables (values of electricity_source).
# Note: "Total generation" is spelled with a lowercase g in Ember.
sources <- c("Coal", "Gas", "Wind", "Solar", "Hydro", "Nuclear",
             "Fossil", "Renewables", "Total generation",
             "Net imports", "Demand",
             # added 19 Nov 2026: fuel detail for fossil-share outcomes.
             # Hard coal + Lignite = Coal where Ember splits coal (28 of 36
             # countries); elsewhere the split is missing (not set to 0)
             "Hard coal", "Lignite", "Bioenergy", "Other fossil")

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

# ---- 3.1b Structural zeros by fuel -------------------------------------------
# Ember leaves out a fuel in months a country does not use it (e.g. nuclear in
# Austria, coal in Norway, net imports in Cyprus). Ember's total generation
# equals the sum of the reported sources (check 8.10, max. diff 0.002 TWh),
# so a missing fuel is 0 in Ember's own accounting. Set to 0 wherever total
# generation exists; gen_zero_filled counts the filled fuels per row.
# Full list by country and fuel: Claude Doc "Panel-Check: Nullen und Exposure".
# Hard coal and lignite are excluded: Ember splits coal only for some
# countries, so a missing split is unknown, not 0. They are set to 0 only
# where coal itself is 0 (after the fill below).
fuel_cols <- names(electricity_wide)[
  str_detect(names(electricity_wide), "^(generation_t_wh|share_of_generation_percent)_") &
    !str_detect(names(electricity_wide), "total_generation|demand|hard_coal|lignite")]

electricity_wide <- electricity_wide |>
  mutate(gen_zero_filled = rowSums(across(all_of(fuel_cols[str_detect(fuel_cols, "^generation_t_wh_")]), is.na)) *
           !is.na(generation_t_wh_total_generation)) |>
  mutate(across(all_of(fuel_cols),
                ~ ifelse(is.na(.x) & !is.na(generation_t_wh_total_generation), 0, .x))) |>
  mutate(across(matches("_(hard_coal|lignite)$"),
                ~ ifelse(is.na(.x) & generation_t_wh_coal == 0, 0, .x)))

# ---- 3.2 Carbon intensity and total emissions --------------------------------
# Taken from the "Total generation" row: intensity of the whole power mix.
# The intensity on individual source rows is Ember's lifecycle emission
# factor per technology and is not used.
# Comma decimals are handled by the locale in read_delim (section 2).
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
# Files: Jan 2010 - Oct 2026, downloaded 23 Nov 2026 with
# code/01b_era5_download.py. WON is for a 6 MW turbine at 135 m hub height
# (earlier files: 2.5 MW, 100 m; level about +0.1, correlation 0.975).

era5_files <- list.files(path_era5,
                         pattern = "\\.csv$", full.names = TRUE)

weather_raw <- era5_files |>
  set_names(basename(era5_files)) |>
  map_dfr(~ read_csv(.x, comment = "#", show_col_types = FALSE), .id = "file") |>
  mutate(variable = str_extract(file, "(?<=T639_)[A-Z]{3}")) |>
  pivot_longer(cols = -c(file, Date, variable),
               names_to = "iso2", values_to = "value") |>
  mutate(year = year(Date), month = month(Date))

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
  left_join(weather, by = c("iso_3_code", "year", "month")) |>
  # Empty IWP in the raw files (precip_zero_countries, 00_setup.R): set to 0
  # within the ERA5 coverage (where the other weather variables exist)
  mutate(precip_zero_fill = iso_3_code %in% precip_zero_countries & !is.na(hdd),
         precip = ifelse(precip_zero_fill, 0, precip))


################################################################################
# 4. Annual ingredients from Ember (country x year)
################################################################################
# Annual TWh totals, kept for all years. Base-period shares are formed in
# section 6 as sum(TWh source) / sum(TWh total) over the chosen years,
# i.e. generation-weighted rather than the mean of monthly percentages.

ember_annual <- monthly |>
  group_by(iso_3_code, year) |>
  summarise(
    gen_total_twh = sum(generation_t_wh_total_generation, na.rm = TRUE),
    gen_gas_twh   = sum(generation_t_wh_gas,              na.rm = TRUE),
    gen_coal_twh  = sum(generation_t_wh_coal,             na.rm = TRUE),
    gen_ren_twh   = sum(generation_t_wh_renewables,       na.rm = TRUE),
    n_months      = n(),   # 12 for complete years
    .groups = "drop"
  )


# ---- 4.1 Annual generation by fuel from Eurostat (Step 15, 26 Nov 2026) ------
# Gross electricity production (nrg_bal_peh, GEP, GWh). Used for the pre-war
# gas and coal shares of generation (exposure factor G_i and the coal
# control) instead of Ember: Ember leaves fuels out (Serbia's gas: 0.01 TWh
# in Ember vs 0.67 TWh in Eurostat, 2019) and classifies some differently
# (Greek island oil plants counted as gas: gas share 2017-19 38.5% in Ember
# vs 29.1% in Eurostat). Comparison: code/exploration/check_ember_vs_eurostat.R.
# Same query as the check script, so the same frozen file is read.
#   gas  G3000; coal C0000X0350-0370 (solid fossil fuels excl. oil shale
#   and peat, as Ember's coal); total TOTAL.
# Not in Eurostat: CHE -> Ember shares, flagged gen_share_from_ember.
peh_raw <- get_eurostat_frozen(
  "nrg_bal_peh",
  filters = list(nrg_bal = "GEP", unit = "GWH",
                 siec = c("C0000X0350-0370", "O4000XBIO", "C0350-0370", "G3000", "N900H",
                          "RA100", "RA300", "RA410", "RA420", "BIOE", "TOTAL"),
                 time = 2015:2024),
  type = "code", time_format = "num"
)
eurostat_gen_annual <- peh_raw |>
  filter(siec %in% c("G3000", "C0000X0350-0370", "TOTAL")) |>
  transmute(iso_3_code = countrycode(geo, "eurostat", "iso3c", warn = FALSE,
                                     custom_match = c(XK = "XKX", UK = "GBR", EL = "GRC")),
            year = time, siec, twh = values / 1000) |>
  filter(!is.na(iso_3_code)) |>
  pivot_wider(names_from = siec, values_from = twh) |>
  transmute(iso_3_code, year,
            es_gen_gas_twh   = G3000,
            es_gen_coal_twh  = `C0000X0350-0370`,
            es_gen_total_twh = TOTAL) |>
  filter(!is.na(es_gen_total_twh), es_gen_total_twh > 0)


################################################################################
# 5. Annual ingredients from Eurostat (country x year)
################################################################################
# Shares converted to 0-1. Kept for all available years.

# ---- 5.1 Russian share of gas SUPPLY from two data sources --------------------
# Both built in 01_gas_origin_flows.R as share of supply (imports - exports
# + production; net exporters = 0), see Data Cleaning Log Step 6:
#   ru_sup_eurostat  Eurostat's formula on declared origins (nrg_ti_gas etc.)
#   ru_sup_flow      physical cross-border flows (IEA Gas Trade Flows)
# The flow data miss the flows from Russia into Latvia and record Estonian
# exports above its imports. For these two, and for countries without flow
# data, ru_sup_flow takes the Eurostat value and is flagged ru_flow_filled.
flow_unreliable <- c("LVA", "EST")

gas_origin <- readRDS(file.path(dir_processed, "gas_origin_eurostat.rds")) |>
  select(iso_3_code = iso3, year, ru_sup_eurostat = es_share_supply) |>
  full_join(readRDS(file.path(dir_processed, "gas_origin_flows.rds")) |>
              select(iso_3_code = iso3, year,
                     ru_sup_flow = ru_share_supply_flow),
            by = c("iso_3_code", "year")) |>
  mutate(ru_flow_filled = (is.na(ru_sup_flow) |
                             iso_3_code %in% flow_unreliable) &
                          !is.na(ru_sup_eurostat),
         ru_sup_flow = ifelse(ru_flow_filled, ru_sup_eurostat, ru_sup_flow))

# ---- 5.2 Annual Eurostat ingredients -----------------------------------------
eurostat_annual <- eurostat_panel |>
  transmute(
    iso_3_code     = iso3,
    year           = time,
    # Published nrg_ind_idogas: Russian share of declared IMPORTS (not of
    # supply; Step 6). Kept as a robustness variant only.
    ru_imp_eurostat = gas_dep_ru / 100,
    # Solid-fuel capacity share (MAIN control): single-fuel coal plus the
    # multi-fuel categories that can burn solid fuels (see section 1.5)
    solid_cap_share = (cap_c0000 + cap_sf_lf + cap_sf_g3000 + cap_sf_lf_g3000) /
                      cap_total,
    coal_cap_share = cap_c0000 / cap_total,   # coal-only plants (robustness)
    oil_share_ru   = oil_share_ru_pct  / 100, # Russian share of oil imports
    coal_share_ru  = coal_share_ru_pct / 100  # Russian share of coal imports
  ) |>
  # full_join: Switzerland has flow data but no Eurostat rows
  full_join(gas_origin, by = c("iso_3_code", "year"))

# ---- 5.3 Monthly Russian shares (descriptive) --------------------------------
# Flow-based only (no usable monthly Eurostat partner data, Step 10).
# Monthly values carry storage and single net-export months, so they are
# for description, not for the exposure. LVA and EST are set to NA (flows
# from Russia into Latvia missing in the IEA data, see 5.1); structural
# zeros are 0.
ru_monthly <- readRDS(file.path(dir_processed, "gas_origin_flows_monthly.rds")) |>
  transmute(iso_3_code = iso3, date,
            ru_sup_flow_m      = ru_share_supply_flow,
            ru_imp_flow_m      = ru_share_imports_flow,
            ru_sup_flow_r3     = ru_share_supply_flow_r3,   # trailing 3 months
            ru_imp_flow_r3     = ru_share_imports_flow_r3,
            ru_direct_mcm_m    = ru_direct_mcm,
            gas_import_mcm_m   = import_mcm,
            flow_entsog_share_m  = entsog_share,
            flow_imputed_share_m = imputed_share,
            flow_gaps_m        = n_gaps) |>
  filter(!is.na(iso_3_code)) |>
  mutate(across(c(ru_sup_flow_m, ru_imp_flow_m, ru_sup_flow_r3, ru_imp_flow_r3),
                ~ ifelse(iso_3_code %in% flow_unreliable, NA, .x)))

# Annual Eurostat supply share (2015-2025) as monthly fallback (19 Nov 2026)
# for LVA and EST and for every country-month without a flow value (MLT,
# NOR, BIH: not in the flow data). Every month of a year gets the annual
# value, flagged ru_m_eurostat_filled. Timing within 2022 is therefore
# coarse (LVA: 100% in 2021, 29% in 2022, 0 from 2023).
ru_monthly_fallback <- readRDS(file.path(dir_processed, "gas_origin_eurostat_long.rds")) |>
  select(iso_3_code = iso3, year, ru_sup_es_year = es_share_supply)


################################################################################
# 6. Country-level pre-war variables for chosen base periods
################################################################################
# build_country_vars() averages the annual ingredients over any set of base
# years, builds the exposure index E_i = RU_i x G_i and standardises it.
# suffix is appended to all variable names (e.g. "_1519"), so several
# base periods can sit side by side in the panel.

build_country_vars <- function(base_years, suffix = "") {
  
  # Ember part: generation-weighted shares over the base years
  ember_part <- ember_annual |>
    filter(year %in% base_years) |>
    group_by(iso_3_code) |>
    summarise(
      gas_share_gen_pre_ember  = sum(gen_gas_twh)  / sum(gen_total_twh),
      coal_share_gen_pre_ember = sum(gen_coal_twh) / sum(gen_total_twh),
      ren_share_gen_pre  = sum(gen_ren_twh)  / sum(gen_total_twh),
      n_months_pre       = sum(n_months),   # should be 12 x number of years
      .groups = "drop"
    )

  # Eurostat part of the generation shares (Step 15): main source for the
  # gas and coal shares; requires all base years in Eurostat, otherwise
  # Ember is used (CHE) and flagged gen_share_from_ember
  eurostat_gen_part <- eurostat_gen_annual |>
    filter(year %in% base_years) |>
    group_by(iso_3_code) |>
    filter(n() == length(base_years)) |>
    summarise(
      gas_share_gen_pre_es  = sum(es_gen_gas_twh,  na.rm = TRUE) / sum(es_gen_total_twh),
      coal_share_gen_pre_es = sum(es_gen_coal_twh, na.rm = TRUE) / sum(es_gen_total_twh),
      .groups = "drop"
    )
  ember_part <- ember_part |>
    left_join(eurostat_gen_part, by = "iso_3_code") |>
    mutate(
      gen_share_from_ember = is.na(gas_share_gen_pre_es),
      gas_share_gen_pre    = coalesce(gas_share_gen_pre_es,  gas_share_gen_pre_ember),
      coal_share_gen_pre   = coalesce(coal_share_gen_pre_es, coal_share_gen_pre_ember)
    ) |>
    select(-gas_share_gen_pre_es, -coal_share_gen_pre_es)
  
  # Eurostat and flow part: mean of annual values over the base years
  eurostat_part <- eurostat_annual |>
    filter(year %in% base_years) |>
    group_by(iso_3_code) |>
    summarise(across(c(ru_sup_eurostat, ru_sup_flow, ru_imp_eurostat,
                       solid_cap_share, coal_cap_share,
                       oil_share_ru, coal_share_ru),
                     ~ mean(.x, na.rm = TRUE),
                     .names = "{.col}_pre"),
              ru_flow_filled = any(ru_flow_filled, na.rm = TRUE),
              .groups = "drop") |>
    # mean() of only NAs returns NaN; convert to NA
    mutate(across(where(is.numeric), ~ ifelse(is.nan(.x), NA, .x)))

  # Standardise each index on the countries where it exists (Step 15: the
  # flow exposure is the main measure and includes CHE; before, both were
  # standardised on the countries with both exposures)
  std_on <- function(x, keep) (x - mean(x[keep])) / sd(x[keep])

  # Structural-zero countries are kept even without Ember base-period data
  # (Kosovo: Ember starts Jan 2022); they get n_months_pre = 0 -> short_pre
  ember_part |>
    full_join(eurostat_part, by = "iso_3_code") |>
    filter(iso_3_code %in% ember_part$iso_3_code |
             iso_3_code %in% structural_zero) |>
    mutate(
      n_months_pre  = coalesce(n_months_pre, 0L),
      exp_zero_flag = iso_3_code %in% structural_zero,
      across(c(ru_sup_eurostat_pre, ru_sup_flow_pre, ru_imp_eurostat_pre),
             ~ ifelse(exp_zero_flag, 0, .x)),
      # Countries whose Eurostat origin data are wrong (Austria reports no
      # partner countries, so Eurostat shows 0% Russian) take the flow-based
      # supply share; the import share is set to NA (00_setup.R)
      ru_eurostat_filled  = iso_3_code %in% eurostat_from_flow & !is.na(ru_sup_flow_pre),
      ru_sup_eurostat_pre = ifelse(ru_eurostat_filled, ru_sup_flow_pre, ru_sup_eurostat_pre),
      ru_imp_eurostat_pre = ifelse(iso_3_code %in% eurostat_from_flow, NA, ru_imp_eurostat_pre),
      # Exposure index E_i = RU_i x G_i from both data sources
      # (structural zeros: 0 directly, also where G_i is missing)
      exposure_eurostat     = ifelse(exp_zero_flag, 0, ru_sup_eurostat_pre * gas_share_gen_pre),
      exposure_flow         = ifelse(exp_zero_flag, 0, ru_sup_flow_pre     * gas_share_gen_pre),
      exposure_eurostat_imp = ifelse(exp_zero_flag, 0, ru_imp_eurostat_pre * gas_share_gen_pre),
      # Robustness: flow exposure with Ember's gas share (pre-Step-15 measure)
      exposure_flow_embergas = ifelse(exp_zero_flag, 0, ru_sup_flow_pre * gas_share_gen_pre_ember),
      both_exposures = !is.na(exposure_eurostat) & !is.na(exposure_flow),
      # Fewer pre-war months than the base period has (e.g. BIH, HRV, LUX,
      # TUR): kept, but flagged so the main regression can be run without them
      short_pre = n_months_pre < 12 * length(base_years)
    ) |>
    # Countries with at least one main exposure for this base period
    filter(!is.na(exposure_eurostat) | !is.na(exposure_flow)) |>
    mutate(across(c(exposure_eurostat, exposure_flow, exposure_eurostat_imp, exposure_flow_embergas),
                  ~ std_on(.x, !is.na(.x) & n_months_pre >= 12),
                  .names = "{.col}_std")) |>
    rename_with(~ paste0(.x, suffix), -iso_3_code)
}

# One country-level table per base period defined in 00_setup.R
country_vars_list <- map(base_periods,
                         ~ build_country_vars(.x$years, .x$suffix))

# Main specification (defines the main sample)
country_vars <- country_vars_list$main

# ---- 6.2 Alternative exposure horizons from monthly data (robustness) --------
# Windows in 00_setup.R (exposure_windows). Over the window's months:
#   RU_i = flow-based supply share with flows summed over the window
#          (01_gas_origin_flows.R, gas_origin_windows.rds); LVA, EST and
#          countries without flow data take the mean annual Eurostat supply
#          share of the window's years (ru_flow_filled)
#   G_i  = sum gas TWh / sum total generation TWh (Ember, monthly)
# Standardised on the main sample, like the main exposure.
gas_origin_windows <- readRDS(file.path(dir_processed, "gas_origin_windows.rds"))

build_window_vars <- function(w, name) {
  dates <- seq(as.Date(w$from), as.Date(w$to), by = "month")

  ember_w <- monthly |>
    filter(date %in% dates) |>
    group_by(iso_3_code) |>
    summarise(gas_share_gen_pre = sum(generation_t_wh_gas, na.rm = TRUE) /
                                  sum(generation_t_wh_total_generation, na.rm = TRUE),
              n_months_pre = n(), .groups = "drop")

  eurostat_w <- eurostat_annual |>
    filter(year %in% unique(year(dates))) |>
    group_by(iso_3_code) |>
    summarise(ru_sup_eurostat_pre = mean(ru_sup_eurostat, na.rm = TRUE),
              .groups = "drop") |>
    mutate(ru_sup_eurostat_pre = ifelse(is.nan(ru_sup_eurostat_pre), NA,
                                        ru_sup_eurostat_pre))

  flow_w <- gas_origin_windows |>
    filter(window == name) |>
    transmute(iso_3_code = iso3, ru_sup_flow_pre = ru_share_supply_flow,
              flow_entsog_share_pre = entsog_share, flow_gaps_pre = n_gaps)

  ember_w |>
    left_join(flow_w,     by = "iso_3_code") |>
    left_join(eurostat_w, by = "iso_3_code") |>
    mutate(
      exp_zero_flag  = iso_3_code %in% structural_zero,
      ru_flow_filled = (is.na(ru_sup_flow_pre) | iso_3_code %in% flow_unreliable) &
                       !is.na(ru_sup_eurostat_pre),
      ru_sup_flow_pre = case_when(exp_zero_flag  ~ 0,
                                  ru_flow_filled ~ ru_sup_eurostat_pre,
                                  TRUE           ~ ru_sup_flow_pre),
      exposure_flow = ifelse(exp_zero_flag, 0, ru_sup_flow_pre * gas_share_gen_pre),
      short_pre     = n_months_pre < length(dates)
    ) |>
    select(iso_3_code, gas_share_gen_pre, ru_sup_flow_pre, ru_flow_filled,
           flow_entsog_share_pre, flow_gaps_pre, exposure_flow, short_pre) |>
    mutate(exposure_flow_std = {
      keep <- iso_3_code %in% country_vars$iso_3_code[!is.na(country_vars$exposure_flow) &
                                                       country_vars$n_months_pre >= 12] &
              !is.na(exposure_flow)
      (exposure_flow - mean(exposure_flow[keep])) / sd(exposure_flow[keep])
    }) |>
    rename_with(~ paste0(.x, w$suffix), -iso_3_code)
}

window_vars_list <- imap(exposure_windows, build_window_vars)


################################################################################
# 7. Final panel
################################################################################
# inner_join with the main base period keeps countries with Ember data and
# at least one exposure. main_sample = both exposures available, so tests
# with the Eurostat and the flow exposure use the same countries.
# Robustness base periods are added with left_join.

final_panel <- monthly |>
  inner_join(country_vars, by = "iso_3_code")

for (p in setdiff(names(country_vars_list), "main")) {
  final_panel <- final_panel |>
    left_join(country_vars_list[[p]], by = "iso_3_code")
}

# Alternative exposure horizons (monthly windows) and monthly Russian shares
for (wv in window_vars_list) {
  final_panel <- final_panel |> left_join(wv, by = "iso_3_code")
}
final_panel <- final_panel |>
  left_join(ru_monthly, by = c("iso_3_code", "date")) |>
  left_join(ru_monthly_fallback, by = c("iso_3_code", "year")) |>
  mutate(ru_m_eurostat_filled = !is.na(ru_sup_es_year) &
           (iso_3_code %in% flow_unreliable | is.na(ru_sup_flow_m)),
         across(c(ru_sup_flow_m, ru_sup_flow_r3),
                ~ ifelse(ru_m_eurostat_filled | (is.na(.x) & !is.na(ru_sup_es_year)),
                         ru_sup_es_year, .x)),
         across(c(ru_sup_flow_m, ru_imp_flow_m, ru_sup_flow_r3, ru_imp_flow_r3),
                ~ ifelse(exp_zero_flag, 0, .x))) |>
  select(-ru_sup_es_year)

final_panel <- final_panel |>
  mutate(
    # Outcome: coal share of fossil generation
    coal_share_fossil = generation_t_wh_coal / generation_t_wh_fossil,
    # Flag for the main estimation period (data outside it are kept)
    main_period = year %in% main_period_years,
    # Sample for regressions on the flow exposure: all countries with a flow
    # value, i.e. main_sample plus Switzerland (no Eurostat data)
    flow_sample = !is.na(exposure_flow)
  )

# ---- 7.1 Hand-coded policy indicators (robustness) ---------------------------
# Definitions, dates and sources in 00_setup.R and docs/sources.md.
#   eu27            EU-27 member state (EU-only sample)
#   ets             1 if the power sector is under the EU ETS (or the linked
#                   Swiss ETS) in that month
#   iberia_cap      1 for Spain and Portugal, Jun 2022 - Dec 2023
#   pipeline_ru     direct pipeline link to Russia / Belarus (pre-war)
#   pipeline_ru_ukr same, plus first entry of transit gas from Ukraine
final_panel <- final_panel |>
  left_join(ets_periods, by = "iso_3_code") |>
  mutate(
    eu27            = iso_3_code %in% eu27,
    ets             = as.integer(!is.na(ets_from) & date >= ets_from & date <= ets_to),
    iberia_cap      = as.integer(iso_3_code %in% iberia_countries &
                                 date >= iberia_from & date <= iberia_to),
    pipeline_ru     = as.integer(iso_3_code %in% pipeline_ru_countries),
    pipeline_ru_ukr = as.integer(iso_3_code %in% pipeline_ru_ukr_countries)
  ) |>
  select(-ets_from, -ets_to)

# ---- 7.2 Sample flags (Step 15, 26 Nov 2026) ---------------------------------
# main_sample: flow exposure available (the main measure; includes CHE,
#   which has no Eurostat origin data) AND at least 12 months of Ember data
#   in the main base period. A country without pre-war data has no pre-trend and
#   only enters after the invasion, which shifts group means (Kosovo: Ember
#   starts Jan 2022, 2 pre-war months; lifted the zero-exposure mean from
#   302 to 400 gCO2e/kWh in 2022). Drops XKX only.
# balanced_sample: main_sample countries with ci_gen in every month of
#   balanced_from - Dec 2024 (robustness: no entry or exit of countries).
#   Drops the late starters BIH (2019), HRV (Dec 2018), LUX and TUR (2018).
# eurostat_sample: main_sample countries that also have the Eurostat-based
#   exposure (robustness comparisons between the two measures; no CHE).
balanced_from <- as.Date("2017-01-01")
balanced_countries <- final_panel |>
  filter(date >= balanced_from, year <= max(main_period_years)) |>
  group_by(iso_3_code) |>
  summarise(complete = all(!is.na(ci_gen)) &
              n() == length(seq(balanced_from, as.Date(paste0(max(main_period_years), "-12-01")), by = "month")),
            .groups = "drop") |>
  filter(complete) |>
  pull(iso_3_code)

final_panel <- final_panel |>
  mutate(main_sample     = !is.na(exposure_flow) & n_months_pre >= 12,
         eurostat_sample = main_sample & both_exposures,
         balanced_sample = main_sample & iso_3_code %in% balanced_countries) |>
  select(-both_exposures) |>
  relocate(
    # identifiers and sample flags
    geo, iso_3_code, date, year, month, main_period, main_sample,
    balanced_sample, eurostat_sample, flow_sample, short_pre,
    # main dependent variable
    ci_gen,
    # treatment: exposure index from both data sources (main base period)
    exposure_eurostat_std, exposure_flow_std,
    exposure_eurostat, exposure_flow,
    # exposure ingredients and flags
    ru_sup_eurostat_pre, ru_sup_flow_pre, gas_share_gen_pre,
    gas_share_gen_pre_ember, gen_share_from_ember,
    ru_flow_filled, ru_eurostat_filled, exp_zero_flag,
    # pre-war controls (interacted with time in the regressions)
    coal_share_gen_pre, coal_share_gen_pre_ember, ren_share_gen_pre, solid_cap_share_pre,
    # weather controls
    hdd, cdd, wind_pot, solar_pot, precip, precip_zero_fill,
    # mechanism outcomes
    starts_with("generation_t_wh_"), coal_share_fossil,
    starts_with("share_of_generation_percent_"), emissions_mt, gen_zero_filled,
    # monthly Russian gas shares (flows; trailing 3-month window = basis of
    # the realised loss), Eurostat fallback flag (LVA, EST) and quality flags
    ru_sup_flow_m, ru_imp_flow_m, ru_sup_flow_r3, ru_imp_flow_r3,
    ru_m_eurostat_filled, ru_direct_mcm_m, gas_import_mcm_m,
    flow_entsog_share_m, flow_imputed_share_m, flow_gaps_m,
    # robustness variables
    exposure_eurostat_imp_std, exposure_eurostat_imp, ru_imp_eurostat_pre,
    exposure_flow_embergas_std, exposure_flow_embergas,
    coal_cap_share_pre, oil_share_ru_pre, coal_share_ru_pre, edd,
    n_months_pre,
    # hand-coded policy indicators (robustness)
    eu27, ets, iberia_cap, pipeline_ru, pipeline_ru_ukr
    # then: the same pre-war variables for the other base periods
  ) |>
  arrange(geo, date)


################################################################################
# 8. Checks
################################################################################

# 8.1 Duplicated country-months: should return zero rows
final_panel |> count(iso_3_code, date) |> filter(n > 1)

# 8.2 Months per country in the main period: should be 120
final_panel |> filter(main_period) |> count(geo) |> print(n = Inf)

# 8.3 Countries dropped (no exposure from either source, main base period)
setdiff(unique(monthly$iso_3_code), country_vars$iso_3_code)

# 8.4 Countries without a Russian gas share in the main base period:
#     candidates for structural_zero (00_setup.R)
eurostat_annual |>
  filter(year %in% base_periods$main$years) |>
  group_by(iso_3_code) |>
  summarise(all_missing = all(is.na(ru_sup_eurostat) & is.na(ru_sup_flow)),
            .groups = "drop") |>
  filter(all_missing) |>
  pull(iso_3_code)

# 8.5 Incomplete base-period coverage (n_months_pre should be 12 x years)
country_vars |> filter(n_months_pre != 12 * length(base_periods$main$years))

# 8.6 Missing values per column
final_panel |> summarise(across(everything(), ~ sum(is.na(.)))) |> t()

# 8.7 Plausibility of the main variables
summary(final_panel$ci_gen)
summary(country_vars[, c("exposure_eurostat", "exposure_flow")])

# 8.8 Countries without weather data (should be none)
final_panel |> filter(is.na(hdd)) |> distinct(geo)
summary(final_panel[, c("hdd", "cdd", "edd", "wind_pot", "solar_pot", "precip")])

# 8.9 How similar are the exposure measures across sources and base periods?
final_panel |>
  filter(main_sample) |>
  distinct(iso_3_code, exposure_eurostat, exposure_flow, exposure_eurostat_imp,
           exposure_eurostat_1519, exposure_flow_1519,
           exposure_eurostat_19, exposure_flow_19) |>
  select(-iso_3_code) |>
  cor(use = "pairwise.complete.obs") |>
  round(2)

# 8.17 Gas share of generation before the war: Eurostat (used) vs Ember.
#      Expected large gaps: GRC (Ember counts oil as gas), LVA, ITA, MLT,
#      LUX, SRB (gas missing in Ember). Only CHE from Ember.
country_vars |>
  transmute(iso_3_code, gen_share_from_ember,
            eurostat_or_fallback = round(gas_share_gen_pre, 4),
            ember = round(gas_share_gen_pre_ember, 4),
            diff_pp = round(100 * (gas_share_gen_pre - gas_share_gen_pre_ember), 2),
            exposure_flow = round(exposure_flow, 4),
            exposure_flow_embergas = round(exposure_flow_embergas, 4)) |>
  arrange(desc(abs(diff_pp))) |>
  print(n = Inf)
stopifnot(identical(sort(country_vars$iso_3_code[country_vars$gen_share_from_ember &
                                                   country_vars$n_months_pre >= 12]), "CHE"))

# 8.13 Sample: countries in the panel, in the main sample (both exposures),
#      with a filled flow value, and the two exposures side by side
country_vars |>
  select(iso_3_code, both_exposures, short_pre, ru_flow_filled, exp_zero_flag,
         ru_sup_eurostat_pre, ru_sup_flow_pre, gas_share_gen_pre,
         exposure_eurostat, exposure_flow) |>
  arrange(desc(exposure_flow)) |>
  print(n = Inf)

# 8.10 Individual sources add up to total generation (diff close to 0)
country_rows |>
  mutate(gen = as.numeric(gsub(",", ".", generation_t_wh))) |>
  group_by(iso_3_code, date) |>
  summarise(sum_individual = sum(gen[electricity_source %in% individual_sources], na.rm = TRUE),
            total          = sum(gen[electricity_source == "Total generation"], na.rm = TRUE),
            .groups = "drop") |>
  mutate(diff = sum_individual - total) |>
  summary()

# 8.12 Solid-fuel vs coal-only capacity share, against the pre-war coal
#      share of generation. Large solid_cap with ~0 coal generation points
#      to oil shale or peat (expected: EST, FIN).
country_vars |>
  select(iso_3_code, solid_cap_share_pre, coal_cap_share_pre, coal_share_gen_pre) |>
  arrange(desc(solid_cap_share_pre)) |>
  print(n = Inf)
cor(country_vars$solid_cap_share_pre, country_vars$coal_share_gen_pre,
    use = "complete.obs")

# 8.11 Carbon intensity recompute: emissions / generation x 1000 must
#      reproduce ci_gen (MtCO2e per TWh = kg per kWh). Ember rounds to
#      3 decimals, so allow a small tolerance (mostly from tiny systems).
ci_check <- final_panel |>
  filter(main_period, generation_t_wh_total_generation > 0) |>
  mutate(ci_recomputed = emissions_mt / generation_t_wh_total_generation * 1000,
         rel_diff      = abs(ci_recomputed - ci_gen) / ci_gen)
summary(ci_check$rel_diff)
stopifnot(median(ci_check$rel_diff, na.rm = TRUE) < 0.001,
          max(final_panel$ci_gen, na.rm = TRUE) < 2000)   # gCO2e/kWh; coal ~ 1000

# 8.14 Hand-coded policy indicators
#      iberia_cap: exactly 19 months each in ESP and PRT, 0 elsewhere.
#      ets: 1 throughout for EU-27 from 2015 (HRV from 2013) and NOR;
#      GBR only until Dec 2020; CHE only from Jan 2020; never for the others.
iberia_months <- final_panel |> filter(iberia_cap == 1) |> count(iso_3_code)
ets_by_country <- final_panel |>
  filter(main_period) |>
  group_by(iso_3_code) |>
  summarise(ets_months = sum(ets),
            first = if (any(ets == 1)) min(date[ets == 1]) else as.Date(NA),
            last  = if (any(ets == 1)) max(date[ets == 1]) else as.Date(NA),
            .groups = "drop")
print(ets_by_country, n = Inf)
stopifnot(
  setequal(iberia_months$iso_3_code, iberia_countries),
  all(iberia_months$n == 19),
  # row-level, because some countries start later in Ember (HRV, ITA, ...)
  final_panel |>
    filter(main_period) |>
    mutate(ets_expected = case_when(
      iso_3_code %in% c(.env$eu27, "NOR") ~ 1,
      iso_3_code == "GBR"                 ~ as.numeric(year <= 2020),
      iso_3_code == "CHE"                 ~ as.numeric(year >= 2020),
      TRUE                                ~ 0)) |>
    with(all(ets == ets_expected)),
  sum(distinct(final_panel, iso_3_code, pipeline_ru)$pipeline_ru) == 7,
  sum(distinct(final_panel, iso_3_code, pipeline_ru_ukr)$pipeline_ru_ukr) == 10
)

# 8.15 pipeline_ru against the flow data: direct imports from Russia or
#      Belarus in 2017-2019. Expected mismatches: LVA (IEA records no direct
#      Russian imports for Latvia; known gap, Data Cleaning Log), and since
#      19 Nov 2026 the Russian-LNG importers without a pipeline (BEL, ESP,
#      FRA, GBR, NLD, PRT, small ITA), because ru_direct now includes
#      Russian LNG (01_gas_origin_flows.R, section 2b).
final_panel |>
  filter(year %in% base_periods$main$years) |>
  group_by(iso_3_code, pipeline_ru) |>
  summarise(ru_direct_mcm = sum(ru_direct_mcm_m, na.rm = TRUE), .groups = "drop") |>
  filter((pipeline_ru == 1) != (ru_direct_mcm > 0))


# 8.16 Sample flags (Step 15): XKX is the only country dropped from
#      main_sample by the pre-war data rule; CHE is in main_sample but not in
#      eurostat_sample; balanced_sample drops BIH, HRV, LUX, TUR on top.
sample_flags <- final_panel |>
  distinct(iso_3_code, main_sample, eurostat_sample, balanced_sample, n_months_pre)
print(sample_flags |> filter(!main_sample | !balanced_sample | !eurostat_sample), n = Inf)
stopifnot(
  !"XKX" %in% sample_flags$iso_3_code[sample_flags$main_sample],
  "CHE" %in% sample_flags$iso_3_code[sample_flags$main_sample],
  setequal(sample_flags$iso_3_code[sample_flags$main_sample & !sample_flags$eurostat_sample], "CHE"),
  setequal(sample_flags$iso_3_code[sample_flags$main_sample & !sample_flags$balanced_sample],
           c("BIH", "HRV", "LUX", "TUR"))
)


################################################################################
# 9. Save
################################################################################
# The annual tables are saved too, so further base periods can be built in
# the analysis with build_country_vars() without rerunning the downloads.

saveRDS(final_panel,     file.path(dir_processed, "final_panel.rds"))
saveRDS(country_vars,    file.path(dir_processed, "country_vars.rds"))
saveRDS(ember_annual,    file.path(dir_processed, "ember_annual.rds"))
saveRDS(eurostat_annual, file.path(dir_processed, "eurostat_annual.rds"))