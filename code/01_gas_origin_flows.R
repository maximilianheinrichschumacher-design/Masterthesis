################################################################################
# Master's thesis: Russian gas exposure and carbon intensity of electricity
# Script: 01_gas_origin_flows.R
# Purpose: Russian share of gas supply from PHYSICAL cross-border flows
#          (IEA Gas Trade Flows), as an alternative to Eurostat nrg_ind_idogas.
#          Computed per year (exposure), per month (descriptive series over
#          the whole panel) and per window of months (alternative exposure
#          horizons, robustness).
#
# Why: Eurostat's indicator uses declared import origins and looks through
#   only one transit country. Imports declared "not specified" count as
#   non-Russian. Austria declares all imports as not specified (share = 0),
#   Germany 48% (2019), and Slovenia, which imports 88% "from Austria", gets
#   only its 12% direct Russian imports. See Data Cleaning Log, Step 4.
#
# Method: Eurostat's own logic (methodology note of 29 Sep 2022), but with
#   physical flows and solved for the whole network at once instead of one
#   transit step:
#   - Imports into country c mix; exports leave from the import mix;
#     domestic production stays in the country (as in Eurostat's formula).
#     If exports exceed imports, the excess is domestic gas.
#   - Russian share of imports:
#       s_c = ( F_RU->c + sum_j F_j->c * r_j * s_j ) / I_c
#     with I_c = gross imports of c and r_j = min(I_j, E_j) / E_j the part of
#     j's exports that is re-exported import gas.
#     In matrix form: s = (I - A)^-1 b.
#   - Russian share of supply (the exposé's definition of RU_i):
#       sigma_c = s_c * (I_c - E_c) / (I_c - E_c + PROD_c),  0 if I_c <= E_c
#   - Storage (decision 23 Nov 2026, Data Cleaning Log Step 14): withdrawals
#     W_c join imports in a pool of foreign gas F_c = I_c + W_c; exports
#     leave from that pool (r_j = min(F_j, E_j) / E_j); production stays in
#     the country. Injections take the mix of the gas left after exports, so
#     they do not change the supply share:
#       sigma_c = s^F_c * (F_c - E_c) / (F_c - E_c + PROD_c),  0 if F_c <= E_c
#     Withdrawn gas carries the Russian share of the country's injections in
#     the previous 12 months (section 5.1, solved month by month). Without
#     storage this is exactly the formula above.
#   Gas entering from Russia or Belarus counts as Russian; Ukraine is a node
#   (see russian_sources below). Russian LNG is split off each country's LNG
#   inflow with Eurostat's Russian share of LNG imports (section 2b). Other
#   LNG, Norway, North Africa, Iran, Azerbaijan count as non-Russian.
#   The same solver is used for any period: flows and production are summed
#   over the period's months first, then the network is solved once.
#
# Main measure: the SUPPLY share sigma_c. Gas that is only re-exported
#   (transit) and the country's own production are both accounted for.
#
# Comparison with Eurostat (section 5): the published nrg_ind_idogas
#   values are the Russian share of IMPORTS (declared, excl. transit), not
#   the supply share of Eurostat's documented formula. Replicated from
#   Eurostat data for 2017-2019: mean gap to the published values 0.8 pp
#   for the import version, 7.7 pp for the supply formula. Section 5
#   therefore recomputes Eurostat's supply formula from Eurostat data, so
#   that flows and declared origins are compared on the same concept.
#   No monthly Eurostat version: the monthly partner data are incomplete.
#
# Caveats:
#   - Russian LNG uses annual Eurostat shares of LNG imports (declared
#     origin), applied to every month of the year.
#   - Storage (Eurostat nrg_cb_gasm STK_CHG_MG, positive = injection) is
#     included since 23 Nov 2026. Before, winter months with withdrawals
#     made AUT and SVK net exporters (share 0, e.g. Jan 2017) and their
#     stored Russian gas reached neighbours as non-Russian. Storage data are
#     missing for CHE, BIH, UKR outside 2020-2022, GBR after Oct 2020, SRB
#     before 2017 and MDA before 2020: treated as no storage. Withdrawals
#     without injections in the previous 12 months carry the country's
#     current mix.
#   - Imports mix completely within a country (decision 12 Nov 2026, Data
#     Cleaning Log Step 9), except three corridors treated route-specifically
#     since 19 Nov 2026 (Kaliningrad transit, TurkStream to Bulgaria, Kipi to
#     Greece; section 2b, Step 13).
#   - Missing IEA months (mainly from 2019: Russia -> Ukraine, Norway /
#     Belgium / Germany -> Netherlands, Ukraine / Serbia -> Hungary) are
#     filled with ENTSOG physical flows (01a_entsog_flows.R), otherwise
#     imputed (section 2). entsog_share, imputed_share and n_gaps (point-
#     months still set to 0) are reported per country and period.
#
# Input:  IEA Gas Trade Flows, Export_GTF_IEA_202608.xlsx (raw_dir)
#         Eurostat nrg_cb_gas / nrg_cb_gasm, indigenous production (IPRD)
#         Eurostat nrg_ti_gas, nrg_te_gas for the Eurostat formula
#         ENTSOG physical flows for IEA gaps (entsog_monthly.rds, 01a)
# Output: data/processed/gas_origin_flows.rds          (country x year, 2015-2021)
#         data/processed/gas_origin_flows_monthly.rds  (country x month, 2010-)
#         data/processed/gas_origin_eurostat.rds       (Eurostat formula, annual)
#         data/processed/gas_origin_windows.rds        (flows, per exposure window)
#         data/processed/gas_origin_comparison.rds     (flows vs Eurostat)
#         data/processed/gtf_point_sources.rds         (point x month, source of each value)
################################################################################

source("code/00_setup.R")
library(readxl)

path_gtf    <- file.path(raw_dir, "02. Gas Imports", "Export_GTF_IEA_202608.xlsx")
flow_years  <- 2015:2021            # years for which annual shares are computed (2021: windows)
month_start <- as.Date("2010-01-01")  # first month of the monthly series (panel start)

