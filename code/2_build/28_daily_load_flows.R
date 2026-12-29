################################################################################
# Master's thesis: The Carbon Cost of Gas Dependence
# Script: 2_build/28_daily_load_flows.R
# Purpose: Daily demand and net imports per country (16 Dec 2026), from the
#          ENTSO-E files of 1_download/17_entsoe_load_flows.py:
#            load/<ISO3>_<YYYY>.csv          actual total load (A65), MW
#            flows_border/<A>_<B>_<YYYY>.csv physical flow from A to B (A11), MW
#          Same conventions as 26_daily_ci.R: the day is the UTC calendar day;
#          energy per time step = MW x step length (15/30/60 min, at most 1 h;
#          last row: the file's most common step); coverage = hours with data.
#
#          Net imports of country c on day d = sum over neighbours n of
#          (flow n -> c) - (flow c -> n), in MWh.
#
#          NOTHING is dropped or imputed here. Incomplete days are kept and
#          flagged; which days enter the estimation is an open decision
#          (coverage rule, see the coverage tables below).
#
# Output: data/processed/daily_load_flows.rds    country x day
#           demand_mwh, load_hours
#           imports_mwh, exports_mwh, net_imports_mwh
#           n_dir_active   directed borders with any data in that year
#           island         CYP: no interconnector, net imports set to 0
#           ci_cons        consumption-based CI (section 4b), with
#           imp_panel_twh, imp_emis_kt, imp_outside_twh, imp_ci_filled_twh
#           n_dir_data     directed borders with any data on that day
#           n_dir_full     directed borders with 24 h on that day
#         data/processed/daily_border_flows.rds  directed border x day (MWh, hours);
#           borders with GBR from NESO interconnector flows (section 3b, 29 Dec 2026)
#         output/tables/checks/load_flows_coverage_year.csv
################################################################################

source("code/00_setup.R")

dir_entsoe_lf <- file.path(raw_dir, "08. ENTSO-E")

# ENTSO-E country codes -> ISO3 (as COUNTRIES in 1_download/14_entsoe_generation.py,
# plus the non-panel neighbours that appear in the border files)
code2iso <- c(AL = "ALB", AT = "AUT", BE = "BEL", BG = "BGR", BA = "BIH",
              CH = "CHE", CY = "CYP", CZ = "CZE", DE = "DEU", DK = "DNK",
              ES = "ESP", EE = "EST", FI = "FIN", FR = "FRA", GB = "GBR",
              GR = "GRC", HR = "HRV", HU = "HUN", IE = "IRL", IT = "ITA",
              LT = "LTU", LU = "LUX", LV = "LVA", MK = "MKD", MT = "MLT",
              ME = "MNE", NL = "NLD", NO = "NOR", PL = "POL", PT = "PRT",
              RO = "ROU", RS = "SRB", SK = "SVK", SI = "SVN", SE = "SWE",
              TR = "TUR", XK = "XKX",
              BY = "BLR", RU = "RUS", UA = "UKR", MD = "MDA", LU = "LUX",
              RUKGD = "RUS_KGD")                 # Kaliningrad (added 16 Dec 2026)

################################################################################
# 1. Read one file and sum to UTC days
################################################################################
read_daily_mwh <- function(f) {
  d <- read_csv(f, col_types = cols(.default = col_double(), time_utc = col_character()),
                progress = FALSE)
  if (nrow(d) < 2) return(NULL)                    # empty marker files (no data)
  names(d) <- c("time_utc", "mw")
  d <- d |>
    mutate(time_utc = as.POSIXct(time_utc, tz = "UTC")) |>
    arrange(time_utc) |>
    distinct(time_utc, .keep_all = TRUE)
  step <- as.numeric(difftime(lead(d$time_utc), d$time_utc, units = "hours"))
  step[is.na(step)] <- as.numeric(names(which.max(table(round(step, 4)))))
  step <- pmin(step, 1)
  d |>
    mutate(date = as.Date(time_utc, tz = "UTC"),
           hours = ifelse(is.na(mw), 0, step),
           mwh = mw * step) |>
    group_by(date) |>
    summarise(hours = sum(hours),
              mwh = if (all(is.na(mwh))) NA_real_ else sum(mwh, na.rm = TRUE),
              .groups = "drop")
}

