################################################################################
# Master's thesis: The Carbon Cost of Gas Dependence
# Script: 2_build/26_daily_ci.R
# Purpose: Daily generation by Ember category and daily carbon intensity (CI)
#          per country, from the raw generation files:
#            ENTSO-E A75 (1_download/14_entsoe_generation.py), Türkiye from
#            EPİAŞ (15_epias_generation.py), Great Britain from NESO
#            (16_neso_gbr_generation.py), all in "08. ENTSO-E/raw".
#          CI_it = sum_f EF_imf * gen_itf / sum_f gen_itf  (gCO2e/kWh)
#          with Ember's lifecycle emission factor EF per country, month and
#          source (decision 7 Dec 2026: daily CI from ENTSO-E x Ember factors).
#
# Mapping (decision 1, 10 Dec 2026; docs/planning/entsoe_ember_mapping_draft.md):
#   ENTSO-E "Other" follows Ember's own allocation, read off the 2017-19 gap
#   between Ember and ENTSO-E per fuel (section 3): ITA -> Gas, SWE ->
#   Bioenergy, NLD split over the fuels where ENTSO-E falls short of Ember
#   (shares computed below), all others -> Other fossil.
#   "Other renewable" -> Other renewables (matches Ember exactly).
# OPEN: the day is the UTC calendar day (not local time).
#
# Steps
#   1. Read each raw file, harmonise column names (three formats: "Type",
#      "Type|Actual Aggregated", "('Type', 'Actual Aggregated')"), keep
#      generation ("Actual Aggregated") only.
#   2. Energy per time step = MW x step length (steps differ: 15/30/60 min,
#      some files change within the year; gaps count at most 1 hour).
#   3. Sum to UTC days; coverage = hours with data per day.
#   4. Map ENTSO-E types to Ember categories; pumped storage, batteries and
#      all "Actual Consumption" columns are excluded (Ember: hydro excludes
#      pumped hydro).
#   5. Ember factors (country x month x source); fallbacks in section 5.
#   6. Daily CI; monthly check against Ember ci_gen.
#
# Output: data/processed/daily_generation.rds  country x day x category (TWh)
#         data/processed/daily_ci.rds          country x day (CI, totals, coverage)
#         output/tables/checks/daily_ci_vs_ember.csv   monthly check per country
################################################################################

source("code/00_setup.R")

dir_entsoe <- file.path(raw_dir, "08. ENTSO-E", "raw")

################################################################################
# 1. ENTSO-E type -> Ember category (draft, see header)
################################################################################
map_type <- c(
  "Fossil Hard coal"                = "Hard coal",
  "Fossil Brown coal/Lignite"       = "Lignite",
  "Fossil Gas"                      = "Gas",
  "Nuclear"                         = "Nuclear",
  "Solar"                           = "Solar",
  "Wind Onshore"                    = "Onshore wind",
  "Wind Offshore"                   = "Offshore wind",
  "Biomass"                         = "Bioenergy",
  "Hydro Run-of-river and pondage"  = "Hydro",
  "Hydro Water Reservoir"           = "Hydro",
  "Fossil Oil"                      = "Other fossil",   # Ember: oil products
  "Fossil Coal-derived gas"         = "Other fossil",   # Ember: manufactured gases
  "Waste"                           = "Other fossil",   # Ember: waste
  "Fossil Oil shale"                = "Other fossil",   # inferred from Ember data (EST)
  "Fossil Peat"                     = "Other fossil",   # inferred from Ember data (FIN, IRL)
  "Geothermal"                      = "Other renewables",
  "Marine"                          = "Other renewables",
  "Other renewable"                 = "Other renewables",  # matches Ember (10 Dec)
  "Other"                           = "Other fossil"       # default; ITA, SWE, NLD in section 3
)
excluded_types <- c("Hydro Pumped Storage", "Energy storage")

################################################################################
# 2. Read and aggregate each file to UTC days
################################################################################
clean_col <- function(x) {
  x <- str_replace(x, "^\\('(.*)', '(.*)'\\)$", "\\1|\\2")       # tuple strings
  x <- ifelse(str_detect(x, "\\|"), x, paste0(x, "|Actual Aggregated"))
  str_replace(x, "poundage", "pondage")                          # typo in GBR files
}