# Origins counted as Russian gas:
#   Russia.
#   Belarus: not in the flow data as a receiving country; before 2022 it
#     imported practically all its gas from Russia and produced almost none,
#     and its Yamal-Europe section was owned by Gazprom. Its exports to
#     Poland and Lithuania are therefore Russian gas.
# Ukraine is NOT assumed Russian: it is modelled as a normal node. Its
# exports then carry the mix of its imports (Russia plus reverse flows from
# Slovakia, Hungary, Poland), which the data put at about 99% (2017-2019).
russian_sources <- c("Russia", "Belarus", "Russian LNG")   # Russian LNG: section 2b

# GTF country names that are not standard for countrycode
gtf_names <- c("Republic of Türkiye" = "TUR", "Slovak Republic" = "SVK",
               "Czech Republic" = "CZE", "Moldova, Republic" = "MDA",
               "Isle Of Man" = "IMN", "Iran, Islamic Republic" = "IRN")


################################################################################
# 1. Read IEA Gas Trade Flows (monthly, mcm, one row per point x direction)
################################################################################

gtf <- read_excel(path_gtf, sheet = "GTF_data", col_types = "text")
names(gtf)[1:4] <- c("point", "exit", "entry", "maxflow")

# All months are kept: the imputation (section 2) looks two years back
gtf_long <- gtf |>
  select(-maxflow) |>
  pivot_longer(-c(point, exit, entry), names_to = "month_lbl",
               values_to = "raw") |>
  mutate(date  = my(month_lbl),
         year  = year(date),
         month = month(date),
         mcm   = suppressWarnings(as.numeric(raw)))   # "N/A" -> NA

gtf_last_month <- max(gtf_long$date)


################################################################################
# 2. Fill missing months: ENTSOG first, then imputation
################################################################################
# Order of sources for a point x month:
#   1. IEA value
#   2. ENTSOG physical flow (01a_entsog_flows.R) for the mapped points.
#      GWh are converted to mcm with a factor calibrated per series on the
#      months where both sources have values (sum IEA / sum ENTSOG). Series
#      with fewer than 6 overlapping months use the median factor of the
#      calibrated series.
#   3. Imputation: mean of the same calendar month in the two previous years
#      for that point (only years with data). Using earlier years only avoids
#      filling months before a point existed with later flows (e.g.
#      TurkStream from 2020).
#   4. 0. If the point carried gas before, the month is counted as an
#      unfilled gap (gap_mcm_before, reported per country and month).

entsog_monthly <- readRDS(file.path(dir_processed, "entsog_monthly.rds"))

gtf_long <- gtf_long |>
  left_join(entsog_monthly, by = c("point", "exit", "entry", "date"))

entsog_factors <- gtf_long |>
  filter(!is.na(entsog_gwh)) |>
  group_by(point, exit, entry) |>
  summarise(n_overlap = sum(!is.na(mcm) & mcm > 0 & entsog_gwh > 0),
            factor    = sum(mcm[!is.na(mcm) & entsog_gwh > 0], na.rm = TRUE) /
                        sum(entsog_gwh[!is.na(mcm) & entsog_gwh > 0]),
            .groups = "drop") |>
  mutate(calibrated = n_overlap >= 6)
fallback_factor <- median(entsog_factors$factor[entsog_factors$calibrated])
entsog_factors  <- entsog_factors |>
  mutate(factor = ifelse(calibrated, factor, fallback_factor))

gtf_long <- gtf_long |>
  left_join(entsog_factors |> select(point, exit, entry, factor),
            by = c("point", "exit", "entry")) |>
  mutate(mcm_entsog = ifelse(is.na(mcm) & !is.na(entsog_gwh),
                             entsog_gwh * factor, NA_real_)) |>
  group_by(point, exit, entry, month) |>
  arrange(year, .by_group = TRUE) |>
  mutate(prev_mean = map_dbl(year, \(y) {
           v <- coalesce(mcm, mcm_entsog)[year %in% c(y - 1, y - 2)]
           if (all(is.na(v))) NA_real_ else mean(v, na.rm = TRUE)
         })) |>
  group_by(point, exit, entry) |>
  arrange(date, .by_group = TRUE) |>
  mutate(had_flow_before = lag(cumsum(coalesce(mcm, mcm_entsog, 0) > 0) > 0,
                               default = FALSE)) |>
  ungroup() |>
  mutate(source = case_when(!is.na(mcm)        ~ "iea",
                            !is.na(mcm_entsog) ~ "entsog",
                            !is.na(prev_mean) & prev_mean > 0 ~ "imputed",
                            TRUE               ~ "zero"),
         mcm_filled = case_when(source == "iea"     ~ mcm,
                                source == "entsog"  ~ mcm_entsog,
                                source == "imputed" ~ prev_mean,
                                TRUE                ~ 0),
         imputed = source == "imputed",
         gap     = source == "zero" & had_flow_before)

# ---- 2a. Trans-Balkan transit gaps at Isaccea (23 Nov 2026, Step 14) ------
# Before TurkStream (Jan 2020) Russian gas for Bulgaria, Greece, North
# Macedonia and Turkiye entered Romania at Isaccea (from Ukraine) and left at
# Negru Voda (to Bulgaria), the two ends of the same transit line. The IEA
# file records Isaccea as 0 (not N/A, so step 3 above does not fill it) in
# single months (2017-07, 2017-10, 2018-05, 2018-06, 2019-11) while Negru
# Voda carries 700-1,500 mcm. Romania's exports then counted as domestic
# gas and the Russian share of BGR, GRC, MKD fell to 0 in those months.
# Fill: Negru Voda x median ratio Isaccea / Negru Voda (months both > 100).
tb <- inner_join(
  gtf_long |> filter(point == "Isaccea", exit == "Ukraine", entry == "Romania") |>
    select(date, isaccea = mcm_filled),
  gtf_long |> filter(point == "Negru Voda", exit == "Romania", entry == "Bulgaria") |>
    select(date, negru = mcm_filled),
  by = "date") |>
  filter(date < as.Date("2020-01-01"))
tb_ratio <- with(tb |> filter(isaccea > 100, negru > 100), median(isaccea / negru))
tb_fill  <- tb |> filter(negru > 100, isaccea < 0.1 * negru) |>
  transmute(date, tb_fill = negru * tb_ratio)
