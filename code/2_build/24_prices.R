################################################################################
# Master's thesis: The Carbon Cost of Gas Dependence
# Script: 2_build/24_prices.R
# Purpose: Daily fuel and carbon prices on a full calendar (2015-2025) for the
#          marginal-cost formula (Liebensteiner & Kimani 2026, Section 3.2).
#
# Decisions (decisions_log.md, 7 Dec 2026):
#   - Series as L&K: ICE Dutch TTF front month (EUR/MWh), API2 CIF ARA front
#     month MTFc1 (USD/t), EUA (EUR/t); daily close, investing.com.
#   - Days without a price (weekends, holidays): last close carried forward,
#     each series on its own; flags *_filled = TRUE on carried days.
#   - USD/EUR: ECB euro reference rate (USD per 1 EUR), same carry-forward.
#     API2 in EUR/t = USD/t / (USD per EUR).
# Added 21 Dec 2026 (decision: include the UK carbon price):
#   - UKA = ICE UK Emissions Allowances front month (UKAc1), GBP/t, daily
#     close, investing.com; trading starts 19 May 2021, so NA before that
#     (no carry-back). The investing.com UKA export has DD/MM/YYYY dates.
#   - GBP/EUR: ECB reference rate (GBP per 1 EUR); UKA EUR/t = GBP/t / (GBP per EUR).
#   - Carbon Price Support (CPS, Great Britain only, not Northern Ireland):
#     legislated GBP/tCO2 "carbon price equivalent", changes on 1 April.
#     HMRC, Environmental Taxes Bulletin historical rates, Table 3 (updated
#     31 Mar 2026; saved as raw_dir/07. Fuel and Carbon Prices/CPS Price.pdf):
#     9.55 from 1 Apr 2014, 18.08 from 1 Apr 2015, 18.00 from 1 Apr 2016
#     (no later change). cps_eur_t = GBP/t / (GBP per EUR), daily ECB rate.
#   - How UKA and CPS enter the marginal cost is set in 25_marginal_costs.R.
# NOT yet here (open decisions): coal heating value (EUR/t -> EUR/MWh_th),
#   gross vs net calorific value of TTF, lignite, marginal costs.
#
# Input:  raw_dir/07. Fuel and Carbon Prices/*.csv (investing.com exports)
#         (UK Emissions Allowances Energy c1 Historical Data UK.csv:
#          downloaded by the user, 21 Dec 2026)
#         raw_dir/07. Fuel and Carbon Prices/ecb/eurofxref-hist.csv
#         (ECB, downloaded 7 Dec 2026 from
#          https://www.ecb.europa.eu/stats/eurofxref/eurofxref-hist.zip)
# Output: data/processed/prices_daily.rds   one row per calendar day
################################################################################

source("code/00_setup.R")

dir_prices <- file.path(raw_dir, "07. Fuel and Carbon Prices")
calendar   <- tibble(date = seq(as.Date("2015-01-01"), as.Date("2025-12-31"), by = "day"))

# investing.com export: "Date","Price",... with MM/DD/YYYY and thousands commas.
read_investing <- function(pattern, name, date_fun = mdy) {
  f <- list.files(dir_prices, pattern = pattern, full.names = TRUE)
  if (length(f) != 1) stop("Expected one file for ", pattern, ", found ", length(f))
  read_csv(f, col_types = cols(.default = "c"), locale = locale(encoding = "UTF-8")) |>
    transmute(date = date_fun(Date), "{name}" := parse_number(Price)) |>
    filter(!is.na(date))
}

ttf  <- read_investing("^ICE Dutch TTF.*\\.csv$", "ttf_eur_mwh")
api2 <- read_investing("^Coal \\(API2\\).*\\.csv$", "api2_usd_t")
eua  <- read_investing("^Carbon Emissions Futures.*\\.csv$", "eua_eur_t")
uka  <- read_investing("^UK Emissions Allowances.*\\.csv$", "uka_gbp_t", date_fun = dmy)

