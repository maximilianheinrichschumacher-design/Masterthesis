################################################################################
# Master's thesis: Russian gas exposure and carbon intensity of electricity
# Script: 01_gas_origin_flows.R
# Purpose: Russian share of gas supply from PHYSICAL cross-border flows
#          (IEA Gas Trade Flows), as an alternative to Eurostat nrg_ind_idogas.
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
#   Gas entering from Russia or Belarus counts as Russian; Ukraine is a node
#   (see russian_sources below). LNG, Norway, North Africa, Iran, Azerbaijan
#   count as non-Russian (LNG origin is not in the data, see caveats).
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
#
# Caveats:
#   - Russian LNG (Yamal, from 2018) is counted as non-Russian.
#   - Storage is ignored: withdrawals are assumed to carry the import mix.
#   - Imports mix completely within a country. Dedicated transit corridors
#     (e.g. Nord Stream gas through Czechia via OPAL/Gazela) are diluted.
#   - Missing months are imputed (section 2), mainly the Netherlands from
#     2019 and some UK months. The imputed share is reported per country.
#
# Input:  IEA Gas Trade Flows, Export_GTF_IEA_202608.xlsx (raw_dir)
#         Eurostat nrg_cb_gas, indigenous production (IPRD, MIO_M3)
# Output: data/processed/gas_origin_flows.rds       (country x year, 2015-2020)
#         data/processed/gas_origin_comparison.rds  (flows vs Eurostat)
#         data/processed/gas_origin_eurostat.rds    (Eurostat formula, all
#                                                    reporting countries)
################################################################################

source("code/00_setup.R")
library(readxl)

path_gtf   <- file.path(raw_dir, "02. Gas Imports", "Export_GTF_IEA_202608.xlsx")
flow_years <- 2015:2020             # years for which shares are computed

# Origins counted as Russian gas:
#   Russia.
#   Belarus: not in the flow data as a receiving country; before 2022 it
#     imported practically all its gas from Russia and produced almost none,
#     and its Yamal-Europe section was owned by Gazprom. Its exports to
#     Poland and Lithuania are therefore Russian gas.
# Ukraine is NOT assumed Russian: it is modelled as a normal node. Its
# exports then carry the mix of its imports (Russia plus reverse flows from
# Slovakia, Hungary, Poland), which the data put at about 99% (2017-2019).
russian_sources <- c("Russia", "Belarus")

# GTF country names that are not standard for countrycode
gtf_names <- c("Republic of Türkiye" = "TUR", "Slovak Republic" = "SVK",
               "Czech Republic" = "CZE", "Moldova, Republic" = "MDA",
               "Isle Of Man" = "IMN", "Iran, Islamic Republic" = "IRN")


################################################################################
# 1. Read IEA Gas Trade Flows (monthly, mcm, one row per point x direction)
################################################################################

gtf <- read_excel(path_gtf, sheet = "GTF_data", col_types = "text")
names(gtf)[1:4] <- c("point", "exit", "entry", "maxflow")

gtf_long <- gtf |>
  select(-maxflow) |>
  pivot_longer(-c(point, exit, entry), names_to = "month_lbl",
               values_to = "raw") |>
  mutate(date  = my(month_lbl),
         year  = year(date),
         month = month(date),
         mcm   = suppressWarnings(as.numeric(raw))) |>   # "N/A" -> NA
  filter(year %in% (min(flow_years) - 2):max(flow_years))


################################################################################
# 2. Impute missing months
################################################################################
# A missing month takes the mean of the same calendar month in the two
# previous years for that point (only years with data). Using earlier years
# only avoids filling months before a point existed with later flows
# (e.g. TurkStream from 2020). No earlier data -> 0.