cat("\nIsaccea months filled from Negru Voda (ratio", round(tb_ratio, 3), "):\n")
print(tb |> semi_join(tb_fill, by = "date"))

gtf_long <- gtf_long |>
  left_join(tb_fill, by = "date") |>
  mutate(tb_hit     = point == "Isaccea" & exit == "Ukraine" & entry == "Romania" &
                      !is.na(tb_fill),
         mcm_filled = ifelse(tb_hit, tb_fill, mcm_filled),
         source     = ifelse(tb_hit, "isaccea", source),   # counts as imputed below
         imputed    = imputed | tb_hit,
         gap        = gap & !tb_hit) |>
  select(-tb_fill, -tb_hit)

# Point x month table with the source of every value (3 Dec 2026), for the
# data-coverage table in the thesis (03f_flow_coverage.R). Values before the
# route adjustments of section 2b; nothing below depends on this file.
#   source: "iea" reported, "entsog" ENTSOG fill, "imputed" same calendar
#   month of the two previous years, "isaccea" Negru Voda x ratio, "zero"
#   no value (gap = TRUE if the point carried gas before)
saveRDS(gtf_long |>
          filter(date >= month_start) |>
          select(point, exit, entry, date, year, month, mcm_iea = mcm,
                 entsog_gwh, mcm_filled, source, imputed, gap) |>
          mutate(entsog_factor_median = fallback_factor, isaccea_ratio = tb_ratio),
        file.path(dir_processed, "gtf_point_sources.rds"))

# Monthly flows per country pair (basis for all periods)
flows_m <- gtf_long |>
  filter(date >= month_start) |>
  group_by(date, year, exit, entry) |>
  summarise(mcm         = sum(mcm_filled),
            mcm_imputed = sum(mcm_filled[imputed]),
            mcm_entsog  = sum(mcm_filled[source == "entsog"]),
            n_gaps      = sum(gap),
            .groups = "drop") |>
  filter(mcm > 0 | n_gaps > 0)


################################################################################
# 2b. Route-specific adjustments (decision 19 Nov 2026, Data Cleaning Log
#     Step 13; replaces full mixing for three corridors and adds Russian LNG)
################################################################################
# route_adjust = FALSE reproduces the full-mixing version of 12 Nov 2026.
#
#   1. Kaliningrad transit: Belarus -> Lithuania (Kotlovka) and Lithuania ->
#      Russia (Sakiai) carry the same ~2.4 bcm/year to Kaliningrad. The
#      matching volume min(in, out) is removed from both flows, so the transit
#      no longer enters Lithuania's supply (before: 74% Russian in 2017-2019
#      vs 51% Eurostat; 51-62% in 2023 although LTU stopped Russian imports
#      in April 2022).
#   2. TurkStream (from Jan 2020): the European string lands in Turkiye
#      (Kiyikoy) and continues to Bulgaria (Malkoclar/Strandzha 2). Its gas
#      is Russian; with full mixing it got Turkiye's mix (Russia, Iran,
#      Azerbaijan, LNG). Turkiye -> Bulgaria is relabelled Russia -> Bulgaria
#      and the same volume is taken off Russia -> Turkiye.
#   3. TANAP/TAP and ITGI (Kipi): Turkiye -> Greece carries Azerbaijani gas
#      (Shah Deniz). Relabelled Azerbaijan -> Greece; the same volume is
#      taken off Georgia -> Turkiye (the Shah Deniz entry).
#   4. Russian LNG (Yamal LNG, from Dec 2017): GTF records LNG without origin.
#      Each country's LNG inflow is split by the Russian share of its LNG
#      imports (Eurostat nrg_ti_gas, siec G3200, partner RU / TOTAL, annual).
#      Missing years are carried forward within a country; no data -> 0;
#      before 2015 -> 0. GBR (no Eurostat data after 2019): 2020-2022 carry
#      the 2019 value, 0 from 2023 (UK ban on Russian LNG imports).

route_adjust <- TRUE

to_iso3_gtf <- function(x) countrycode(x, "country.name", "iso3c",
                                       custom_match = gtf_names, warn = FALSE)

lng_ru <- get_eurostat_frozen("nrg_ti_gas",
                              filters = list(siec = "G3200", partner = c("RU", "TOTAL"),
                                             unit = "MIO_M3", time = 2015:2025),
                              type = "code", time_format = "num") |>
  select(geo, partner, time, values) |>
  pivot_wider(names_from = partner, values_from = values) |>
  transmute(iso3 = countrycode(geo, "eurostat", "iso3c", warn = FALSE),
            year = time,
            ru_lng_share = ifelse(TOTAL > 0, coalesce(RU, 0) / TOTAL, NA_real_)) |>
  filter(!is.na(iso3))

lng_ru_grid <- expand_grid(iso3 = unique(lng_ru$iso3),
                           year = year(month_start):year(gtf_last_month)) |>
  left_join(lng_ru, by = c("iso3", "year")) |>
  group_by(iso3) |>
  arrange(year, .by_group = TRUE) |>
  mutate(ru_lng_share = ifelse(year < 2015, 0, ru_lng_share),
         ru_lng_share = ifelse(iso3 == "GBR" & year >= 2023, 0, ru_lng_share)) |>
  tidyr::fill(ru_lng_share, .direction = "down") |>
  ungroup() |>
  mutate(ru_lng_share = coalesce(ru_lng_share, 0))

# Helpers on flows_m (one row per date x exit x entry)
flow_of <- function(f, ex, en, from = month_start) {
  f |> filter(exit == ex, entry == en, date >= from) |> select(date, amt = mcm)
}
reduce_flow <- function(f, ex, en, amt) {
  f |>
    left_join(amt, by = "date") |>
    mutate(new = ifelse(exit == ex & entry == en & !is.na(amt), pmax(0, mcm - amt), mcm),
           mcm_imputed = pmin(mcm_imputed, new),
           mcm_entsog  = pmin(mcm_entsog, new),
           mcm = new) |>
    select(-new, -amt)
}
relabel_exit <- function(f, ex, en, new_exit, from = month_start) {
  f |> mutate(exit = ifelse(exit == ex & entry == en & date >= from, new_exit, exit))
}

