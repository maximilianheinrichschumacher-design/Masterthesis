################################################################################
# Master's thesis: Russian gas exposure and carbon intensity of electricity
# Script: exploration/check_ember_vs_eurostat.R
# Purpose: Step 15b (26 Nov 2026). Are the fuels that 2_build/22_monthly_panel.R sets
#          to 0 (Ember leaves them out) really 0? Compares Ember's annual
#          generation by fuel with Eurostat's gross electricity production
#          (nrg_bal_peh, GEP, GWh) for every country x year x fuel.
#
# Trigger: Serbia's gas generation in Ember is ~0.01 TWh per year in
#   2017-2021 and 0.7-1.1 TWh from 2022; Eurostat reports 0.67 TWh in 2019.
#   With Ember, gas_share_gen_pre(SRB) = 0 and so exposure(SRB) = 0,
#   although ~80% of Serbia's gas was Russian.
#
# Output: output/tables/checks/ember_vs_eurostat_fuels.csv   all cells
#         output/tables/checks/ember_vs_eurostat_gaps.csv    cells where Ember is
#                                                     (near) 0 but Eurostat not
#         output/tables/checks/ember_vs_eurostat_gas_share_pre.csv
#                                                     pre-war gas share (2017-19)
#                                                     from both sources
# Nothing in the panel is changed here; the decision how to treat the gaps
# is taken afterwards (Data Cleaning Log, Step 15).
################################################################################

source("code/00_setup.R")
dir_checks <- file.path(dir_tables, "checks")
dir.create(dir_checks, showWarnings = FALSE, recursive = TRUE)

# Ember fuel -> Eurostat SIEC codes (gross electricity production, all plants)
#   coal         C0000X0350-0370  solid fossil fuels excl. oil shale and peat
#   other_fossil O4000XBIO (oil) + C0350-0370 (oil shale, peat)
#   gas          G3000
#   nuclear      N900H
#   hydro        RA100
#   wind         RA300
#   solar        RA410 (solar thermal) + RA420 (PV)
#   bioenergy    BIOE
fuel_map <- tibble::tribble(
  ~fuel,          ~siec,
  "coal",         "C0000X0350-0370",
  "other_fossil", "O4000XBIO",
  "other_fossil", "C0350-0370",
  "gas",          "G3000",
  "nuclear",      "N900H",
  "hydro",        "RA100",
  "wind",         "RA300",
  "solar",        "RA410",
  "solar",        "RA420",
  "bioenergy",    "BIOE",
  "total",        "TOTAL"
)

es_raw <- get_eurostat_frozen(
  "nrg_bal_peh",
  filters = list(nrg_bal = "GEP", unit = "GWH", siec = unique(fuel_map$siec), time = 2015:2024),
  type = "code", time_format = "num"
)

eurostat_fuel <- es_raw |>
  transmute(iso_3_code = countrycode::countrycode(geo, "eurostat", "iso3c", warn = FALSE,
                                                  custom_match = c(XK = "XKX", UK = "GBR", EL = "GRC")),
            year = time, siec, twh = values / 1000) |>
  filter(!is.na(iso_3_code)) |>
  inner_join(fuel_map, by = "siec", relationship = "many-to-many") |>
  group_by(iso_3_code, year, fuel) |>
  summarise(eurostat_twh = sum(twh, na.rm = TRUE), es_missing = all(is.na(twh)), .groups = "drop")

# Ember: annual sums from the panel, complete years only
panel <- readRDS(file.path(dir_processed, "final_panel.rds"))
ember_fuel <- panel |>
  filter(year %in% 2015:2024, !is.na(generation_t_wh_total_generation)) |>
  group_by(iso_3_code, year) |>
  filter(n() == 12) |>
  summarise(coal = sum(generation_t_wh_coal), other_fossil = sum(generation_t_wh_other_fossil),
            gas = sum(generation_t_wh_gas), nuclear = sum(generation_t_wh_nuclear),
            hydro = sum(generation_t_wh_hydro), wind = sum(generation_t_wh_wind),
            solar = sum(generation_t_wh_solar), bioenergy = sum(generation_t_wh_bioenergy),
            total = sum(generation_t_wh_total_generation), .groups = "drop") |>
  pivot_longer(-c(iso_3_code, year), names_to = "fuel", values_to = "ember_twh")

cmp <- ember_fuel |>
  inner_join(eurostat_fuel |> filter(!es_missing), by = c("iso_3_code", "year", "fuel")) |>
  group_by(iso_3_code, year) |>
  mutate(es_total = eurostat_twh[fuel == "total"],
         ember_total = ember_twh[fuel == "total"]) |>
  ungroup() |>
  mutate(es_share = eurostat_twh / es_total,
         ember_share = ember_twh / ember_total,
         diff_pp = 100 * (ember_share - es_share))
write.csv(cmp, file.path(dir_checks, "ember_vs_eurostat_fuels.csv"), row.names = FALSE)

# Gaps: Ember (near) 0 although Eurostat reports at least 0.5% of generation
gaps <- cmp |>
  filter(fuel != "total", es_share >= 0.005, ember_twh < 0.1 * eurostat_twh) |>
  arrange(iso_3_code, fuel, year) |>
  mutate(across(c(ember_twh, eurostat_twh), ~ round(.x, 3)),
         across(c(es_share, ember_share), ~ round(100 * .x, 2)))
write.csv(gaps, file.path(dir_checks, "ember_vs_eurostat_gaps.csv"), row.names = FALSE)
cat("\n== Ember (near) zero, Eurostat >= 0.5% of generation ==\n")
print(as.data.frame(gaps |> select(iso_3_code, fuel, year, ember_twh, eurostat_twh, es_share_pct = es_share)), row.names = FALSE)

# Large share differences in general (|diff| > 3 pp), fossil fuels only
cat("\n== Fossil fuel shares differing by more than 3 pp (any year) ==\n")
big <- cmp |> filter(fuel %in% c("coal", "gas", "other_fossil"), abs(diff_pp) > 3) |>
  group_by(iso_3_code, fuel) |>
  summarise(years = paste(range(year), collapse = "-"), n = n(),
            mean_diff_pp = round(mean(diff_pp), 1), .groups = "drop")
print(as.data.frame(big), row.names = FALSE)

# Pre-war gas share of generation (2017-2019), the factor in the exposure
gas_pre <- cmp |>
  filter(year %in% 2017:2019, fuel == "gas") |>
  group_by(iso_3_code) |>
  summarise(ember = sum(ember_twh) / sum(ember_total), eurostat = sum(eurostat_twh) / sum(es_total),
            n_years = n(), .groups = "drop") |>
  mutate(diff_pp = round(100 * (ember - eurostat), 2), across(c(ember, eurostat), ~ round(.x, 4))) |>
  arrange(desc(abs(diff_pp)))
write.csv(gas_pre, file.path(dir_checks, "ember_vs_eurostat_gas_share_pre.csv"), row.names = FALSE)
cat("\n== Pre-war gas share of generation 2017-2019 ==\n")
print(as.data.frame(gas_pre), row.names = FALSE)

cat("\nCountries in Ember but not in Eurostat nrg_bal_peh:",
    setdiff(unique(ember_fuel$iso_3_code), unique(cmp$iso_3_code)), "\n")