gtf_long <- gtf_long |>
  group_by(point, exit, entry, month) |>
  arrange(year, .by_group = TRUE) |>
  mutate(prev_mean = map_dbl(year, \(y) {
           v <- mcm[year %in% c(y - 1, y - 2)]
           if (all(is.na(v))) NA_real_ else mean(v, na.rm = TRUE)
         }),
         imputed = is.na(mcm) & !is.na(prev_mean) & prev_mean > 0,
         mcm_filled = case_when(!is.na(mcm) ~ mcm,
                                imputed     ~ prev_mean,
                                TRUE        ~ 0)) |>
  ungroup()

# Annual flows per country pair
flows <- gtf_long |>
  filter(year %in% flow_years) |>
  group_by(year, exit, entry) |>
  summarise(mcm         = sum(mcm_filled),
            mcm_imputed = sum(mcm_filled[imputed]),
            .groups = "drop") |>
  filter(mcm > 0)


################################################################################
# 3. Domestic production (Eurostat, million m3)
################################################################################

production <- get_eurostat("nrg_cb_gas",
                           filters = list(nrg_bal = "IPRD", siec = "G3000",
                                          unit = "MIO_M3", time = flow_years),
                           type = "code", time_format = "num") |>
  transmute(iso3 = countrycode(geo, "eurostat", "iso3c", warn = FALSE),
            year = time, prod_mcm = values) |>
  filter(!is.na(iso3))


################################################################################
# 4. Network: nodes and sources
################################################################################
# Nodes = countries receiving gas in the data, except the Russian sources
# and pure transit / producer origins outside Europe. Everything that is not
# a node is a source: Russian (russian_sources) or non-Russian.

non_nodes <- c(russian_sources, "Liquefied Natural Gas", "Norway", "Algeria",
               "Isle Of Man", "Liechtenstein",                # tiny sinks
               "Libya", "Tunisia", "Morocco", "Iran, Islamic Republic",
               "Georgia", "Albania", "Not Elsewhere Specified",
               "Syrian Arab Republic")
nodes <- sort(setdiff(unique(flows$entry), non_nodes))

to_iso3 <- function(x) countrycode(x, "country.name", "iso3c",
                                   custom_match = gtf_names, warn = FALSE)

solve_year <- function(y) {
  f <- flows |> filter(year == y, entry %in% nodes)
  prod <- tibble(entry = nodes, iso3 = to_iso3(nodes)) |>
    left_join(production |> filter(year == y), by = "iso3") |>
    mutate(prod_mcm = coalesce(prod_mcm, 0))

  inflow <- f |> group_by(entry) |>
    summarise(import_mcm  = sum(mcm),
              ru_direct   = sum(mcm[exit %in% russian_sources]),
              imputed_mcm = sum(mcm_imputed), .groups = "drop")

  # Gross exports to any destination (incl. Ukraine, LNG re-exports)
  outflow <- flows |> filter(year == y, exit %in% nodes) |>
    group_by(entry = exit) |>
    summarise(export_mcm = sum(mcm), .groups = "drop")

  tab <- prod |>
    left_join(inflow,  by = "entry") |>
    left_join(outflow, by = "entry") |>
    mutate(across(c(import_mcm, ru_direct, imputed_mcm, export_mcm),
                  ~ coalesce(.x, 0)),
           # part of exports that is re-exported import gas
           reexport_ratio = ifelse(export_mcm > 0,
                                   pmin(import_mcm, export_mcm) / export_mcm, 0))

  n   <- length(nodes)
  idx <- match(nodes, tab$entry)
  I_c <- tab$import_mcm[idx]
  r_j <- tab$reexport_ratio[idx]

  A <- matrix(0, n, n, dimnames = list(nodes, nodes))
  node_flows <- f |> filter(exit %in% nodes)
  for (k in seq_len(nrow(node_flows))) {
    A[node_flows$entry[k], node_flows$exit[k]] <-
      A[node_flows$entry[k], node_flows$exit[k]] + node_flows$mcm[k]
  }
  A  <- sweep(A, 2, r_j, `*`)          # only re-exported import gas carries s_j
  ok <- I_c > 0
  A[ok, ] <- A[ok, ] / I_c[ok]
  b <- ifelse(ok, tab$ru_direct[idx] / I_c, 0)
  s <- solve(diag(n) - A, b)

  tab |>
    mutate(year = y,
           s_imp      = s[match(entry, nodes)],
           net_import = import_mcm - export_mcm,
           ru_share_imports_flow = ifelse(import_mcm > 0, s_imp, NA),
           ru_share_supply_flow  = case_when(
             import_mcm == 0 ~ NA_real_,
             net_import <= 0 ~ 0,                       # net exporter
             TRUE ~ s_imp * net_import / (net_import + prod_mcm)),
           imputed_share = ifelse(import_mcm > 0, imputed_mcm / import_mcm, NA))
}

