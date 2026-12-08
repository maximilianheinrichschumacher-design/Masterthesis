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
# NOT yet here (open decisions): coal heating value (EUR/t -> EUR/MWh_th),
#   gross vs net calorific value of TTF, lignite, marginal costs.
#
# Input:  raw_dir/07. Fuel and Carbon Prices/*.csv (investing.com exports)
#         raw_dir/07. Fuel and Carbon Prices/ecb/eurofxref-hist.csv
#         (ECB, downloaded 7 Dec 2026 from
#          https://www.ecb.europa.eu/stats/eurofxref/eurofxref-hist.zip)
# Output: data/processed/prices_daily.rds   one row per calendar day
################################################################################

source("code/00_setup.R")

dir_prices <- file.path(raw_dir, "07. Fuel and Carbon Prices")
calendar   <- tibble(date = seq(as.Date("2015-01-01"), as.Date("2025-12-31"), by = "day"))

# investing.com export: "Date","Price",... with MM/DD/YYYY and thousands commas.
read_investing <- function(pattern, name) {
  f <- list.files(dir_prices, pattern = pattern, full.names = TRUE)
  if (length(f) != 1) stop("Expected one file for ", pattern, ", found ", length(f))
  read_csv(f, col_types = cols(.default = "c"), locale = locale(encoding = "UTF-8")) |>
    transmute(date = mdy(Date), "{name}" := parse_number(Price)) |>
    filter(!is.na(date))
}

ttf  <- read_investing("^ICE Dutch TTF.*\\.csv$", "ttf_eur_mwh")
api2 <- read_investing("^Coal \\(API2\\).*\\.csv$", "api2_usd_t")
eua  <- read_investing("^Carbon Emissions Futures.*\\.csv$", "eua_eur_t")

fx <- read_csv(file.path(dir_prices, "ecb", "eurofxref-hist.csv"),
               col_types = cols(.default = "c"), name_repair = "unique_quiet") |>
  transmute(date = as.Date(Date), usd_per_eur = suppressWarnings(as.numeric(USD))) |>
  filter(!is.na(usd_per_eur))

# Checks on the raw series --------------------------------------------------------
for (x in list(ttf, api2, eua, fx)) stopifnot(!anyDuplicated(x$date))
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
  left_join(fx,   by = "date") |>
  arrange(date) |>
  mutate(across(c(ttf_eur_mwh, api2_usd_t, eua_eur_t, usd_per_eur),
                is.na, .names = "{.col}_filled")) |>
  rename_with(\(n) sub("_(eur_mwh|usd_t|eur_t)_filled$", "_filled", n)) |>
  fill(ttf_eur_mwh, api2_usd_t, eua_eur_t, usd_per_eur, .direction = "down") |>
  mutate(api2_eur_t = api2_usd_t / usd_per_eur,
         any_filled = ttf_filled | api2_filled | eua_filled)

# 1 and 2 Jan 2015 can come before the first quote: report, do not invent.
lead_na <- prices |> filter(if_any(c(ttf_eur_mwh, api2_usd_t, eua_eur_t, usd_per_eur), is.na))
if (nrow(lead_na) > 0) message("Days before the first quote (left NA): ",
                               paste(lead_na$date, collapse = ", "))
stopifnot(all(lead_na$date < as.Date("2015-01-06")))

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
  summarise(across(c(ttf_eur_mwh, api2_eur_t, eua_eur_t, usd_per_eur), \(x) round(mean(x, na.rm = TRUE), 2))) |>
  print(n = 20)

saveRDS(prices, file.path(dir_processed, "prices_daily.rds"))
message("Saved prices_daily.rds: ", nrow(prices), " days")
