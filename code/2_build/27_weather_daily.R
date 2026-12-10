################################################################################
# Master's thesis: The Carbon Cost of Gas Dependence
# Script: 2_build/27_weather_daily.R
# Purpose: Daily weather controls per country, 2015-2024 (decision 8 Dec 2026,
#          docs/decisions_log.md "Wetter auf Tagesbasis"):
#   1. HDD / CDD rebuilt daily with the C3S definition (Product User Guide,
#      "Electricity and Energy Demand Models" 2.1,
#      https://confluence.ecmwf.int/x/rGYEJQ):
#        HDD = 18 - T if T < 15 C,  CDD = T - 21 if T >= 24 C,
#      T = daily mean 2m temperature per 0.25 degree grid cell
#      (1_download/13_era5_t2m_grid.py; UTC days), then aggregated to the
#      country with the C3S population weights x C3S admin-0 mask (area
#      fraction of the cell inside the country).
#      IMPLEMENTATION CHOICE (to be confirmed by the check in step 4):
#        w_c = mask_c x pop_c / sum(mask x pop), country value = sum w_c HDD_c.
#      The guide does not spell out the formula beyond "population weighted".
#   2. Wind (WON, 6 MW / 135 m turbine) and solar (SPV) daily capacity
#      factors, C3S ADM0 files downloaded 8 Dec (download_20261208).
#   3. Precipitation (IWP, monthly only): the monthly value is assigned to
#      every day of the month (C3S does not disaggregate IWP to days).
#      Empty IWP in the raw files -> 0, as in 22_monthly_panel.R.
#   4. Check: daily HDD/CDD summed to months vs the monthly C3S HDD/CDD.
#
# Output: data/processed/weather_daily.rds   country x day
#         output/tables/checks/hdd_cdd_daily_vs_c3s.csv   monthly check
################################################################################

source("code/00_setup.R")
library(terra)

years <- 2015:2024

dir_t2m   <- file.path(path_era5, "t2m_daily_grid")
dir_masks <- file.path(path_era5, "masks", "unzipped")
dir_daily <- file.path(path_era5, "download_20261208")

# Countries: everything in the daily CI data and the monthly panel
iso3 <- union(unique(readRDS(file.path(dir_processed, "daily_ci.rds"))$iso_3_code),
              unique(readRDS(file.path(dir_processed, "final_panel.rds"))$iso_3_code))
iso2 <- countrycode(iso3, "iso3c", "iso2c", custom_match = c("XKX" = "XK"))
names(iso2) <- iso3
iso2_to_iso3 <- setNames(iso3, iso2)


# ---- 1. Degree days from the grid --------------------------------------------
# Unzip the masks once (zip from 1_download/13_era5_t2m_grid.py)
if (!dir.exists(dir_masks)) {
  unzip(file.path(path_era5, "masks", "c3s_popweights_masks.zip"), exdir = dir_masks)
}
f_mask <- file.path(dir_masks, "ANCI_ADM0B-mask_C3S2LOT1_025d_v1.00.nc")
f_pop  <- file.path(dir_masks, "ANCI_POPW-coeff_C3S2LOT1_025d_v1.00.nc")

# Region codes of the mask layers (string dimension; terra cannot read it as
# values, so take it from the netCDF metadata)
meta <- describe(f_mask)
region_codes <- meta[grepl("NETCDF_DIM_region_VALUES", meta)][1] |>
  str_extract("(?<=\\{).*(?=\\})") |>
  str_split(",") |> unlist()
stopifnot(length(region_codes) == nlyr(rast(f_mask)))

missing_mask <- setdiff(iso2, region_codes)
if (length(missing_mask) > 0) stop("No C3S mask for: ", paste(missing_mask, collapse = ", "))

# Grid of the temperature files (Europe, -32..45 E, 27..72 N)
t2m_template <- rast(file.path(dir_t2m, "t2m_daily_mean_2015.nc"))[[1]]

# Masks and population: global 0..360 grid -> -180..180, cropped to Europe
to_europe <- function(r) {
  r |> rotate() |> crop(t2m_template, snap = "near") |> resample(t2m_template, method = "near")
}
mask_eu <- rast(f_mask)[[match(iso2, region_codes)]] |> to_europe()
names(mask_eu) <- iso3
pop_eu <- rast(f_pop) |> to_europe()
stopifnot(compareGeom(mask_eu, t2m_template), compareGeom(pop_eu, t2m_template))

# Weight matrix: cells x countries, columns sum to 1
W <- values(mask_eu) * as.vector(values(pop_eu))
W[is.na(W)] <- 0
pop_in_country <- colSums(W)
if (any(pop_in_country == 0)) stop("Zero population weight: ",
                                   paste(iso3[pop_in_country == 0], collapse = ", "))
W <- sweep(W, 2, pop_in_country, "/")