gas_origin_flows <- map_dfr(flow_years, solve_year) |>
  transmute(country = entry, iso3, year,
            ru_share_imports_flow, ru_share_supply_flow,
            ru_direct_mcm = ru_direct, import_mcm, export_mcm, prod_mcm,
            imputed_share) |>
  arrange(country, year)


################################################################################
# 5. Comparison with Eurostat on the same concept
################################################################################
# Eurostat's documented formula, computed from Eurostat's own data:
#   num_C = I_RU,C + sum_j I_j,C * I_RU,j / (PROD_j + I_Tot,j)
#   share of imports = num_C / I_Tot,C            (= published values)
#   share of supply  = num_C * (I-E)/I / (I - E + PROD_C)   (documented)
# Imports declared "not specified" (NSP) count as non-Russian, as in
# Eurostat. The results sit next to the flow-based shares.

eurostat_formula <- function(years) {
  ti <- get_eurostat("nrg_ti_gas", type = "code", time_format = "num",
                     filters = list(siec = "G3000", unit = "MIO_M3",
                                    time = years)) |>
    select(geo, partner, time, values)
  te <- get_eurostat("nrg_te_gas", type = "code", time_format = "num",
                     filters = list(siec = "G3000", unit = "MIO_M3",
                                    partner = "TOTAL", time = years)) |>
    select(geo, time, exp = values)
  pr <- get_eurostat("nrg_cb_gas", type = "code", time_format = "num",
                     filters = list(nrg_bal = "IPRD", siec = "G3000",
                                    unit = "MIO_M3", time = years)) |>
    select(geo, time, prod = values)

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
    select(iso3, year = time, es_share_imports, es_share_supply)
}

# Eurostat formula for ALL reporting countries (also those without flow
# data, e.g. Norway, Bosnia, Malta); used in 02_build_panel.R
gas_origin_eurostat <- eurostat_formula(flow_years)

published <- get_eurostat("nrg_ind_idogas", type = "code", time_format = "num",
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
# 6. Checks
################################################################################

# 6.1 Shares lie between 0 and 1
for (v in c("ru_share_imports_flow", "ru_share_supply_flow")) {
  stopifnot(all(gas_origin_flows[[v]] >= -1e-9 &
                gas_origin_flows[[v]] <= 1 + 1e-9, na.rm = TRUE))
}

# 6.2 Nodes without an ISO-3 code (should be none)
gas_origin_flows |> filter(is.na(iso3)) |> distinct(country)

# 6.3 Countries with a large imputed part in the base years (> 10%)
gas_origin_flows |>
  filter(year %in% base_periods$main$years, imputed_share > 0.1) |>
  select(country, year, imputed_share)

# 6.4 Nodes without Eurostat production data (production set to 0)
setdiff(gas_origin_flows$iso3, production$iso3)


################################################################################
# 7. Save
################################################################################

saveRDS(gas_origin_flows,      file.path(dir_processed, "gas_origin_flows.rds"))
saveRDS(gas_origin_comparison, file.path(dir_processed, "gas_origin_comparison.rds"))
saveRDS(gas_origin_eurostat,   file.path(dir_processed, "gas_origin_eurostat.rds"))
