################################################################################
# Master's thesis: The Carbon Cost of Gas Dependence
# Script: 2_build/24b_hub_prices.R
# Purpose: Daily front-month gas prices per hub on a full calendar
#          (2015-2025), EUR/MWh, for version 2 of the gas price
#          (decisions_log.md, 22 Dec 2026: (1) TTF front month for all,
#          (2) hub front month; day-ahead version dropped).
#
# Sources:
#   TTF   ICE Endex front month, investing.com close (24_prices.R), as in
#         version 1, so TTF countries have the same price in both versions.
#   THE, PSV, CEGH, PEG, NBP  ICE front-month SETTLEMENT prices, Databento
#         (1_download/22_databento_hubs.py -> 2_build/24a_hub_settlements.py
#         -> data/processed/hub_settlements.csv). NBP in GBX/therm:
#         EUR/MWh = GBX / 100 / 0.0293071 MWh per therm / (GBP per EUR, ECB).
#   PVB   MIBGAS PVB month-ahead (product GMAES), Last Price (decision
#         22 Dec 2026): "Last Daily Price" (2015-2022) / "Last Price"
#         (2023-2025) from the annual files MIBGAS_Data_YYYY.xlsx, sheet
#         "Trading Data" / "Trading Data PVB" / "Trading Data PVB&VTP",
#         Area ES. Downloaded by the user 22 Dec 2026.
#
# Rules (provisional, methodology to be confirmed with the user):
#   - Days without a price are carried forward from the last quote, at most
#     max_carry_days calendar days (weekends, holidays). Longer gaps stay NA
#     (e.g. PEG 13 Feb - 22 Jun 2023) and are filled with TTF in
#     25_marginal_costs.R, flagged there.
#   - No carry-back: before a hub's first quote the price is NA.
#   - PVB starts at pvb_start (GMAES hardly traded in 2016-17: 35 and 117
#     days with a price).
#   - THE before 1 Oct 2021: the Databento product GNM is quoted from Dec
#     2018, but the THE market area exists only from 1 Oct 2021 (open: which
#     contract GNM was before; probably NCG). Kept, flagged (the_pre_merger).
#
# Input:  data/processed/hub_settlements.csv, data/processed/prices_daily.rds,
#         raw_dir/07. Fuel and Carbon Prices/Spanish/MIBGAS_Data_YYYY.xlsx
# Output: data/processed/hub_prices_daily.rds   hub x day (long)
#         output/tables/checks/hub_prices_coverage.csv
#         data/processed/iberian_comp_daily.rds   day: Iberian exception (section 6)
################################################################################

source("code/00_setup.R")
library(readxl)

max_carry_days <- 7
pvb_start      <- as.Date("2018-01-01")
mwh_per_therm  <- 0.0293071
the_start      <- as.Date("2021-10-01")

calendar <- tibble(date = seq(as.Date("2015-01-01"), as.Date("2025-12-31"), by = "day"))
prices   <- readRDS(file.path(dir_processed, "prices_daily.rds"))

# 1. ICE hubs (Databento settlements) --------------------------------------------
ice <- read_csv(file.path(dir_processed, "hub_settlements.csv"), show_col_types = FALSE) |>
  left_join(select(prices, date, gbp_per_eur), by = c("trade_date" = "date")) |>
  mutate(eur_mwh = case_when(
    currency == "EUR" ~ price,
    currency == "GBX" ~ price / 100 / mwh_per_therm / gbp_per_eur)) |>
  transmute(hub, date = trade_date, eur_mwh, contract = raw_symbol)
stopifnot(!anyNA(ice$eur_mwh), !anyDuplicated(ice[c("hub", "date")]))

# 2. PVB (MIBGAS GMAES, Last Price) ----------------------------------------------
dir_mibgas <- file.path(raw_dir, "07. Fuel and Carbon Prices", "Spanish")
read_pvb <- function(year) {
  f  <- file.path(dir_mibgas, sprintf("MIBGAS_Data_%d.xlsx", year))
  sh <- intersect(c("Trading Data PVB&VTP", "Trading Data PVB", "Trading Data"), excel_sheets(f))[1]
  d  <- read_excel(f, sheet = sh, guess_max = 50000)
  names(d) <- str_trim(str_remove(names(d), "\\s*\\[.*$|\\n.*$"))
  last_col <- intersect(c("Last Daily Price", "Last Price"), names(d))[1]
  d |> filter(Product == "GMAES", Area == "ES") |>
    transmute(date = as.Date(`Trading day`), eur_mwh = as.numeric(.data[[last_col]]),
              contract = paste("GMAES", format(as.Date(`First Day Delivery`), "%Y-%m")))
}
pvb_all <- map_dfr(2015:2025, read_pvb)
cat("PVB GMAES: trading days with a Last Price, by year\n")
pvb_all |> group_by(year = year(date)) |>
  summarise(rows = n(), with_price = sum(!is.na(eur_mwh))) |> print(n = 20)
pvb <- pvb_all |> filter(!is.na(eur_mwh), date >= pvb_start) |> mutate(hub = "PVB")
stopifnot(!anyDuplicated(pvb$date))

# 3. TTF (as version 1) ------------------------------------------------------------
ttf <- prices |> filter(!ttf_filled, !is.na(ttf_eur_mwh)) |>
  transmute(hub = "TTF", date, eur_mwh = ttf_eur_mwh, contract = "ICE TTF front month (investing.com)")

quotes <- bind_rows(ice, pvb, ttf)

