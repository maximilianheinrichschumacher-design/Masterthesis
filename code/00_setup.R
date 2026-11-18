################################################################################
# Master's thesis: Russian gas exposure and carbon intensity of electricity
# Script: 00_setup.R
# Purpose: Packages, paths and design settings shared by all scripts.
#          Every other script starts with source("code/00_setup.R").
#
# Change paths and design choices HERE only, never inside the other scripts.
# All paths are relative to the project root (open Masterthesis.Rproj).
################################################################################


# ---- Packages ----------------------------------------------------------------
library(eurostat)
library(dplyr)
library(tidyr)
library(readr)
library(janitor)
library(lubridate)
library(countrycode)
library(purrr)
library(stringr)


# ---- Paths -------------------------------------------------------------------
# Raw downloads live outside the repository (too large for Git).
# If you move them, change only raw_dir.
raw_dir <- "C:/Masterarbeit_Daten"

path_ember <- file.path(raw_dir,
  "01. European Electricity Generation and Emissions 2015–2026",
  "release_generation_monthly_lower.csv")
path_era5  <- file.path(raw_dir, "06. Era5")

# Outputs inside the project
dir_processed <- "data/processed"
dir_figures   <- "output/figures"
dir_tables    <- "output/tables"

for (d in c(dir_processed, dir_figures, dir_tables)) {
  dir.create(d, recursive = TRUE, showWarnings = FALSE)
}


# ---- Design settings ---------------------------------------------------------
# Main estimation period (see exposé). Used only to flag months, not to cut
# the data, so extended periods remain available for robustness.
main_period_years <- 2015:2024

# Base periods for the pre-war variables (see 02_build_panel.R section 6).
# Main specification first; the others are robustness variants.
base_periods <- list(
  main  = list(years = 2017:2019, suffix = ""),
  b1519 = list(years = 2015:2019, suffix = "_1519"),
  b19   = list(years = 2019,      suffix = "_19")
)

# Alternative exposure horizons built from MONTHLY gas data (robustness).
# Russian share and gas share of generation are both computed over the
# window: flows (and Eurostat imports) are summed over the months first,
# then the network is solved once (01_gas_origin_flows.R section 6,
# 02_build_panel.R section 6.2). The suffix is appended to the variables.
exposure_windows <- list(
  w1719m = list(from = "2017-01-01", to = "2019-12-01", suffix = "_w1719m"), # main base period, pooled monthly (check)
  w1921  = list(from = "2019-01-01", to = "2021-12-01", suffix = "_w1921"),  # three years before the war, incl. Covid
  w21    = list(from = "2021-01-01", to = "2021-12-01", suffix = "_w21"),    # last full pre-war year
  w12m   = list(from = "2021-02-01", to = "2022-01-01", suffix = "_w12m")    # 12 months before the invasion
)

# Countries excluded as directly affected by the war (ISO-3)
excluded_countries <- c("RUS", "UKR", "BLR")

# Countries with no Russian gas dependence for structural reasons: no gas
# network and no gas use before 2022 (Eurostat nrg_cb_gas: imports,
# production and gross inland consumption = 0 in 2015-2021; Ember: 0 TWh
# gas generation). Their exposure is set to 0 (Data Cleaning Log, Step 9).
structural_zero <- c("CYP", "MNE", "XKX")

# Countries whose Eurostat Russian share (nrg_ind_idogas) is wrong because
# they report no partner countries: Austria shows 0% although 82% of its
# supply was Russian (flows, 2017-2019). Their Eurostat exposure uses the
# flow-based supply share instead, flagged ru_eurostat_filled (decision
# 18 Nov 2026; Data Cleaning Log Step 4 and 12).
eurostat_from_flow <- c("AUT")

# Countries whose ERA5 capacity-weighted precipitation (IWP) is empty in the
# raw files (no hydro capacity to weight by). precip is set to 0 for them
# and flagged precip_zero_fill (Data Cleaning Log, Step 9).
precip_zero_countries <- c("DNK", "EST", "HUN", "NLD", "MLT", "CYP", "XKX")


# ---- Hand-coded policy indicators (robustness) -------------------------------
# Built in 02_build_panel.R section 7.1; sources in docs/sources.md.

# EU-27 member states (membership since before 2015; UK left on 31 Jan 2020).
# Used for the EU-only sample.
eu27 <- c("AUT", "BEL", "BGR", "HRV", "CYP", "CZE", "DNK", "EST", "FIN",
          "FRA", "DEU", "GRC", "HUN", "IRL", "ITA", "LVA", "LTU", "LUX",
          "MLT", "NLD", "POL", "PRT", "ROU", "SVK", "SVN", "ESP", "SWE")