fx <- read_csv(file.path(dir_prices, "ecb", "eurofxref-hist.csv"),
               col_types = cols(.default = "c"), name_repair = "unique_quiet") |>
  transmute(date = as.Date(Date), usd_per_eur = suppressWarnings(as.numeric(USD)),
            gbp_per_eur = suppressWarnings(as.numeric(GBP))) |>
  filter(!is.na(usd_per_eur), !is.na(gbp_per_eur))

# Checks on the raw series --------------------------------------------------------
for (x in list(ttf, api2, eua, uka, fx)) stopifnot(!anyDuplicated(x$date))
# UKA starts with UK ETS secondary trading (19 May 2021); plausible GBP/t range.
stopifnot(min(uka$date) == as.Date("2021-05-19"), max(uka$date) >= as.Date("2025-12-24"),
          all(between(uka$uka_gbp_t, 10, 150)))
raw_cov <- map_dfr(list(ttf = ttf, api2 = api2, eua = eua, fx = fx), \(x)
  x |> filter(date %in% calendar$date) |>
    summarise(first = min(date), last = max(date), n_days = n()), .id = "series")
print(raw_cov)
stopifnot(all(raw_cov$first <= as.Date("2015-01-05")),
          all(raw_cov$last  >= as.Date("2025-12-24")))

# Full calendar, carry last price forward ----------------------------------------
prices <- calendar |>
  left_join(ttf,  by = "date") |>
  left_join(api2, by = "date") |>
  left_join(eua,  by = "date") |>
  left_join(uka,  by = "date") |>
  left_join(fx,   by = "date") |>
  arrange(date) |>
  mutate(across(c(ttf_eur_mwh, api2_usd_t, eua_eur_t, uka_gbp_t, usd_per_eur),
                is.na, .names = "{.col}_filled")) |>
  rename_with(\(n) sub("_(eur_mwh|usd_t|eur_t|gbp_t)_filled$", "_filled", n)) |>
  fill(ttf_eur_mwh, api2_usd_t, eua_eur_t, usd_per_eur, gbp_per_eur, .direction = "down") |>
  # UKA: carried forward only from its first quote on; NA before 19 May 2021.
  mutate(uka_filled = uka_filled & date >= min(uka$date)) |>
  fill(uka_gbp_t, .direction = "down") |>
  mutate(api2_eur_t = api2_usd_t / usd_per_eur,
         uka_eur_t  = uka_gbp_t / gbp_per_eur,
         cps_gbp_t  = case_when(date >= as.Date("2016-04-01") ~ 18.00,
                                date >= as.Date("2015-04-01") ~ 18.08,
                                date >= as.Date("2014-04-01") ~ 9.55),
         cps_eur_t  = cps_gbp_t / gbp_per_eur,
         any_filled = ttf_filled | api2_filled | eua_filled)

# 1 and 2 Jan 2015 can come before the first quote: report, do not invent.
lead_na <- prices |> filter(if_any(c(ttf_eur_mwh, api2_usd_t, eua_eur_t, usd_per_eur), is.na))
if (nrow(lead_na) > 0) message("Days before the first quote (left NA): ",
                               paste(lead_na$date, collapse = ", "))
stopifnot(all(lead_na$date < as.Date("2015-01-06")))

stopifnot(all(is.na(prices$uka_gbp_t) == (prices$date < as.Date("2021-05-19"))))

# Longest carried stretch per series (should be holidays only, <= 4-5 days).
cat("\nLongest run of carried-forward days per series:\n")
prices |>
  select(date, ends_with("_filled"), -any_filled) |>
  pivot_longer(-date, names_to = "series", values_to = "filled") |>
  group_by(series) |>
  mutate(run = with(rle(filled), rep(ifelse(values, lengths, 0L), lengths))) |>
  summarise(share_filled = mean(filled), longest_run = max(run)) |>
  print()

cat("\nAnnual means:\n")
prices |> group_by(year = year(date)) |>
  summarise(across(c(ttf_eur_mwh, api2_eur_t, eua_eur_t, uka_eur_t, cps_eur_t, usd_per_eur, gbp_per_eur), \(x) round(mean(x, na.rm = TRUE), 2))) |>
  print(n = 20)

saveRDS(prices, file.path(dir_processed, "prices_daily.rds"))
message("Saved prices_daily.rds: ", nrow(prices), " days")