# A day can appear in two files (year boundary in UTC): keep the row with
# the larger coverage.
keep_best <- function(x, keys) {
  x |> arrange(desc(hours)) |> distinct(across(all_of(keys)), .keep_all = TRUE)
}

################################################################################
# 2. Load -> daily demand
################################################################################
load_files <- list.files(file.path(dir_entsoe_lf, "load"),
                         pattern = "^[A-Z]{3}_\\d{4}\\.csv$", full.names = TRUE)
message(length(load_files), " load files")

daily_load <- map_dfr(load_files, \(f) {
  x <- read_daily_mwh(f)
  if (is.null(x)) return(NULL)
  x |> mutate(iso_3_code = str_sub(basename(f), 1, 3), .before = 1)
}) |>
  keep_best(c("iso_3_code", "date")) |>
  filter(year(date) %in% 2015:2024) |>
  transmute(iso_3_code, date, demand_mwh = mwh, load_hours = hours)

################################################################################
# 3. Flows -> daily flow per directed border
################################################################################
flow_files <- list.files(file.path(dir_entsoe_lf, "flows_border"),
                         pattern = "^[A-Z]+_[A-Z]+_\\d{4}\\.csv$", full.names = TRUE)
message(length(flow_files), " flow files")

border_flows <- map_dfr(flow_files, \(f) {
  x <- read_daily_mwh(f)
  if (is.null(x)) return(NULL)
  p <- str_split_1(str_remove(basename(f), "\\.csv$"), "_")
  x |> mutate(from = code2iso[[p[1]]], to = code2iso[[p[2]]], .before = 1)
}) |>
  keep_best(c("from", "to", "date")) |>
  filter(year(date) %in% 2015:2024) |>
  arrange(from, to, date)

stopifnot(!anyNA(border_flows$from), !anyNA(border_flows$to))

# 3b. GBR borders from NESO (decision 29 Dec 2026) ------------------------------
# All directed borders with GBR are replaced by the interconnector flows in
# NESO's Historic Demand Data (raw_dir/08. ENTSO-E/neso_demand, downloaded by
# 1_download/24_gbr_tur_demand.py): the same source as GBR demand and
# generation (Great Britain), every interconnector, half-hourly. NESO sign:
# positive = import into GB. Links are summed per neighbour and half hour, then
# split into the two directions (as ENTSO-E physical flows per border).
# Moyle (GB - Northern Ireland) counts as a border with IRL (all-island
# market). ENTSO-E GBR flows agreed within ~1-3 TWh/yr (decisions_log 29 Dec).
neso_link <- c(IFA = "FRA", IFA2 = "FRA", ELECLINK = "FRA", BRITNED = "NLD", NEMO = "BEL",
               NSL = "NOR", VIKING = "DNK", MOYLE = "IRL", EAST_WEST = "IRL", GREENLINK = "IRL")
neso_files <- file.path(raw_dir, "08. ENTSO-E", "neso_demand", sprintf("demanddata_%d.csv", 2015:2025))
stopifnot(all(file.exists(neso_files)))
neso_flows <- map_dfr(neso_files, \(f) {
  d <- read_csv(f, show_col_types = FALSE, progress = FALSE, col_types = cols(.default = "c"))
  names(d) <- toupper(names(d))
  # formats differ by year: 2015-01-01, 01-JAN-2015, 01-Jan-23 (two-digit year)
  day <- parse_date_time(d$SETTLEMENT_DATE, orders = c("Ymd", "dmy"))
  yr  <- as.integer(str_extract(basename(f), "[0-9]{4}"))
  stopifnot(!anyNA(day), all(year(day) == yr))
  t0  <- force_tz(as.POSIXct(as.Date(day)), "Europe/London")        # local midnight
  d |>
    mutate(time_utc = with_tz(t0, "UTC") + (as.numeric(SETTLEMENT_PERIOD) - 1) * 1800) |>
    select(time_utc, any_of(paste0(names(neso_link), "_FLOW"))) |>
    pivot_longer(-time_utc, names_to = "link", values_to = "mw") |>
    mutate(mw = as.numeric(mw), neighbour = neso_link[str_remove(link, "_FLOW$")])
})
gbr_borders <- neso_flows |>
  group_by(neighbour, time_utc) |>
  summarise(mw = if (all(is.na(mw))) NA_real_ else sum(mw, na.rm = TRUE), .groups = "drop") |>
  distinct(neighbour, time_utc, .keep_all = TRUE) |>
  mutate(date = as.Date(time_utc, tz = "UTC")) |>
  group_by(neighbour, date) |>
  summarise(hours = 0.5 * sum(!is.na(mw)),
            imp = 0.5 * sum(pmax(mw, 0), na.rm = TRUE),     # neighbour -> GBR
            exp = 0.5 * sum(pmax(-mw, 0), na.rm = TRUE),    # GBR -> neighbour
            .groups = "drop") |>
  filter(year(date) %in% 2015:2024)