adjust_routes <- function(f) {
  tur <- "Republic of Türkiye"
  # 1. Kaliningrad
  k <- inner_join(flow_of(f, "Belarus", "Lithuania"), flow_of(f, "Lithuania", "Russia"),
                  by = "date") |>
    transmute(date, amt = pmin(amt.x, amt.y))
  f <- f |> reduce_flow("Belarus", "Lithuania", k) |> reduce_flow("Lithuania", "Russia", k)
  # 2. TurkStream
  ts_from <- as.Date("2020-01-01")
  t <- flow_of(f, tur, "Bulgaria", ts_from)
  f <- f |> reduce_flow("Russia", tur, t) |> relabel_exit(tur, "Bulgaria", "Russia", ts_from)
  # 3. Kipi
  g <- flow_of(f, tur, "Greece")
  f <- f |> reduce_flow("Georgia", tur, g) |> relabel_exit(tur, "Greece", "Azerbaijan")
  # 4. Russian LNG
  lng <- f |> filter(exit == "Liquefied Natural Gas") |>
    mutate(iso3 = to_iso3_gtf(entry)) |>
    left_join(lng_ru_grid, by = c("iso3", "year")) |>
    mutate(ru_lng_share = coalesce(ru_lng_share, 0))
  lng_ru_rows <- lng |>
    mutate(exit = "Russian LNG",
           across(c(mcm, mcm_imputed, mcm_entsog), ~ .x * ru_lng_share),
           n_gaps = 0L) |>
    filter(mcm > 0)
  lng_rest <- lng |>
    mutate(across(c(mcm, mcm_imputed, mcm_entsog), ~ .x * (1 - ru_lng_share)))
  bind_rows(f |> filter(exit != "Liquefied Natural Gas"),
            lng_rest |> select(-iso3, -ru_lng_share),
            lng_ru_rows |> select(-iso3, -ru_lng_share)) |>
    group_by(date, year, exit, entry) |>
    summarise(across(c(mcm, mcm_imputed, mcm_entsog, n_gaps), sum), .groups = "drop")
}

flows_m_mixing <- flows_m
if (route_adjust) flows_m <- adjust_routes(flows_m)


################################################################################
# 3. Domestic production (Eurostat, million m3)
################################################################################

# Annual (nrg_cb_gas), used for the annual shares
production <- get_eurostat_frozen("nrg_cb_gas",
                           filters = list(nrg_bal = "IPRD", siec = "G3000",
                                          unit = "MIO_M3", time = flow_years),
                           type = "code", time_format = "num") |>
  transmute(iso3 = countrycode(geo, "eurostat", "iso3c", warn = FALSE),
            year = time, prod_mcm = values) |>
  filter(!is.na(iso3))

# Monthly (nrg_cb_gasm), used for monthly values and windows
production_m <- get_eurostat_frozen("nrg_cb_gasm",
                             filters = list(nrg_bal = "IPRD", siec = "G3000",
                                            unit = "MIO_M3"),
                             type = "code", time_format = "date") |>
  transmute(iso3 = countrycode(geo, "eurostat", "iso3c", warn = FALSE),
            date = time, prod_mcm = values) |>
  filter(!is.na(iso3), date >= month_start)

# Empty monthly production values (rows exist, value missing) made the
# supply share NA, e.g. LTU from May 2023, POL from Oct 2023, GBR from
# Nov 2020, EE / LV / FI / PT / SE in single years (checked 19 Nov 2026):
#   1. Non-producers (every reported value since 2015 is 0): missing -> 0
#   2. Producers: same calendar month of the latest earlier year with a
#      value (POL, GBR, SRB, ESP); prod_filled flags these months
production_m <- production_m |>
  complete(iso3, date = seq(month_start, max(date), by = "month")) |>
  group_by(iso3) |>
  mutate(non_producer = all(prod_mcm[date >= as.Date("2015-01-01")] == 0, na.rm = TRUE)) |>
  group_by(iso3, m = month(date)) |>
  arrange(date, .by_group = TRUE) |>
  mutate(prod_filled = is.na(prod_mcm),
         prod_mcm = case_when(!is.na(prod_mcm) ~ prod_mcm,
                              non_producer     ~ 0,
                              TRUE             ~ NA_real_)) |>
  tidyr::fill(prod_mcm, .direction = "down") |>
  ungroup() |>
  mutate(prod_filled = prod_filled & !non_producer & !is.na(prod_mcm)) |>
  select(iso3, date, prod_mcm, prod_filled)
cat("Monthly production filled from earlier years (producers):\n")
print(production_m |> filter(prod_filled) |> count(iso3))

# ---- 3b. Storage (Eurostat nrg_cb_gasm, million m3; 23 Nov 2026, Step 14) ---
# STK_CHG_MG = stock change of main storage, positive = injection: checked
# against IC_OBS = IPRD + IMP - EXP - STK_CHG_MG (AUT Jan 2017: 1,572 vs
# 1,574 mcm). IC_OBS (observed inland consumption) is kept for check 8.7.
# Missing values = no storage.
storage_m <- get_eurostat_frozen("nrg_cb_gasm",
                          filters = list(nrg_bal = c("STK_CHG_MG", "IC_OBS", "IMP",
                                                     "EXP", "IPRD"),
                                         siec = "G3000", unit = "MIO_M3"),
                          type = "code", time_format = "date") |>
  filter(nrg_bal %in% c("STK_CHG_MG", "IC_OBS")) |>
  transmute(iso3 = countrycode(geo, "eurostat", "iso3c", warn = FALSE),
            date = time, nrg_bal, values) |>
  filter(!is.na(iso3), date >= month_start) |>
  pivot_wider(names_from = nrg_bal, values_from = values) |>
  transmute(iso3, date, stk_mcm = coalesce(STK_CHG_MG, 0), ic_obs_mcm = IC_OBS)


################################################################################
# 4. Network solver
################################################################################
# Nodes = countries receiving gas in the data, except the Russian sources
# and pure transit / producer origins outside Europe. Everything that is not
# a node is a source: Russian (russian_sources) or non-Russian. A node
# without flows in a period is inert, so one node set serves all periods.