# EU ETS coverage of the power sector, by country: first and last month
# under the EU ETS (or a linked system). Countries not listed: never covered.
#   - EU-27: whole panel; Croatia from 1 Jan 2013 (EU ETS entry).
#   - Norway: EEA member, in the EU ETS since 2008.
#   - United Kingdom: left the EU ETS on 31 Dec 2020, UK ETS from 1 Jan 2021
#     (Northern Ireland's power plants stay in the EU ETS; ignored, since
#     Ember reports the UK as one country).
#   - Switzerland: Swiss ETS linked to the EU ETS from 1 Jan 2020.
ets_periods <- tibble::tribble(
  ~iso_3_code, ~ets_from,    ~ets_to,
  "NOR",       "2008-01-01", NA,
  "GBR",       "2005-01-01", "2020-12-01",
  "CHE",       "2020-01-01", NA,
  "HRV",       "2013-01-01", NA
) |>
  dplyr::bind_rows(
    tibble::tibble(iso_3_code = setdiff(eu27, "HRV"),
                   ets_from = "2005-01-01", ets_to = NA)
  ) |>
  dplyr::mutate(ets_from = as.Date(ets_from),
                ets_to   = as.Date(ifelse(is.na(ets_to), "2099-12-01", ets_to)))

# Iberian exception: cap on the gas price used for power generation in
# Spain and Portugal, applied from 15 June 2022 until 31 December 2023.
# June 2022 counts as a cap month (cap in force for half the month), so the
# dummy is 1 for 19 months.
iberia_countries <- c("ESP", "PRT")
iberia_from      <- as.Date("2022-06-01")
iberia_to        <- as.Date("2023-12-01")

# Direct pipeline link to Russia (country level, pre-war 2017-2019):
# pipeline_ru     = border entry point for gas coming directly from Russia
#                   or Belarus (Belarus counts as Russian source, as in
#                   01_gas_origin_flows.R):
#                   DEU (Nord Stream, Greifswald), POL (Yamal, Kondratki /
#                   Wysokoje), LTU (Kotlovka, from Belarus), LVA (Korneti,
#                   Izborsk-Incukalns), EST (Varska, Narva), FIN (Imatra),
#                   TUR (Blue Stream; TurkStream from 2020).
# pipeline_ru_ukr = pipeline_ru plus first entry of Russian transit gas from
#                   Ukraine: SVK (Velke Kapusany), HUN (Beregdaroc),
#                   ROU (Isaccea, Mediesu Aurit). POL (Hermanowice) is
#                   already in pipeline_ru.
pipeline_ru_countries     <- c("DEU", "POL", "LTU", "LVA", "EST", "FIN", "TUR")
pipeline_ru_ukr_countries <- c(pipeline_ru_countries, "SVK", "HUN", "ROU")


# ---- Frozen Eurostat downloads -----------------------------------------------
# Eurostat revises its tables, so live downloads can silently change the
# exposure. get_eurostat_frozen() downloads a table once, saves it as
# data/raw/eurostat/<id>_<hash of the query>_<YYYYMMDD>.rds and afterwards
# always reads the newest saved copy. Each query (id + filters) is stored
# separately and listed in data/raw/eurostat/manifest.csv.
# To refresh on purpose: delete (or move) the file, rerun, and log the new
# download date in docs/sources.md.
dir_eurostat <- "data/raw/eurostat"
dir.create(dir_eurostat, recursive = TRUE, showWarnings = FALSE)

get_eurostat_frozen <- function(id, ...) {
  key   <- paste0(id, "_", substr(rlang::hash(list(id, list(...))), 1, 8))
  saved <- sort(list.files(dir_eurostat, pattern = paste0("^", key, "_[0-9]{8}[.]rds$"),
                           full.names = TRUE))
  if (length(saved) > 0) return(readRDS(saved[length(saved)]))

  x    <- eurostat::get_eurostat(id, ...)
  file <- file.path(dir_eurostat, paste0(key, "_", format(Sys.Date(), "%Y%m%d"), ".rds"))
  saveRDS(x, file)
  manifest <- file.path(dir_eurostat, "manifest.csv")
  args     <- list(...)
  entry    <- data.frame(
    file       = basename(file),
    id         = id,
    filters    = paste(deparse(args$filters, width.cutoff = 500L), collapse = ""),
    downloaded = format(Sys.Date()),
    rows       = nrow(x)
  )
  write.table(entry, manifest, sep = ",", row.names = FALSE,
              col.names = !file.exists(manifest), append = file.exists(manifest))
  message("Eurostat ", id, " downloaded and frozen as ", basename(file))
  x
}