gbr_borders <- bind_rows(
  gbr_borders |> transmute(from = neighbour, to = "GBR", date, hours, mwh = imp),
  gbr_borders |> transmute(from = "GBR", to = neighbour, date, hours, mwh = exp))
cat("GBR borders: ENTSO-E vs NESO, net imports into GBR by year (TWh):\n")
bind_rows(entsoe = border_flows |> filter(from == "GBR" | to == "GBR"), neso = gbr_borders, .id = "src") |>
  mutate(sgn = if_else(to == "GBR", 1, -1)) |>
  group_by(src, year = year(date)) |> summarise(net = round(sum(sgn * mwh, na.rm = TRUE) / 1e6, 1), .groups = "drop") |>
  pivot_wider(names_from = src, values_from = net) |> print(n = 20)
border_flows <- border_flows |>
  filter(from != "GBR", to != "GBR") |>
  bind_rows(gbr_borders) |>
  arrange(from, to, date)

# Active directed borders: borders with any data in that year. The download
# list also holds borders that never report (e.g. DE_IT); counting those
# would make every day look incomplete.
active <- border_flows |>
  filter(!is.na(mwh)) |>
  distinct(from, to, year = year(date))
n_active <- bind_rows(active |> transmute(iso_3_code = to,   year),
                      active |> transmute(iso_3_code = from, year)) |>
  count(iso_3_code, year, name = "n_dir_active")

################################################################################
# 4. Country x day: imports, exports, net imports
################################################################################
# each directed border counts once as an import (for `to`) and once as an
# export (for `from`)
flow_long <- bind_rows(
  border_flows |> transmute(iso_3_code = to,   date, dir = "import", mwh, hours),
  border_flows |> transmute(iso_3_code = from, date, dir = "export", mwh, hours)
)

daily_flows <- flow_long |>
  group_by(iso_3_code, date) |>
  summarise(imports_mwh = sum(mwh[dir == "import"], na.rm = TRUE),
            exports_mwh = sum(mwh[dir == "export"], na.rm = TRUE),
            n_dir_data  = sum(!is.na(mwh) & hours > 0),
            n_dir_full  = sum(hours >= 24),
            .groups = "drop") |>
  mutate(net_imports_mwh = imports_mwh - exports_mwh, year = year(date)) |>
  left_join(n_active, by = c("iso_3_code", "year")) |>
  select(-year)

# Only countries of the daily panel
panel_iso <- unique(readRDS(file.path(dir_processed, "daily_ci.rds"))$iso_3_code)

daily_load_flows <- full_join(daily_load, daily_flows, by = c("iso_3_code", "date")) |>
  filter(iso_3_code %in% panel_iso) |>
  # CYP is an island without interconnector: net imports are 0, not missing
  mutate(island = iso_3_code == "CYP",
         across(c(imports_mwh, exports_mwh, net_imports_mwh),
                ~ if_else(island & is.na(.x), 0, .x))) |>
  arrange(iso_3_code, date)

stopifnot(!anyDuplicated(daily_load_flows[c("iso_3_code", "date")]))

################################################################################
# 4b. Consumption-based CI (way 2, decided 11 Dec 2026; built 16 Dec)
################################################################################
#   ci_cons_it = (Emis_it + sum_j M_ji,t * CI_jt) / (Gen_it + sum_j M_ji,t)
#   M_ji,t = physical flow from neighbour j into i (gross imports, MWh);
#   CI_jt  = production-based daily CI of the direct neighbour (no transit
#            tracing; named simplification). Daily, not hourly: imports are
#            valued at the neighbour's daily mean CI.
# PLACEHOLDERS (16 Dec, not decided):
#   - Neighbours outside the daily panel (UKR, BLR, RUS, RUS_KGD, ALB, MDA,
#     MLT) have no daily CI: their imports are left out of numerator and
#     denominator; their share of imports is kept (imp_outside_twh).
#   - Neighbour day without CI (incomplete day): the neighbour's mean CI of
#     the same calendar month (counted in imp_ci_filled_twh).
dci <- readRDS(file.path(dir_processed, "daily_ci.rds")) |>
  select(iso_3_code, date, gen_twh, emis_kt, ci, complete)