read_day <- function(f) {
  # All value columns as numbers: readr's type guess from the first rows
  # turned columns that start empty into logical and dropped their values
  hdr <- names(read_csv(f, n_max = 0, show_col_types = FALSE))
  ct  <- setNames(c(list(col_character()), rep(list(col_double()), length(hdr) - 1)), hdr)
  d <- read_csv(f, col_types = do.call(cols, ct), progress = FALSE,
                name_repair = "minimal")
  names(d)[1] <- "time_utc"
  d <- d |> mutate(time_utc = as.POSIXct(time_utc, tz = "UTC")) |>
    arrange(time_utc) |> distinct(time_utc, .keep_all = TRUE)
  if (nrow(d) < 2) return(NULL)
  # Files from the month-wise fallback hold one type in two column formats
  # (different months each): add them up, NA only where both are NA
  nm   <- clean_col(names(d)[-1])
  vals <- as.matrix(d[-1])
  merged <- sapply(unique(nm), \(n) {
    m <- vals[, nm == n, drop = FALSE]
    ifelse(rowSums(!is.na(m)) == 0, NA_real_, rowSums(m, na.rm = TRUE))
  })
  d <- bind_cols(d[1], as_tibble(matrix(merged, nrow = nrow(d),
                                        dimnames = list(NULL, unique(nm)))))
  # step length in hours: to the next time stamp, at most 1 h; last row: mode
  step <- as.numeric(difftime(lead(d$time_utc), d$time_utc, units = "hours"))
  step[is.na(step)] <- as.numeric(names(which.max(table(round(step, 4)))))
  step <- pmin(step, 1)
  gen <- d |> select(ends_with("|Actual Aggregated"))
  day <- as.Date(d$time_utc, tz = "UTC")
  mwh <- as.matrix(gen) * step                       # NA stays NA
  tibble(date = day, hours = step) |>
    bind_cols(as_tibble(mwh, .name_repair = "minimal")) |>
    group_by(date) |>
    summarise(hours = sum(hours),
              across(-hours, ~ if (all(is.na(.x))) NA_real_ else sum(.x, na.rm = TRUE)),
              .groups = "drop") |>
    pivot_longer(-c(date, hours), names_to = "type", values_to = "mwh",
                 values_drop_na = TRUE) |>
    mutate(type = str_remove(type, "\\|Actual Aggregated$"))
}

files <- list.files(dir_entsoe, pattern = "^[A-Z]{3}_\\d{4}\\.csv$", full.names = TRUE)
message(length(files), " raw files")
daily_types <- map_dfr(files, \(f) {
  x <- read_day(f)                                   # NULL for empty files (HRV 2018)
  if (is.null(x)) return(NULL)
  x |> mutate(iso_3_code = str_sub(basename(f), 1, 3), .before = 1)
})

# Types without a mapping stop the script (nothing is dropped silently)
unmapped <- setdiff(unique(daily_types$type), c(names(map_type), excluded_types))
if (length(unmapped)) stop("Unmapped generation types: ", paste(unmapped, collapse = ", "))

################################################################################
# 3. Daily generation by Ember category
################################################################################
# A day can appear in two files (year boundary in UTC); sum within file
# first, then keep the largest coverage per country-day-type.
#
# ENTSO-E "Other" (decision 1, 10 Dec 2026): Ember allocates it country by
# country. Evidence, annual means 2017-19: ITA "Other" 55.0 TWh = Ember gas
# minus ENTSO-E gas; SWE 8.5 TWh = the bioenergy gap; BEL, SVK, LVA, LTU,
# HUN, SRB = the other-fossil gap. NLD (Ember uses CBS): "Other" is split
# over gas, coal, bioenergy, other fossil and other renewables in
# proportion to the positive gaps below.
other_fixed <- c("ITA" = "Gas", "SWE" = "Bioenergy")
gap_years   <- 2017:2019