# 4. Full calendar, limited carry-forward -------------------------------------------
hub_prices <- quotes |>
  group_by(hub) |>
  group_modify(\(q, key) {
    calendar |> left_join(q, by = "date") |>
      mutate(quoted    = !is.na(eur_mwh),
             last_date = if_else(quoted, date, as.Date(NA))) |>
      fill(eur_mwh, contract, last_date, .direction = "down") |>
      mutate(age = as.numeric(date - last_date),
             eur_mwh  = if_else(!is.na(age) & age <= max_carry_days, eur_mwh, NA_real_),
             contract = if_else(is.na(eur_mwh), NA_character_, contract),
             filled   = !quoted & !is.na(eur_mwh)) |>
      select(date, eur_mwh, quoted, filled, contract)
  }) |>
  ungroup() |>
  mutate(the_pre_merger = hub == "THE" & date < the_start)

stopifnot(!anyDuplicated(hub_prices[c("hub", "date")]))

# 5. Checks and coverage --------------------------------------------------------------
coverage <- hub_prices |>
  group_by(hub) |>
  summarise(first_quote = min(date[quoted]), last_quote = max(date[quoted]),
            quoted_days = sum(quoted), filled_days = sum(filled),
            na_days_after_first = sum(is.na(eur_mwh) & date > min(date[quoted]))) |>
  arrange(first_quote)
print(coverage)
write_csv(coverage, file.path(dir_tables, "checks", "hub_prices_coverage.csv"))

cat("\nGaps longer than", max_carry_days, "days after the first quote (left NA):\n")
hub_prices |> group_by(hub) |> filter(date > min(date[quoted])) |>
  mutate(gap = is.na(eur_mwh), run_id = cumsum(gap != lag(gap, default = FALSE))) |>
  filter(gap) |> group_by(hub, run_id) |>
  summarise(from = min(date), to = max(date), days = n(), .groups = "drop") |>
  select(-run_id) |> print()

cat("\nAnnual means, EUR/MWh (days with a price):\n")
hub_prices |> group_by(hub, year = year(date)) |>
  summarise(p = round(mean(eur_mwh, na.rm = TRUE), 1), .groups = "drop") |>
  pivot_wider(names_from = hub, values_from = p) |> print(n = 20)

# Plausibility: NBP and PVB below TTF in 2022 (expected), others close.
m22 <- hub_prices |> filter(year(date) == 2022) |> group_by(hub) |>
  summarise(p = mean(eur_mwh, na.rm = TRUE)) |> tibble::deframe()
stopifnot(m22["NBP"] < m22["TTF"], m22["PVB"] < m22["TTF"])

saveRDS(hub_prices, file.path(dir_processed, "hub_prices_daily.rds"))
message("Saved hub_prices_daily.rds: ", n_distinct(hub_prices$hub), " hubs x ",
        nrow(calendar), " days")

################################################################################
# 6. Iberian exception (RDL 10/2022): daily compensation per MWh_el
################################################################################
# Decision 29 Dec 2026: control for the cap (main: dummy iberian_cap_binding;
# robustness: this continuous compensation, and dropping ESP/PRT in the cap
# period). Y = max(0, (P_GN - P_RGN) / 0.55) EUR/MWh_el, the same for gas
# and coal plants (Art. 3.1). P_GN = MIBGAS sheet "PGN_RD_10_2022" (2022 and
# 2023 files). P_RGN (cap): 40 EUR/MWh 15 Jun - 31 Dec 2022, 45 in Jan 2023,
# 50 in Feb 2023 (RDL 10/2022: +5 per month after six months); from Mar 2023
# 55 rising to 65 by Dec 2023 (RDL 3/2023). The path from March 2023 is not
# needed exactly: P_GN never exceeded 55 after 26 Feb 2023 (checked below).
# Source of the cap path: user's research (22 Dec 2026); check the BOE text.
pgn <- map_dfr(c(2022, 2023), \(y) read_excel(file.path(dir_mibgas, sprintf("MIBGAS_Data_%d.xlsx", y)),
                                             sheet = "PGN_RD_10_2022")[, 1:2] |>
                                    setNames(c("date", "p_gn"))) |>
  mutate(date = as.Date(date)) |> distinct(date, .keep_all = TRUE) |>
  filter(date >= as.Date("2022-06-15"), date <= as.Date("2023-12-31"))
cap_path <- function(d) case_when(d < as.Date("2023-01-01") ~ 40,
                                  d < as.Date("2023-02-01") ~ 45,
                                  d < as.Date("2023-03-01") ~ 50,
                                  TRUE ~ 55 + (month(d) - 3) * (65 - 55) / 9)
iberian <- calendar |>
  left_join(pgn, by = "date") |>
  mutate(in_force   = date >= as.Date("2022-06-15") & date <= as.Date("2023-12-31"),
         p_rgn      = if_else(in_force, cap_path(date), NA_real_),
         iberian_comp_eur_mwh = if_else(in_force & !is.na(p_gn), pmax(0, (p_gn - p_rgn) / 0.55), 0))
stopifnot(!anyNA(iberian$p_gn[iberian$in_force]),
          max(iberian$date[iberian$iberian_comp_eur_mwh > 0]) == as.Date("2023-02-26"))
cat("
Iberian compensation, monthly mean (EUR/MWh_el):
")
iberian |> filter(in_force) |> group_by(month = floor_date(date, "month")) |>
  summarise(p_gn = round(mean(p_gn), 1), cap = first(p_rgn), comp = round(mean(iberian_comp_eur_mwh), 1)) |>
  print(n = 20)
saveRDS(select(iberian, date, p_gn, p_rgn, iberian_comp_eur_mwh), file.path(dir_processed, "iberian_comp_daily.rds"))