non_nodes <- c(russian_sources, "Liquefied Natural Gas", "Norway", "Algeria",
               "Isle Of Man", "Liechtenstein",                # tiny sinks
               "Libya", "Tunisia", "Morocco", "Iran, Islamic Republic",
               "Georgia", "Azerbaijan", "Albania", "Not Elsewhere Specified",
               "Syrian Arab Republic")
nodes <- sort(setdiff(unique(flows_m$entry), non_nodes))

to_iso3 <- function(x) countrycode(x, "country.name", "iso3c",
                                   custom_match = gtf_names, warn = FALSE)

# f:    flows summed over the period (exit, entry, mcm, mcm_imputed), all
#       destinations (exports to non-nodes count as exports)
# prod: production summed over the period (iso3, prod_mcm)
# prod_reporters: countries that report production to Eurostat. A reporter
#       with a missing value gets NA as supply share (not 0 production);
#       non-reporters (CHE, BIH, SRB, ...) are treated as producing 0.
# stor: storage over the period (iso3, wd_mcm, inj_mcm, pool_share), NULL =
#       no storage. pool_share = Russian share of the withdrawn gas; NA =
#       no injection history, the withdrawal then carries the country's own
#       foreign-gas mix (solved jointly).
solve_network <- function(f, prod, prod_reporters, stor = NULL) {
  if (is.null(stor)) stor <- tibble(iso3 = character(), wd_mcm = numeric(),
                                    inj_mcm = numeric(), pool_share = numeric())
  tab <- tibble(entry = nodes, iso3 = to_iso3(nodes)) |>
    left_join(prod, by = "iso3") |>
    mutate(prod_missing = is.na(prod_mcm) & iso3 %in% prod_reporters,
           prod_mcm = coalesce(prod_mcm, 0)) |>
    left_join(stor |> select(iso3, wd_mcm, inj_mcm, pool_share), by = "iso3") |>
    mutate(wd_mcm = coalesce(wd_mcm, 0), inj_mcm = coalesce(inj_mcm, 0))

  inflow <- f |> filter(entry %in% nodes) |> group_by(entry) |>
    summarise(import_mcm  = sum(mcm),
              ru_direct   = sum(mcm[exit %in% russian_sources]),
              imputed_mcm = sum(mcm_imputed),
              entsog_mcm  = sum(mcm_entsog),
              n_gaps      = sum(n_gaps), .groups = "drop")

  # Gross exports to any destination (incl. Ukraine, LNG re-exports)
  outflow <- f |> filter(exit %in% nodes) |>
    group_by(entry = exit) |>
    summarise(export_mcm = sum(mcm), .groups = "drop")

  tab <- tab |>
    left_join(inflow,  by = "entry") |>
    left_join(outflow, by = "entry") |>
    mutate(across(c(import_mcm, ru_direct, imputed_mcm, entsog_mcm, n_gaps,
                    export_mcm),
                  ~ coalesce(.x, 0)),
           foreign_mcm = import_mcm + wd_mcm,    # imports + storage withdrawals
           # part of exports that is foreign gas (injections do not draw
           # foreign gas first: they take the mix of the gas left in the
           # country, see ru_inj_mcm below)
           reexport_ratio = ifelse(export_mcm > 0,
                                   pmin(foreign_mcm, export_mcm) / export_mcm, 0),
           # withdrawal without injection history carries the own mix; with
           # no imports either, that mix is undefined -> non-Russian
           own_mix = wd_mcm > 0 & is.na(pool_share) & import_mcm > 0,
           pool_in = case_when(wd_mcm == 0 | own_mix ~ 0,
                               TRUE ~ coalesce(pool_share, 0)))

  n   <- length(nodes)
  idx <- match(nodes, tab$entry)
  F_c <- tab$foreign_mcm[idx]
  W_c <- tab$wd_mcm[idx]
  r_j <- tab$reexport_ratio[idx]

  A <- matrix(0, n, n, dimnames = list(nodes, nodes))
  node_flows <- f |> filter(entry %in% nodes, exit %in% nodes)
  for (k in seq_len(nrow(node_flows))) {
    A[node_flows$entry[k], node_flows$exit[k]] <-
      A[node_flows$entry[k], node_flows$exit[k]] + node_flows$mcm[k]
  }
  A  <- sweep(A, 2, r_j, `*`)          # only re-exported foreign gas carries s_j
  diag(A) <- diag(A) + ifelse(tab$own_mix[idx], W_c, 0)
  ok <- F_c > 0
  A[ok, ] <- A[ok, ] / F_c[ok]
  b <- ifelse(ok, (tab$ru_direct[idx] + tab$pool_in[idx] * W_c) / F_c, 0)
  s <- solve(diag(n) - A, b)           # Russian share of the foreign-gas pool

  tab |>
    mutate(s_for      = s[match(entry, nodes)],
           pool_eff   = ifelse(own_mix, s_for, pool_in),
           net_foreign = foreign_mcm - export_mcm,
           # imports only: pool minus the Russian gas from storage
           s_imp = ifelse(import_mcm > 0,
                          pmax(0, s_for * foreign_mcm - pool_eff * wd_mcm) / import_mcm,
                          NA_real_),
           ru_share_imports_flow = pmin(1, s_imp),
           ru_share_supply_flow  = case_when(
             foreign_mcm == 0 ~ NA_real_,
             net_foreign <= 0 ~ 0,                      # net exporter
             prod_missing     ~ NA_real_,               # production unknown
             TRUE ~ s_for * net_foreign / (net_foreign + prod_mcm)),
           # injections carry the mix of the gas left after exports (foreign
           # rest + production) = the supply mix; consumption keeps that mix
           ru_inj_mcm = inj_mcm * case_when(
             net_foreign <= 0 ~ 0,
             TRUE ~ s_for * net_foreign / (net_foreign + prod_mcm)),
           imputed_share = ifelse(import_mcm > 0, imputed_mcm / import_mcm, NA),
           entsog_share  = ifelse(import_mcm > 0, entsog_mcm / import_mcm, NA)) |>
    transmute(country = entry, iso3,
              ru_share_imports_flow, ru_share_supply_flow,
              ru_direct_mcm = ru_direct, import_mcm, export_mcm, prod_mcm,
              wd_mcm, inj_mcm, ru_inj_mcm, pool_share = ifelse(wd_mcm > 0, pool_eff, NA),
              imputed_share, entsog_share,
              n_gaps,   # incoming point-months without data set to 0
              # Russian share of the gas this node exports (pipeline map)
              ru_share_exports = s_for * reexport_ratio)
}

