################################################################################
# Master's thesis: Russian gas exposure and carbon intensity of electricity
# Script: 1_download/11_entsog_flows.R
# Purpose: Physical gas flows from the ENTSOG Transparency Platform for the
#          border points where the IEA Gas Trade Flows have gaps (N/A).
#          Used in 2_build/21_gas_network.R to fill those months.
#
# Why: The IEA file has no values for several large points from 2019 on,
#   e.g. Russia -> Ukraine (~7.7 bcm/month before), Norway / Belgium /
#   Germany -> Netherlands, Ukraine and Serbia -> Hungary (2020-2021).
#   Without filling, the monthly Russian shares from 2021 on are wrong
#   (Data Cleaning Log, Step 10). ENTSOG publishes the same border points,
#   reported by the TSOs, as daily physical flows in kWh.
#
# Method:
#   - entsog_map links each IEA series (point, exit, entry) to one or more
#     ENTSOG point directions; their flows are summed. The receiving TSO is
#     used where possible (entry side).
#   - Daily "Physical Flow" (kWh/d) is downloaded per point direction and
#     year, cached as CSV in raw_dir, and summed to months (GWh).
#   - Conversion to mcm happens in 2_build/21_gas_network.R, calibrated per
#     series on months where IEA and ENTSOG both have values.
#
# Not filled: UK points (the UK TSO's ENTSOG reporting is incomplete after
#   Brexit; the UK's Russian share is near zero anyway), Moldova, and
#   origins outside the network (Algeria -> Tunisia etc.).
#
# API: https://transparency.entsog.eu/api/v1/operationaldatas
#      (manual: docs/references/ENTSOG_TP_API_UserManual_v3.0.pdf)
# Output: data/processed/entsog_monthly.rds  (IEA series x month, GWh)
################################################################################

source("code/00_setup.R")
library(jsonlite)

entsog_dir <- file.path(raw_dir, "02. Gas Imports", "ENTSOG")
dir.create(entsog_dir, recursive = TRUE, showWarnings = FALSE)
# The API serves only the last five years ("archived on a rolling basis";
# older data are not available through the API, checked 12 Nov 2026), so
# ENTSOG fills months from 2021; 2019-2020 gaps stay imputed.
entsog_years <- 2021:2026

# IEA series -> ENTSOG point directions (operatorKey + pointKey + direction).
# Keys from /operatorpointdirections (downloaded 12 Nov 2026).
entsog_map <- tribble(
  ~point,                     ~exit,           ~entry,        ~keys,
  "Not Elsewhere Specified",  "Russia",        "Ukraine",     c("UA-TSO-0001ITP-00184entry",   # Sudzha
                                                                "UA-TSO-0001ITP-00183entry"),  # Sokhranovka
  # Beregdaróc 1400 has zero capacity from May 2020; flows run via VIP Bereg
  "Beregdaróc",               "Ukraine",       "Hungary",     c("HU-TSO-0001ITP-00095entry",
                                                                "HU-TSO-0001ITP-10006entry"),
  "Beregdaróc",               "Hungary",       "Ukraine",     "HU-TSO-0001ITP-10006exit",
  "Kiskundorozsma",           "Hungary",       "Serbia",      "HU-TSO-0001ITP-00055exit",
  "Kiskundorozsma",           "Serbia",        "Hungary",     "HU-TSO-0001ITP-10013entry",     # TurkStream route, from Oct 2021
  "Emden (EPT1)",             "Norway",        "Netherlands", "NL-TSO-0001ITP-00160entry",
  "Emden (NPT)",              "Norway",        "Netherlands", "NL-TSO-0001ITP-00161entry",
  "Gate",                     "Liquefied Natural Gas", "Netherlands", "NL-TSO-0001LNG-00027entry",
  "Hilvarenbeek",             "Belgium",       "Netherlands", "NL-TSO-0001ITP-00038entry",
  "Zelzate (Zebra)",          "Belgium",       "Netherlands", "NL-TSO-0001ITP-00110entry",
  "S Gravenvoeren",           "Belgium",       "Netherlands", "NL-TSO-0001ITP-00258entry",
  "S Gravenvoeren",           "Netherlands",   "Belgium",     "NL-TSO-0001ITP-00258exit",
  "Zandvliet (H)",            "Netherlands",   "Belgium",     "NL-TSO-0001ITP-00088exit",
  "Bocholtz",                 "Germany",       "Netherlands", "NL-TSO-0001ITP-00169entry",
  "Zevenaar",                 "Germany",       "Netherlands", "NL-TSO-0001ITP-00259entry",
  "Oude (L-Gas)",             "Germany",       "Netherlands", c("NL-TSO-0001ITP-00107entry",
                                                                "NL-TSO-0001ITP-00118entry"),
  "Bunde",                    "Germany",       "Netherlands", c("NL-TSO-0001ITP-00076entry",
                                                                "NL-TSO-0001ITP-00102entry",
                                                                "NL-TSO-0001ITP-00103entry",
                                                                "NL-TSO-0001ITP-00507entry"),
  "Vlieghuis (RWE)",          "Netherlands",   "Germany",     "NL-TSO-0001ITP-00151exit",
  "Uberackern II",            "Germany",       "Austria",     "AT-TSO-0001ITP-00007entry"
)


