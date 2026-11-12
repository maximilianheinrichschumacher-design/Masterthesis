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

# Countries whose ERA5 capacity-weighted precipitation (IWP) is empty in the
# raw files (no hydro capacity to weight by). precip is set to 0 for them
# and flagged precip_zero_fill (Data Cleaning Log, Step 9).
precip_zero_countries <- c("DNK", "EST", "HUN", "NLD", "MLT", "CYP", "XKX")