# Storage over a set of months: net stock change (withdrawal or injection)
# and the Russian share of withdrawn gas = withdrawal-weighted monthly pool
# shares (pool_m from section 5.1). Defined after 5.1 has run.
stor_window <- function(dates) {
  storage_m |> filter(date %in% dates) |>
    group_by(iso3) |>
    summarise(net = sum(stk_mcm), .groups = "drop") |>
    left_join(pool_m |> filter(date %in% dates, wd_mcm > 0, !is.na(pool_share)) |>
                group_by(iso3) |>
                summarise(pool_share = sum(pool_share * wd_mcm) / sum(wd_mcm),
                          .groups = "drop"),
              by = "iso3") |>
    transmute(iso3, wd_mcm = pmax(-net, 0), inj_mcm = pmax(net, 0), pool_share)
}

# Sum monthly flows and production over a set of months, then solve
solve_months <- function(dates, stor = stor_window(dates)) {
  f <- flows_m |> filter(date %in% dates) |>
    group_by(exit, entry) |>
    summarise(mcm = sum(mcm), mcm_imputed = sum(mcm_imputed),
              mcm_entsog = sum(mcm_entsog), n_gaps = sum(n_gaps), .groups = "drop")
  # production must be reported for every month of the window
  prod <- production_m |> filter(date %in% dates) |>
    group_by(iso3) |>
    summarise(prod_mcm = if (n() == length(dates)) sum(prod_mcm) else NA_real_,
              .groups = "drop")
  solve_network(f, prod, unique(production_m$iso3), stor)
}


################################################################################
# 5. Shares per year, per month and per exposure window
################################################################################

# ---- 5.1 Monthly, solved in order (storage pools) ------------------------------
# Month t: withdrawn gas carries the Russian share of the country's
# injections in months t-12 to t-1 (injection-weighted). Winter withdrawals
# thus carry the mix of the preceding summer (2022/23: gas injected in
# summer 2022). Months are solved one after another.
pool_months <- 12
flow_months <- seq(month_start, gtf_last_month, by = "month")
inj_hist <- tibble(iso3 = character(), date = as.Date(character()),
                   inj_mcm = numeric(), ru_inj_mcm = numeric())
res <- vector("list", length(flow_months))
for (i in seq_along(flow_months)) {
  d <- flow_months[i]
  hist <- inj_hist |>
    filter(date >= d %m-% months(pool_months), date < d) |>
    group_by(iso3) |>
    summarise(pool_share = sum(ru_inj_mcm) / sum(inj_mcm), .groups = "drop")
  stor_d <- storage_m |> filter(date == d) |>
    transmute(iso3, wd_mcm = pmax(-stk_mcm, 0), inj_mcm = pmax(stk_mcm, 0)) |>
    left_join(hist, by = "iso3")
  out <- solve_months(d, stor_d)
  res[[i]] <- out |> mutate(date = d, .after = iso3)
  inj_hist <- bind_rows(inj_hist,
                        out |> filter(!is.na(iso3), inj_mcm > 0) |>
                          transmute(iso3, date = d, inj_mcm, ru_inj_mcm))
}
gas_origin_flows_monthly <- bind_rows(res) |> arrange(country, date)
pool_m <- gas_origin_flows_monthly |> select(iso3, date, wd_mcm, pool_share)

# Flows per country pair and month with their Russian content, for the
# pipeline maps (03d_pipeline_flow_maps.R). Russian sources and Russian LNG carry
# 1, other non-nodes (Norway, Algeria, other LNG, Azerbaijan, ...) 0, nodes
# the Russian share of what they export in that month. After the route
# adjustments (2b): TurkStream to BGR appears as Russia -> Bulgaria, Kipi as
# Azerbaijan -> Greece.
gas_pair_flows_monthly <- flows_m |>
  filter(date %in% flow_months) |>
  select(date, year, exit, entry, mcm, mcm_imputed) |>
  left_join(gas_origin_flows_monthly |> select(exit = country, date, ru_share_exports),
            by = c("exit", "date")) |>
  mutate(ru_share = case_when(exit %in% c(russian_sources, "Russian LNG") ~ 1,
                              !is.na(ru_share_exports) ~ ru_share_exports,
                              TRUE ~ 0),
         ru_mcm = mcm * ru_share) |>
  select(-ru_share_exports)

# ---- 5.2 Annual (exposure, main specification) --------------------------------
gas_origin_flows <- map_dfr(flow_years, \(y) {
  f <- flows_m |> filter(year == y) |>
    group_by(exit, entry) |>
    summarise(mcm = sum(mcm), mcm_imputed = sum(mcm_imputed),
              mcm_entsog = sum(mcm_entsog), n_gaps = sum(n_gaps), .groups = "drop")
  # no reporters: missing annual production counts as 0, as before 12 Nov 2026
  solve_network(f, production |> filter(year == y) |> select(iso3, prod_mcm),
                prod_reporters = character(0),
                stor = stor_window(seq(as.Date(paste0(y, "-01-01")), by = "month",
                                       length.out = 12))) |>
    mutate(year = y, .after = iso3)
}) |>
  arrange(country, year)

# Trailing 3-month window (months t-2 to t), solved once per window, with
# the net storage change of the window. Smooths single months while timing
# is kept. Used for the realised loss of Russian gas (treatment intensity).
gas_origin_flows_r3 <- map_dfr(flow_months[-(1:2)], \(d) {
  solve_months(seq(d %m-% months(2), d, by = "month")) |>
    transmute(iso3, date = d,
              ru_share_supply_flow_r3  = ru_share_supply_flow,
              ru_share_imports_flow_r3 = ru_share_imports_flow)
})
gas_origin_flows_monthly <- gas_origin_flows_monthly |>
  left_join(gas_origin_flows_r3, by = c("iso3", "date"))