# Same weights for the plain population-weighted mean temperature (kept as
# a by-product; degree days from it would be a different measure)
degree_days_year <- function(y) {
  t2m <- rast(file.path(dir_t2m, sprintf("t2m_daily_mean_%d.nc", y)))
  stopifnot(compareGeom(t2m[[1]], t2m_template))
  Tc  <- values(t2m) - 273.15                       # cells x days, Kelvin -> C
  if (anyNA(Tc[rowSums(W) > 0, ])) stop("NA temperature inside a country, ", y)
  Tc[is.na(Tc)] <- 0                                # cells with zero weight only
  hdd <- ifelse(Tc < 15, 18 - Tc, 0)
  cdd <- ifelse(Tc >= 24, Tc - 21, 0)
  dates <- as.Date(time(t2m))
  agg <- function(M, name) {
    out <- crossprod(W, M)                          # countries x days
    tibble(iso_3_code = rep(iso3, times = ncol(out)),
           date = rep(dates, each = nrow(out)),
           !!name := as.vector(out))
  }
  agg(hdd, "hdd") |>
    left_join(agg(cdd, "cdd"), by = c("iso_3_code", "date")) |>
    left_join(agg(Tc, "t2m_popw"), by = c("iso_3_code", "date"))
}

dd_daily <- map_dfr(years, \(y) { message("degree days ", y); degree_days_year(y) })


# ---- 2. Wind and solar, daily (C3S ADM0) --------------------------------------
read_c3s <- function(files) {
  files |>
    set_names(basename(files)) |>
    map_dfr(~ read_csv(.x, comment = "#", show_col_types = FALSE,
                       col_types = cols(Date = col_date(), .default = col_double())),
            .id = "file") |>
    mutate(variable = str_extract(file, "(?<=T639_)[A-Z]{3}")) |>
    select(variable, Date, any_of(unname(iso2))) |>
    pivot_longer(-c(variable, Date), names_to = "iso2", values_to = "value") |>
    mutate(iso_3_code = iso2_to_iso3[iso2]) |>
    select(-iso2)
}

ws_files <- list.files(dir_daily, pattern = "T639_(WON|SPV)_.*_01d_.*\\.csv$",
                       full.names = TRUE)
wind_solar <- read_c3s(ws_files) |>
  filter(year(Date) %in% years) |>
  pivot_wider(names_from = variable, values_from = value) |>
  rename(date = Date, wind_pot = WON, solar_pot = SPV)

# Check: one row per country and day
stopifnot(!anyDuplicated(wind_solar[, c("iso_3_code", "date")]))


# ---- 3. Precipitation (monthly IWP, assigned to each day) and monthly C3S ----
monthly_files <- list.files(path_era5, pattern = "T639_(IWP|HDD|CDD)_.*\\.csv$",
                            full.names = TRUE)
c3s_monthly <- read_c3s(monthly_files) |>
  mutate(year = year(Date), month = month(Date)) |>
  filter(year %in% years) |>
  select(-Date) |>
  pivot_wider(names_from = variable, values_from = value)

precip_m <- c3s_monthly |>
  transmute(iso_3_code, year, month,
            precip_zero_fill = iso_3_code %in% precip_zero_countries & !is.na(HDD),
            precip = ifelse(precip_zero_fill, 0, IWP))


# ---- 4. Check: daily degree days summed to months vs monthly C3S --------------
check <- dd_daily |>
  mutate(year = year(date), month = month(date)) |>
  group_by(iso_3_code, year, month) |>
  summarise(hdd_daily = sum(hdd), cdd_daily = sum(cdd), .groups = "drop") |>
  inner_join(c3s_monthly |> select(iso_3_code, year, month, hdd_c3s = HDD, cdd_c3s = CDD),
             by = c("iso_3_code", "year", "month"))

check_country <- check |>
  group_by(iso_3_code) |>
  summarise(n_months = n(),
            hdd_mean_c3s  = mean(hdd_c3s, na.rm = TRUE),
            hdd_mean_diff = mean(hdd_daily - hdd_c3s, na.rm = TRUE),
            hdd_max_absdiff = max(abs(hdd_daily - hdd_c3s), na.rm = TRUE),
            hdd_cor = cor(hdd_daily, hdd_c3s, use = "complete.obs"),
            cdd_mean_c3s  = mean(cdd_c3s, na.rm = TRUE),
            cdd_mean_diff = mean(cdd_daily - cdd_c3s, na.rm = TRUE),
            cdd_max_absdiff = max(abs(cdd_daily - cdd_c3s), na.rm = TRUE),
            cdd_cor = cor(cdd_daily, cdd_c3s, use = "complete.obs"),
            .groups = "drop") |>
  arrange(hdd_cor)

print(check_country, n = Inf)


# ---- 5. Combine and save -------------------------------------------------------
weather_daily <- dd_daily |>
  left_join(wind_solar, by = c("iso_3_code", "date")) |>
  mutate(year = year(date), month = month(date)) |>
  left_join(precip_m, by = c("iso_3_code", "year", "month")) |>
  select(iso_3_code, date, hdd, cdd, t2m_popw, wind_pot, solar_pot,
         precip, precip_zero_fill) |>
  arrange(iso_3_code, date)

summary(weather_daily)

saveRDS(weather_daily, file.path(dir_processed, "weather_daily.rds"))
write_csv(check_country, file.path(dir_tables, "checks", "hdd_cdd_daily_vs_c3s.csv"))