################################################################################
# 1. Download (cached per point direction and year)
################################################################################

entsog_get <- function(key, year) {
  f <- file.path(entsog_dir, paste0(key, "_", year, ".csv"))
  if (file.exists(f)) return(read_csv(f, col_types = "cDcd"))
  url <- paste0("https://transparency.entsog.eu/api/v1/operationaldatas.json",
                "?pointDirection=", key,
                "&from=", year, "-01-01&to=", year, "-12-31",
                "&indicator=Physical%20Flow&periodType=day&timezone=CET&limit=-1")
  res <- tryCatch(fromJSON(url)$operationaldatas, error = \(e) NULL)
  out <- if (is.null(res) || length(res) == 0) {
    tibble(key = character(), day = as.Date(character()), unit = character(),
           value = numeric())
  } else {
    as_tibble(res) |>
      transmute(key, day = as.Date(substr(periodFrom, 1, 10)), unit,
                value = as.numeric(value))
  }
  # Years before the current one are final and cached; the current year is
  # cached too and has to be deleted by hand to refresh it
  write_csv(out, f)
  Sys.sleep(0.5)   # be gentle with the API
  out
}

keys <- unique(unlist(entsog_map$keys))
entsog_daily <- map_dfr(keys, \(k) map_dfr(entsog_years, \(y) entsog_get(k, y)))


################################################################################
# 2. Monthly totals per IEA series (GWh)
################################################################################

# One value per key and day (the API can return revised duplicates)
# Future days come back as NA and are dropped
entsog_daily <- entsog_daily |>
  filter(unit == "kWh/d", !is.na(value)) |>
  distinct(key, day, .keep_all = TRUE)

entsog_monthly <- entsog_map |>
  unnest_longer(keys, values_to = "key") |>
  inner_join(entsog_daily, by = "key", relationship = "many-to-many") |>
  mutate(date = floor_date(day, "month")) |>
  group_by(point, exit, entry, date) |>
  summarise(entsog_gwh = sum(value, na.rm = TRUE) / 1e6,
            n_days     = n_distinct(day),
            .groups = "drop") |>
  # only complete months
  filter(n_days >= days_in_month(date) - 1) |>
  select(-n_days)


################################################################################
# 3. Checks and save
################################################################################

# 3.1 Coverage per series: first and last month with data
entsog_monthly |>
  group_by(point, exit, entry) |>
  summarise(first = min(date), last = max(date), n = n(), .groups = "drop") |>
  print(n = Inf)

# 3.2 Mapped keys without any data (check the key)
setdiff(keys, unique(entsog_daily$key))

saveRDS(entsog_monthly, file.path(dir_processed, "entsog_monthly.rds"))