ci_neigh <- dci |>
  mutate(ci_use = if_else(complete, ci, NA_real_), ym = floor_date(date, "month")) |>
  group_by(iso_3_code, ym) |>
  mutate(ci_month = sum(emis_kt[complete], na.rm = TRUE) / sum(gen_twh[complete], na.rm = TRUE)) |>
  ungroup() |>
  transmute(from = iso_3_code, date, ci_j = ci_use,
            ci_j_month = ifelse(is.nan(ci_month), NA, ci_month))

imports_valued <- border_flows |>
  filter(to %in% panel_iso, !is.na(mwh)) |>
  left_join(ci_neigh, by = c("from", "date")) |>
  mutate(in_panel = from %in% panel_iso,
         filled   = in_panel & is.na(ci_j) & !is.na(ci_j_month),
         ci_used  = coalesce(ci_j, ci_j_month),
         twh      = mwh / 1e6) |>
  group_by(iso_3_code = to, date) |>
  summarise(imp_panel_twh     = sum(twh[in_panel & !is.na(ci_used)]),
            imp_emis_kt       = sum(twh[in_panel & !is.na(ci_used)] * ci_used[in_panel & !is.na(ci_used)]),
            imp_outside_twh   = sum(twh[!in_panel]),
            imp_ci_filled_twh = sum(twh[filled]),
            imp_no_ci_twh     = sum(twh[in_panel & is.na(ci_used)]),
            .groups = "drop")

ci_cons <- dci |>
  left_join(imports_valued, by = c("iso_3_code", "date")) |>
  mutate(across(starts_with("imp_"), ~ coalesce(.x, 0)),        # no import rows: 0 (e.g. CYP)
         ci_cons = (emis_kt + imp_emis_kt) / (gen_twh + imp_panel_twh),
         ci_cons = if_else(complete, ci_cons, NA_real_)) |>
  select(iso_3_code, date, ci_cons, imp_panel_twh, imp_emis_kt, imp_outside_twh,
         imp_ci_filled_twh, imp_no_ci_twh)

daily_load_flows <- daily_load_flows |>
  full_join(ci_cons, by = c("iso_3_code", "date")) |>
  arrange(iso_3_code, date)
stopifnot(!anyDuplicated(daily_load_flows[c("iso_3_code", "date")]))

################################################################################
# 5. Coverage per country and year (for the coverage decision)
################################################################################
days_in_year <- \(y) as.numeric(as.Date(paste0(y + 1, "-01-01")) - as.Date(paste0(y, "-01-01")))

coverage_year <- daily_load_flows |>
  mutate(year = year(date)) |>
  group_by(iso_3_code, year) |>
  summarise(days_load_full   = sum(load_hours >= 24, na.rm = TRUE),
            days_flows_any   = sum(n_dir_data > 0, na.rm = TRUE),
            days_flows_all   = sum(n_dir_full == n_dir_active, na.rm = TRUE),
            dir_active       = first(na.omit(n_dir_active)),
            dir_full_median  = median(n_dir_full, na.rm = TRUE),
            demand_twh       = sum(demand_mwh, na.rm = TRUE) / 1e6,
            net_imports_twh  = sum(net_imports_mwh, na.rm = TRUE) / 1e6,
            .groups = "drop") |>
  mutate(days = map_dbl(year, days_in_year), .after = year)

print(coverage_year |> filter(days_load_full < days | dir_full_median < dir_active),
      n = Inf, width = Inf)

dir.create(file.path("output", "tables", "checks"), recursive = TRUE, showWarnings = FALSE)
write_csv(coverage_year, file.path("output", "tables", "checks", "load_flows_coverage_year.csv"))

saveRDS(border_flows,     file.path(dir_processed, "daily_border_flows.rds"))
saveRDS(daily_load_flows, file.path(dir_processed, "daily_load_flows.rds"))