ember_gen_y <- read_delim(path_ember, delim = ";",
                          locale = locale(decimal_mark = ",", grouping_mark = "."),
                          show_col_types = FALSE) |>
  janitor::clean_names() |>
  filter(iso_3_code == "NLD", year(dmy(date)) %in% gap_years,
         electricity_source %in% c("Coal", "Gas", "Bioenergy", "Other fossil",
                                   "Other renewables", "Hydro", "Nuclear",
                                   "Solar", "Wind")) |>
  group_by(category = electricity_source) |>
  summarise(ember = sum(generation_t_wh), .groups = "drop")
nld_split <- daily_types |>
  filter(iso_3_code == "NLD", year(date) %in% gap_years,
         !type %in% c(excluded_types, "Other")) |>
  mutate(category = recode(map_type[type], "Hard coal" = "Coal", "Lignite" = "Coal",
                           "Onshore wind" = "Wind", "Offshore wind" = "Wind")) |>
  group_by(category) |>
  summarise(entsoe = sum(mwh) / 1e6, .groups = "drop") |>
  right_join(ember_gen_y, by = "category") |>
  # Only the thermal and other categories "Other" can stand for; ENTSO-E's
  # shortfall in solar and wind is small-scale capacity it does not record
  filter(category %in% c("Coal", "Gas", "Bioenergy", "Other fossil", "Other renewables")) |>
  mutate(gap = pmax(ember - coalesce(entsoe, 0), 0),
         share = gap / sum(gap),
         category = recode(category, "Coal" = "Hard coal")) |>   # NLD coal = hard coal
  filter(share > 0) |>
  select(category, share)
print(nld_split)
stopifnot(abs(sum(nld_split$share) - 1) < 1e-9)

daily_mapped <- daily_types |>
  filter(!type %in% excluded_types) |>
  mutate(category = case_when(
    type == "Other" & iso_3_code %in% names(other_fixed) ~ other_fixed[iso_3_code],
    TRUE ~ map_type[type]))
daily_mapped <- bind_rows(
  daily_mapped |> filter(!(type == "Other" & iso_3_code == "NLD")),
  daily_mapped |> filter(type == "Other", iso_3_code == "NLD") |>
    select(-category) |>
    cross_join(nld_split) |>
    mutate(mwh = mwh * share) |>
    select(-share))

daily_generation <- daily_mapped |>
  group_by(iso_3_code, date, category) |>
  summarise(twh = sum(mwh) / 1e6, .groups = "drop")

# Check: mapping keeps total generation unchanged
stopifnot(abs(sum(daily_generation$twh) -
              sum(daily_types$mwh[!daily_types$type %in% excluded_types]) / 1e6) < 1e-6)

coverage <- daily_types |>
  group_by(iso_3_code, date) |>
  summarise(hours = max(hours), .groups = "drop")

################################################################################
# 4. Ember emission factors (country x month x source, gCO2e/kWh)
################################################################################
ember <- read_delim(path_ember, delim = ";",
                    locale = locale(decimal_mark = ",", grouping_mark = "."),
                    show_col_types = FALSE) |>
  janitor::clean_names() |>
  filter(area_type == "Country or economy") |>
  mutate(date = dmy(date), year = year(date))

ef_month <- ember |>
  filter(electricity_source %in% unique(map_type),
         generation_t_wh > 0, !is.na(emissions_intensity_g_co2e_k_wh)) |>
  transmute(iso_3_code, year, month = month(date), category = electricity_source,
            ef = emissions_intensity_g_co2e_k_wh, gen = generation_t_wh)
coal_month <- ember |>
  filter(electricity_source == "Coal", generation_t_wh > 0) |>
  transmute(iso_3_code, year, month = month(date), ef_coal = emissions_intensity_g_co2e_k_wh)
ef_year <- ef_month |>
  group_by(iso_3_code, year, category) |>
  summarise(ef_y = weighted.mean(ef, gen), .groups = "drop")
# IPCC AR5 midpoints used by Ember for the global categories (methodology)
ef_default <- c("Bioenergy" = 230, "Hydro" = 24, "Solar" = 48,
                "Other renewables" = 38, "Other fossil" = 700)