# Effect of the route adjustments (2b): 2017-2019 and 2023, pooled flows
route_check <- local({
  pooled <- function(fm, yrs) {
    f <- fm |> filter(year %in% yrs) |> group_by(exit, entry) |>
      summarise(across(c(mcm, mcm_imputed, mcm_entsog, n_gaps), sum), .groups = "drop")
    prod <- production_m |> filter(year(date) %in% yrs) |> group_by(iso3) |>
      summarise(prod_mcm = if (n() == 12 * length(yrs)) sum(prod_mcm) else NA_real_,
                .groups = "drop")
    months_yrs <- seq(as.Date(paste0(min(yrs), "-01-01")),
                      as.Date(paste0(max(yrs), "-12-01")), by = "month")
    solve_network(f, prod, unique(production_m$iso3), stor_window(months_yrs)) |>
      select(iso3, ru_share_supply_flow)
  }
  pooled(flows_m_mixing, 2017:2019) |> rename(mix_1719 = ru_share_supply_flow) |>
    left_join(pooled(flows_m, 2017:2019) |> rename(adj_1719 = ru_share_supply_flow), by = "iso3") |>
    left_join(pooled(flows_m_mixing, 2023) |> rename(mix_2023 = ru_share_supply_flow), by = "iso3") |>
    left_join(pooled(flows_m, 2023) |> rename(adj_2023 = ru_share_supply_flow), by = "iso3") |>
    filter(!is.na(iso3)) |>
    mutate(diff_1719 = adj_1719 - mix_1719, diff_2023 = adj_2023 - mix_2023) |>
    arrange(desc(abs(diff_1719) + abs(diff_2023)))
})
cat("\nRoute adjustments: Russian supply share, full mixing vs adjusted\n")
print(route_check |> mutate(across(where(is.numeric), ~ round(.x, 3))), n = 25)

# ---- 5.3 Exposure windows (00_setup.R) ---------------------------------------
window_months <- map(exposure_windows,
                     \(w) seq(as.Date(w$from), as.Date(w$to), by = "month"))
gas_origin_flow_windows <- imap_dfr(window_months, \(dates, w) {
  solve_months(dates) |> mutate(window = w, .after = iso3)
})


################################################################################
# 6. Eurostat formula on the same concept (annual)
################################################################################
# Eurostat's documented formula, computed from Eurostat's own data:
#   num_C = I_RU,C + sum_j I_j,C * I_RU,j / (PROD_j + I_Tot,j)
#   share of imports = num_C / I_Tot,C            (= published values)
#   share of supply  = num_C * (I-E)/I / (I - E + PROD_C)   (documented)
# Imports declared "not specified" (NSP) count as non-Russian, as in
# Eurostat. ti / te / pr carry a period column `time`.

eurostat_core <- function(ti, te, pr) {
  base <- ti |> filter(partner == "TOTAL") |> select(geo, time, imp = values) |>
    left_join(te, by = c("geo", "time")) |>
    left_join(pr, by = c("geo", "time")) |>
    left_join(ti |> filter(partner == "RU") |> select(geo, time, ru = values),
              by = c("geo", "time")) |>
    mutate(across(c(exp, prod, ru), ~ coalesce(.x, 0)))

  # Russian content of each transit country j
  ru_content <- base |>
    transmute(partner = geo, time,
              ru_content = ifelse(prod + imp > 0, ru / (prod + imp), 0))

  indirect <- ti |>
    filter(!partner %in% c("TOTAL", "RU", "NSP")) |>
    inner_join(ru_content, by = c("partner", "time")) |>
    group_by(geo, time) |>
    summarise(ind = sum(values * ru_content, na.rm = TRUE), .groups = "drop")

  base |>
    left_join(indirect, by = c("geo", "time")) |>
    mutate(num = ru + coalesce(ind, 0),
           es_share_imports = ifelse(imp > 0, num / imp, NA),
           es_share_supply  = case_when(imp <= 0 ~ NA_real_,
                                        imp <= exp ~ 0,
                                        TRUE ~ num * (imp - exp) / imp /
                                               (imp - exp + prod)),
           iso3 = countrycode(geo, "eurostat", "iso3c", warn = FALSE)) |>
    filter(!is.na(iso3)) |>
    select(iso3, time, es_share_imports, es_share_supply)
}

# ---- 6.1 Annual ----------------------------------------------------------------
eurostat_annual_tables <- function(years) {
  list(
    ti = get_eurostat_frozen("nrg_ti_gas", type = "code", time_format = "num",
                      filters = list(siec = "G3000", unit = "MIO_M3",
                                     time = years)) |>
      select(geo, partner, time, values),
    te = get_eurostat_frozen("nrg_te_gas", type = "code", time_format = "num",
                      filters = list(siec = "G3000", unit = "MIO_M3",
                                     partner = "TOTAL", time = years)) |>
      select(geo, time, exp = values),
    pr = get_eurostat_frozen("nrg_cb_gas", type = "code", time_format = "num",
                      filters = list(nrg_bal = "IPRD", siec = "G3000",
                                     unit = "MIO_M3", time = years)) |>
      select(geo, time, prod = values)
  )
}
es_a <- eurostat_annual_tables(flow_years)

# Eurostat formula for ALL reporting countries (also those without flow
# data, e.g. Norway, Bosnia, Malta); used in 02_build_panel.R
gas_origin_eurostat <- eurostat_core(es_a$ti, es_a$te, es_a$pr) |>
  rename(year = time)

# ---- 6.1b Descriptive annual series 2015-2025 (not used for the exposure) ----
# Same formula over a longer horizon, only for the country figures
# (03_descriptives.R): shows how the Eurostat-based Russian share developed
# after 2021. Separate (frozen) query, so the exposure inputs stay unchanged.
descriptive_years <- 2015:2025
es_long <- eurostat_annual_tables(descriptive_years)
gas_origin_eurostat_long <- eurostat_core(es_long$ti, es_long$te, es_long$pr) |>
  rename(year = time)