################################################################################
# 5. Factor for every country-day-category, with fallbacks
################################################################################
# 1 same country, month, source; 2 hard coal / lignite: Ember "Coal" of that
# month; 3 same country and source, nearest year (e.g. TUR 2015-17 from
# 2018); 4 IPCC default (global categories); 5 median over countries of that
# source and year (nuclear, wind, gas, coal).
nearest_year <- function(iso, cat, yr) {
  cand <- ef_year[ef_year$iso_3_code == iso & ef_year$category == cat, ]
  if (!nrow(cand)) return(NA_real_)
  cand$ef_y[which.min(abs(cand$year - yr))]
}
eu_median <- ef_year |> group_by(year, category) |>
  summarise(ef_med = median(ef_y), .groups = "drop")

gen_ef <- daily_generation |>
  mutate(year = year(date), month = month(date)) |>
  left_join(ef_month |> select(-gen), by = c("iso_3_code", "year", "month", "category")) |>
  left_join(coal_month, by = c("iso_3_code", "year", "month")) |>
  mutate(ef_source = ifelse(!is.na(ef), "ember_month", NA),
         ef = ifelse(is.na(ef) & category %in% c("Hard coal", "Lignite"), ef_coal, ef),
         ef_source = ifelse(is.na(ef_source) & !is.na(ef), "ember_coal", ef_source))

need <- gen_ef |> filter(is.na(ef)) |> distinct(iso_3_code, category, year)
need$ef_near <- pmap_dbl(list(need$iso_3_code, need$category, need$year), nearest_year)
gen_ef <- gen_ef |>
  left_join(need, by = c("iso_3_code", "category", "year")) |>
  left_join(eu_median, by = c("year", "category")) |>
  mutate(ef_source = case_when(!is.na(ef_source) ~ ef_source,
                               !is.na(ef_near) ~ "ember_nearest_year",
                               category %in% names(ef_default) ~ "ipcc_default",
                               TRUE ~ "median_countries"),
         ef = coalesce(ef, ef_near, unname(ef_default[category]), ef_med)) |>
  select(iso_3_code, date, category, twh, ef, ef_source)
stopifnot(!anyNA(gen_ef$ef))

################################################################################
# 6. Daily CI and monthly check against Ember
################################################################################
daily_ci <- gen_ef |>
  group_by(iso_3_code, date) |>
  summarise(gen_twh = sum(twh),
            emis_kt = sum(twh * ef),                 # TWh x g/kWh = kt
            ci      = emis_kt / gen_twh,             # gCO2e/kWh
            share_ef_fallback = sum(twh[ef_source != "ember_month"]) / gen_twh,
            .groups = "drop") |>
  left_join(coverage, by = c("iso_3_code", "date")) |>
  mutate(complete = hours >= 23)                     # 23 h allows DST-like gaps

check <- daily_ci |>
  mutate(date = floor_date(date, "month")) |>
  group_by(iso_3_code, date) |>
  summarise(ci_daily = sum(emis_kt) / sum(gen_twh), gen_daily = sum(gen_twh),
            days = n(), .groups = "drop") |>
  inner_join(ember |> filter(electricity_source == "Total generation") |>
               transmute(iso_3_code, date, ci_ember = emissions_intensity_g_co2e_k_wh,
                         gen_ember = generation_t_wh),
             by = c("iso_3_code", "date")) |>
  filter(days >= 25)

check_country <- check |>
  group_by(iso_3_code) |>
  summarise(months = n(),
            cor_ci = cor(ci_daily, ci_ember),
            mean_diff_ci = mean(ci_daily - ci_ember),
            mean_abs_diff_ci = mean(abs(ci_daily - ci_ember)),
            gen_ratio = sum(gen_daily) / sum(gen_ember),
            .groups = "drop") |>
  mutate(across(where(is.numeric), ~ round(.x, 3))) |>
  arrange(desc(mean_abs_diff_ci))
print(check_country, n = Inf)

saveRDS(gen_ef,   file.path(dir_processed, "daily_generation.rds"))
saveRDS(daily_ci, file.path(dir_processed, "daily_ci.rds"))
saveRDS(check,    file.path(dir_processed, "daily_ci_check_monthly.rds"))
write_csv(check_country, file.path(dir_tables, "checks", "daily_ci_vs_ember.csv"))
message("Daily CI written: ", n_distinct(daily_ci$iso_3_code), " countries, ",
        nrow(daily_ci), " country-days")