# ---- 6.2 No monthly Eurostat version -----------------------------------------
# The monthly tables (nrg_ti_gasm) mostly lack the partner breakdown: summed
# over 2017-2019 they give e.g. SVK 0%, HUN 0%, POL 0.3% Russian against
# 93%, 80%, 53% annually (checked 12 Nov 2026). Monthly values and the
# exposure windows therefore use the flows only.

gas_origin_windows <- gas_origin_flow_windows |>
  select(iso3, window, ru_share_supply_flow, ru_share_imports_flow,
         imputed_share, entsog_share, n_gaps) |>
  filter(!is.na(iso3))


################################################################################
# 7. Comparison flows vs Eurostat (annual)
################################################################################

published <- get_eurostat_frozen("nrg_ind_idogas", type = "code", time_format = "num",
                          filters = list(partner = "RU", siec = "G3000",
                                         unit = "PC", time = flow_years)) |>
  transmute(iso3 = countrycode(geo, "eurostat", "iso3c", warn = FALSE),
            year = time, es_published = values / 100) |>
  filter(!is.na(iso3))

gas_origin_comparison <- gas_origin_flows |>
  select(country, iso3, year, ru_share_supply_flow, ru_share_imports_flow) |>
  left_join(gas_origin_eurostat, by = c("iso3", "year")) |>
  left_join(published, by = c("iso3", "year"))

# Replication check: the import version must reproduce the published values
# (mean absolute gap in percentage points; 0.8 for 2017-2019)
gas_origin_comparison |>
  summarise(gap_pp = 100 * mean(abs(es_share_imports - es_published),
                                na.rm = TRUE))

# Side by side, base period means, sorted by the flow-based supply share
gas_origin_comparison |>
  filter(year %in% base_periods$main$years) |>
  group_by(country, iso3) |>
  summarise(across(c(ru_share_supply_flow, es_share_supply,
                     ru_share_imports_flow, es_published),
                   ~ mean(.x, na.rm = TRUE)), .groups = "drop") |>
  mutate(across(where(is.numeric), ~ round(100 * .x, 1))) |>
  arrange(desc(ru_share_supply_flow)) |>
  print(n = Inf)


################################################################################
# 8. Checks
################################################################################

# 8.1 Shares lie between 0 and 1
for (d in list(gas_origin_flows, gas_origin_flows_monthly, gas_origin_flow_windows)) {
  for (v in c("ru_share_imports_flow", "ru_share_supply_flow")) {
    stopifnot(all(d[[v]] >= -1e-9 & d[[v]] <= 1 + 1e-9, na.rm = TRUE))
  }
}

# 8.2 Nodes without an ISO-3 code (should be none)
gas_origin_flows |> filter(is.na(iso3)) |> distinct(country)

# 8.3 Countries with a large imputed part in the base years (> 10%)
gas_origin_flows |>
  filter(year %in% base_periods$main$years, imputed_share > 0.1) |>
  select(country, year, imputed_share)

# 8.4 Nodes without Eurostat production data (production set to 0)
setdiff(gas_origin_flows$iso3, production$iso3)

# 8.5 Monthly consistency: monthly values summed to years must reproduce
#     the annual solve where monthly and annual production agree.
#     Annual window 2017-2019 pooled vs mean of annual shares (should be close)
gas_origin_flow_windows |>
  filter(window == "w1719m") |>
  select(iso3, pooled = ru_share_supply_flow) |>
  inner_join(gas_origin_flows |> filter(year %in% 2017:2019) |>
               group_by(iso3) |>
               summarise(annual_mean = mean(ru_share_supply_flow, na.rm = TRUE)),
             by = "iso3") |>
  summarise(cor = cor(pooled, annual_mean, use = "complete.obs"),
            max_gap_pp = 100 * max(abs(pooled - annual_mean), na.rm = TRUE))

# 8.6 Months with a missing supply share (production not reported yet)
gas_origin_flows_monthly |>
  filter(is.na(ru_share_supply_flow), !is.na(ru_share_imports_flow)) |>
  count(iso3) |> print(n = Inf)


# 8.7 Implied consumption (imports - exports + withdrawals - injections +
#     production) vs Eurostat observed inland consumption IC_OBS, 2017-2019
#     (ratio near 1 = flows and storage close the balance)
cons_check <- gas_origin_flows_monthly |>
  filter(year(date) %in% 2017:2019, !is.na(iso3)) |>
  group_by(iso3) |>
  summarise(implied = sum(import_mcm - export_mcm + wd_mcm - inj_mcm + prod_mcm),
            .groups = "drop") |>
  inner_join(storage_m |> filter(year(date) %in% 2017:2019) |>
               group_by(iso3) |>
               summarise(ic_obs = sum(ic_obs_mcm), .groups = "drop"),
             by = "iso3") |>
  mutate(ratio = round(implied / ic_obs, 2)) |>
  arrange(abs(ratio - 1))
cat("\nImplied vs observed consumption 2017-2019:\n")
print(cons_check, n = Inf)

# 8.8 Months with a zero supply share although the country has imports
#     (before 2022: should be rare after the storage step)
gas_origin_flows_monthly |>
  filter(year(date) %in% 2015:2021, ru_share_supply_flow == 0,
         ru_share_imports_flow > 0.05) |>
  count(iso3) |> print(n = Inf)


################################################################################
# 9. Save
################################################################################

saveRDS(gas_origin_flows,            file.path(dir_processed, "gas_origin_flows.rds"))
saveRDS(gas_origin_flows_monthly,    file.path(dir_processed, "gas_origin_flows_monthly.rds"))
saveRDS(gas_origin_eurostat,         file.path(dir_processed, "gas_origin_eurostat.rds"))
saveRDS(gas_origin_eurostat_long,    file.path(dir_processed, "gas_origin_eurostat_long.rds"))
saveRDS(gas_origin_windows,          file.path(dir_processed, "gas_origin_windows.rds"))
saveRDS(gas_origin_comparison,       file.path(dir_processed, "gas_origin_comparison.rds"))
saveRDS(gas_pair_flows_monthly,      file.path(dir_processed, "gas_pair_flows_monthly.rds"))
