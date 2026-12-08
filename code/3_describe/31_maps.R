################################################################################
# Master's thesis: Russian gas exposure and carbon intensity of electricity
# Script: 3_describe/31_maps.R
# Purpose: Maps comparing the two exposure measures and their ingredients
#          (style: code/theme_thesis.R, map blocks: code/map_helpers.R)
#
# Input:  data/processed/final_panel.rds (2_build/22_monthly_panel.R)
# Output: output/figures/maps/map_ru_share_compare.pdf   flows vs Eurostat
#         output/figures/maps/map_ru_share_diff.pdf      flows minus Eurostat
#         output/figures/maps/map_exposure_compare.pdf   flows vs Eurostat
#         output/figures/maps/map_exposure_diff.pdf      flows minus Eurostat
#         output/figures/maps/map_gas_share_gen.pdf      gas share of generation
#         output/figures/maps/map_ru_share_change.pdf    2023 vs 2017-2019
#         output/figures/maps/map_ru_share_by_year.pdf   Russian share, 2015-2024
#         output/figures/maps/map_gas_share_gen_by_year.pdf  gas in generation, 2015-2024
#         output/figures/maps/map_exposure_flow.pdf      exposure (flows)
#         output/figures/maps/map_ci_pre.pdf             carbon intensity 2017-2019
#         output/figures/maps/map_ci_change_2019_2022.pdf  change 2019 -> 2022
#
# Exposure E_i = Russian share of gas supply x gas share of generation,
# both 2017-2019. The two measures differ only in the Russian share
# (physical flows vs Eurostat's formula on declared origins).
# AUT: Eurostat reports no origins; its Eurostat value is the flow value
# (eurostat_from_flow, 00_setup.R), so its difference is 0 by construction.
################################################################################

source("code/00_setup.R")
source("code/theme_thesis.R")
library(sf)
library(rnaturalearth)
library(patchwork)
source("code/map_helpers.R")
dir_maps <- fig_dir("maps")

panel <- readRDS(file.path(dir_processed, "final_panel.rds"))

# One row per country. Russian share after the war: mean of the monthly
# flow-based shares in 2023 (with the Eurostat fallback used in the panel).
country_map_data <- panel |>
  group_by(iso_3_code) |>
  summarise(
    ru_flow_pre  = first(ru_sup_flow_pre),
    ru_es_pre    = first(ru_sup_eurostat_pre),
    exp_flow     = first(exposure_flow),
    exp_es       = first(exposure_eurostat),
    gas_gen_pre  = first(gas_share_gen_pre),
    ru_flow_2023 = mean(ru_sup_flow_m[year == 2023], na.rm = TRUE),
    no_gas       = first(exp_zero_flag),
    .groups = "drop"
  ) |>
  mutate(
    ru_diff_pp  = 100 * (ru_flow_pre - ru_es_pre),
    exp_diff    = exp_flow - exp_es,
    ru_change_pp = 100 * (ru_flow_2023 - ru_flow_pre),
    # no gas network: Russian share not defined (exposure stays 0)
    across(c(ru_flow_pre, ru_es_pre, ru_diff_pp, ru_flow_2023, ru_change_pp),
           ~ ifelse(no_gas, NA, .x)),
    ru_flow_2023 = ifelse(is.nan(ru_flow_2023), NA, ru_flow_2023)
  )

wrap <- function(x, width = 125) stringr::str_wrap(x, width)

src <- "Sources: IEA Gas Trade Flows, ENTSOG, Eurostat (nrg_ti_gas, nrg_te_gas, nrg_cb_gas), Ember."

# Two maps with the same classes side by side, one legend
pair <- function(m1, m2, title, subtitle, caption) {
  (m1 + labs(title = NULL, caption = NULL) | m2 + labs(title = NULL, caption = NULL)) +
    plot_layout(guides = "collect") +
    plot_annotation(title = title, subtitle = subtitle, caption = caption,
                    theme = theme_thesis_map())
}


################################################################################
# 1. Russian share of gas supply, 2017-2019: flows vs Eurostat
################################################################################

ru_breaks <- c(-Inf, 0.05, 0.20, 0.40, 0.60, 0.80, Inf)
ru_labels <- c("< 5%", "5 – 20%", "20 – 40%", "40 – 60%", "60 – 80%", "> 80%")

m_ru_flow <- draw_map("ru_flow_pre", ru_breaks, ru_labels, th_seq_blue,
                      title = NULL, subtitle = "A  Physical flows (network solved)",
                      legend_title = "Russian share", caption = NULL, label_size = 1.6)
m_ru_es   <- draw_map("ru_es_pre", ru_breaks, ru_labels, th_seq_blue,
                      title = NULL, subtitle = "B  Eurostat formula (declared origins)",
                      legend_title = "Russian share", caption = NULL, label_size = 1.6)
map_ru_compare <- pair(
  m_ru_flow, m_ru_es,
  title = "Russian share of gas supply before the war, 2017–2019",
  subtitle = "Share of gas supply (imports − exports + storage + production) that is Russian",
  caption = wrap(paste("Grey: no gas network (CYP, MNE, XKX) or no data. AUT: Eurostat reports no origins, B shows the flow value.", src), 220))
save_thesis(map_ru_compare, "map_ru_share_compare", width = 12, height = 6.2, dir = dir_maps)

map_ru_diff <- draw_map(
  "ru_diff_pp",
  breaks = c(-Inf, -20, -10, -2, 2, 10, 20, Inf),
  labels = c("< −20", "−20 to −10", "−10 to −2", "−2 to +2", "+2 to +10", "+10 to +20", "> +20"),
  pal = th_div,
  title = "Flows vs Eurostat: difference in the Russian share",
  subtitle = "Flow-based minus Eurostat-based Russian share of gas supply, 2017–2019, percentage points",
  legend_title = "pp",
  caption = wrap(paste("Orange: flows find more Russian gas (transit traced through the whole network); blue: less.",
                  "AUT = 0 by construction.", src)))
save_thesis(map_ru_diff, "map_ru_share_diff", width = 7.5, height = 6.2, dir = dir_maps)


################################################################################
# 2. Exposure, 2017-2019: flows vs Eurostat
################################################################################

exp_breaks <- c(-Inf, 0, 0.02, 0.05, 0.10, 0.20, Inf)
exp_labels <- c("0", "0 – 0.02", "0.02 – 0.05", "0.05 – 0.10", "0.10 – 0.20", "> 0.20")

m_exp_flow <- draw_map("exp_flow", exp_breaks, exp_labels, th_seq_blue,
                       title = NULL, subtitle = "A  Flow-based (main measure)",
                       legend_title = "Exposure", caption = NULL, label_size = 1.6)
m_exp_es   <- draw_map("exp_es", exp_breaks, exp_labels, th_seq_blue,
                       title = NULL, subtitle = "B  Eurostat-based",
                       legend_title = "Exposure", caption = NULL, label_size = 1.6)
map_exp_compare <- pair(
  m_exp_flow, m_exp_es,
  title = "Exposure to Russian gas in power generation, 2017–2019",
  subtitle = "Russian share of gas supply × gas share of generation",
  caption = paste("0 = no Russian gas or no gas generation. CHE: no Eurostat data.", src))
save_thesis(map_exp_compare, "map_exposure_compare", width = 12, height = 6.2, dir = dir_maps)

map_exp_diff <- draw_map(
  "exp_diff",
  breaks = c(-Inf, -0.03, -0.01, -0.002, 0.002, 0.01, 0.03, Inf),
  labels = c("< −0.03", "−0.03 to −0.01", "−0.01 to −0.002", "± 0.002",
             "+0.002 to +0.01", "+0.01 to +0.03", "> +0.03"),
  pal = th_div,
  title = "Flows vs Eurostat: difference in exposure",
  subtitle = "Flow-based minus Eurostat-based exposure, 2017–2019",
  legend_title = "Difference",
  caption = wrap(paste("Differences come only from the Russian share; the gas share of generation is the same.",
                  "AUT = 0 by construction.", src)))
save_thesis(map_exp_diff, "map_exposure_diff", width = 7.5, height = 6.2, dir = dir_maps)


################################################################################
# 3. Second ingredient: gas share of generation, 2017-2019
################################################################################

map_gas_gen <- draw_map(
  "gas_gen_pre",
  breaks = c(-Inf, 0.01, 0.10, 0.20, 0.30, 0.45, Inf),
  labels = c("< 1%", "1 – 10%", "10 – 20%", "20 – 30%", "30 – 45%", "> 45%"),
  pal = th_seq_ochre,
  title = "Gas in power generation before the war",
  subtitle = "Gas share of electricity generation, 2017–2019",
  legend_title = "Gas share",
  caption = "Source: Eurostat nrg_bal_peh; Ember for CHE. Grey: no data for 2017–2019 (XKX).")
save_thesis(map_gas_gen, "map_gas_share_gen", width = 7.5, height = 6.2, dir = dir_maps)


################################################################################
# 4. Realised loss: Russian share in 2023 vs 2017-2019 (flows)
################################################################################

map_ru_change <- draw_map(
  "ru_change_pp",
  breaks = c(-Inf, -60, -40, -20, -5, 5, Inf),
  labels = c("< −60", "−60 to −40", "−40 to −20", "−20 to −5", "−5 to +5", "> +5"),
  # blue = loss (darker = larger), neutral grey, orange = gain
  pal = c(th_div[1:3], "#cfe0f0", th_div[4], th_div[6]),
  title = "How much Russian gas was lost, 2017–2019 to 2023",
  subtitle = "Flow-based Russian share of gas supply: 2023 minus 2017–2019, percentage points",
  legend_title = "pp",
  caption = wrap(paste("Smaller losses where Russian gas kept flowing: SVK (Ukraine transit until 2024), SRB, BGR (TurkStream).",
                  "ESP and PRT gained through Russian LNG. Grey: no gas network.", src)))
save_thesis(map_ru_change, "map_ru_share_change", width = 7.5, height = 6.2, dir = dir_maps)

################################################################################
# 5. Year by year, 2015-2024: Russian share of gas supply and gas share of
#    generation (small multiples, one panel per year, one shared legend)
################################################################################
# Russian share per year: the monthly flow-based shares of the panel
# (ru_sup_flow_m, incl. the Eurostat fallback for LVA, EST, MLT, NOR, BIH),
# weighted by the gas that stays in the country that month
# (imports + withdrawals - exports, floored at 0, + production; Step 4 of the
# network solve). Months with more supply count more, as when flows are
# summed before solving. The annual network solve (gas_origin_flows.rds) only
# covers 2015-2021, so the weighted monthly version is used for all years to
# keep the series consistent; check 5.1 compares the two where both exist.
#
# Gas share of generation per year: Eurostat nrg_bal_peh (GEP, same frozen
# query as 2_build/22_monthly_panel.R), Ember where Eurostat has no value (CHE).

map_years <- 2015:2024

supply_w <- readRDS(file.path(dir_processed, "gas_origin_flows_monthly.rds")) |>
  filter(!is.na(iso3)) |>
  transmute(iso_3_code = iso3, date,
            stays_mcm = pmax(import_mcm + wd_mcm - export_mcm, 0) + prod_mcm)

ru_year <- panel |>
  filter(year %in% map_years) |>
  select(iso_3_code, date, year, ru = ru_sup_flow_m, exp_zero_flag) |>
  left_join(supply_w, by = c("iso_3_code", "date")) |>
  group_by(iso_3_code, year) |>
  summarise(
    no_gas = first(exp_zero_flag),
    ru_year = if (all(is.na(ru))) NA_real_
              else if (sum(stays_mcm[!is.na(ru)], na.rm = TRUE) > 0)
                sum((ru * stays_mcm)[!is.na(ru)], na.rm = TRUE) /
                  sum(stays_mcm[!is.na(ru)], na.rm = TRUE)
              else mean(ru, na.rm = TRUE),          # no flow data: fallback countries
    .groups = "drop") |>
  mutate(ru_year = ifelse(no_gas, NA, ru_year))     # no gas network: grey

# 5.1 Check: weighted monthly vs annual network solve, 2015-2021
ru_check <- readRDS(file.path(dir_processed, "eurostat_annual.rds")) |>
  select(iso_3_code, year, ru_annual = ru_sup_flow) |>
  inner_join(ru_year, by = c("iso_3_code", "year")) |>
  filter(!is.na(ru_annual), !is.na(ru_year))
cat("\nRussian share, weighted monthly vs annual solve (2015-2021): correlation",
    round(cor(ru_check$ru_annual, ru_check$ru_year), 3),
    "| mean abs. difference", round(100 * mean(abs(ru_check$ru_annual - ru_check$ru_year)), 1), "pp\n")
print(ru_check |> mutate(diff_pp = round(100 * (ru_year - ru_annual), 1)) |>
        arrange(desc(abs(diff_pp))) |> head(8))

gen_year <- get_eurostat_frozen(
  "nrg_bal_peh",
  filters = list(nrg_bal = "GEP", unit = "GWH",
                 siec = c("C0000X0350-0370", "O4000XBIO", "C0350-0370", "G3000", "N900H",
                          "RA100", "RA300", "RA410", "RA420", "BIOE", "TOTAL"),
                 time = 2015:2024),
  type = "code", time_format = "num") |>
  filter(siec %in% c("G3000", "TOTAL")) |>
  transmute(iso_3_code = countrycode::countrycode(geo, "eurostat", "iso3c", warn = FALSE,
                                       custom_match = c(XK = "XKX", UK = "GBR", EL = "GRC")),
            year = time, siec, gwh = values) |>
  filter(!is.na(iso_3_code)) |>
  tidyr::pivot_wider(names_from = siec, values_from = gwh) |>
  filter(!is.na(TOTAL), TOTAL > 0) |>
  transmute(iso_3_code, year, gas_es = coalesce(G3000, 0) / TOTAL) |>
  full_join(readRDS(file.path(dir_processed, "ember_annual.rds")) |>
              filter(n_months == 12, gen_total_twh > 0) |>
              transmute(iso_3_code, year, gas_ember = gen_gas_twh / gen_total_twh),
            by = c("iso_3_code", "year")) |>
  filter(year %in% map_years, iso_3_code %in% unique(panel$iso_3_code)) |>
  mutate(from_ember = is.na(gas_es) & !is.na(gas_ember),
         gas_year   = coalesce(gas_es, gas_ember))
cat("\nGas share of generation taken from Ember (no Eurostat value):\n")
print(gen_year |> filter(from_ember) |> count(iso_3_code, name = "years"))

# Small multiples: one map per year, shared classes and legend, no labels
draw_map_years <- function(data, var, breaks, labels, pal, legend_title,
                           title, subtitle, caption, ncol = 5) {
  d <- tidyr::expand_grid(iso_3_code = unique(europe$iso_3_code), year = map_years) |>
    left_join(data |> select(iso_3_code, year, value = all_of(var)),
              by = c("iso_3_code", "year")) |>
    mutate(cls = cut(value, breaks = breaks, labels = labels,
                     include.lowest = TRUE, right = TRUE),
           cls = factor(ifelse(is.na(cls), "No data", as.character(cls)),
                        levels = c(labels, "No data")))
  d <- europe |> inner_join(d, by = "iso_3_code", relationship = "one-to-many")
  ggplot(d) +
    geom_sf(aes(fill = cls), colour = "white", linewidth = 0.12) +
    scale_fill_manual(values = setNames(c(pal, th_col$nodata), c(labels, "No data")),
                      limits = c(labels, "No data"), drop = FALSE, name = legend_title) +
    coord_sf(xlim = map_xlim, ylim = map_ylim, expand = FALSE, datum = NA) +
    facet_wrap(~ year, ncol = ncol) +
    labs(title = title, subtitle = subtitle, caption = caption) +
    theme_thesis_map() +
    theme(legend.position = "bottom",
          legend.key.size = unit(0.38, "cm"),
          strip.text = element_text(face = "bold", colour = th_col$ink, hjust = 0.5),
          panel.spacing = unit(0.25, "lines")) +
    guides(fill = guide_legend(nrow = 1, title.position = "left"))
}

map_ru_years <- draw_map_years(
  ru_year, "ru_year", ru_breaks, ru_labels, th_seq_blue,
  legend_title = "Russian share",
  title = "Russian share of gas supply, 2015–2024",
  subtitle = "Share of the gas that stays in the country (imports − exports ± storage + production) that is Russian",
  caption = wrap(paste(
    "Flow-based network solve per month, weighted by the gas that stays in the country.",
    "LVA, EST, MLT, NOR, BIH: Eurostat formula (no reliable flow data). Grey: no gas network (CYP, MNE, XKX) or no data.",
    src), 200))
save_thesis(map_ru_years, "map_ru_share_by_year", width = 12, height = 6.0, dir = dir_maps)

map_gas_years <- draw_map_years(
  gen_year, "gas_year",
  breaks = c(-Inf, 0.01, 0.10, 0.20, 0.30, 0.45, Inf),
  labels = c("< 1%", "1 – 10%", "10 – 20%", "20 – 30%", "30 – 45%", "> 45%"),
  pal = th_seq_ochre,
  legend_title = "Gas share",
  title = "Gas in power generation, 2015–2024",
  subtitle = "Gas share of gross electricity generation",
  caption = wrap(paste(
    "Source: Eurostat nrg_bal_peh (gross electricity production by fuel); Ember monthly data where Eurostat has no value (CHE; GBR from 2020).",
    "Grey: no data."), 200))
save_thesis(map_gas_years, "map_gas_share_gen_by_year", width = 12, height = 6.0, dir = dir_maps)

################################################################################
# Overview maps: exposure, pre-war carbon intensity, change 2019 -> 2022
# (moved here from section 1 of 03_descriptives.R on 8 Dec 2026)
################################################################################

# Country-level values for the maps (one row per country)
ci_map_data <- panel |>
  group_by(iso_3_code) |>
  summarise(
    exposure_flow = first(exposure_flow),
    ci_pre  = mean(ci_gen[year %in% base_periods$main$years], na.rm = TRUE),
    ci_2019 = mean(ci_gen[year == 2019], na.rm = TRUE),
    ci_2022 = mean(ci_gen[year == 2022], na.rm = TRUE),
    n_pre   = sum(year %in% base_periods$main$years & !is.na(ci_gen)),
    n_2019  = sum(year == 2019 & !is.na(ci_gen)),
    .groups = "drop"
  ) |>
  mutate(
    ci_pre    = ifelse(n_pre  < 12, NA, ci_pre),     # e.g. XKX: no pre-war data
    ci_change = ifelse(n_2019 < 12, NA, ci_2022 - ci_2019)
  )


################################################################################
# 1. Maps
################################################################################

# ---- 1.1 Exposure (flow-based, main base period) -------------------------------
# Classes chosen for the skewed distribution (median 0.03, max 0.34).
map_exposure <- draw_map(
  var    = "exposure_flow",
  breaks = c(-Inf, 0, 0.02, 0.05, 0.10, 0.20, Inf),
  labels = c("0", "0 – 0.02", "0.02 – 0.05", "0.05 – 0.10", "0.10 – 0.20", "> 0.20"),
  pal    = th_seq_blue,
  title  = "Exposure to Russian gas in power generation",
  subtitle = "Russian share of gas supply × gas share of generation, 2017–2019 (flow-based)",
  legend_title = "Exposure",
  caption = "Sources: IEA Gas Trade Flows, ENTSOG, Eurostat, Ember. 0 = no Russian gas or no gas generation (CYP, MNE, XKX: no gas network).",
  data   = ci_map_data
)
save_thesis(map_exposure, "map_exposure_flow", width = 7.5, height = 6.2, dir = dir_maps)

# ---- 1.2 Carbon intensity before the war ---------------------------------------
map_ci_pre <- draw_map(
  var    = "ci_pre",
  breaks = c(-Inf, 100, 200, 300, 400, 600, Inf),
  labels = c("< 100", "100 – 200", "200 – 300", "300 – 400", "400 – 600", "> 600"),
  pal    = th_seq_ochre,
  title  = "Carbon intensity of electricity before the war",
  subtitle = "Mean of monthly values, 2017–2019, gCO2e per kWh (lifecycle)",
  legend_title = "gCO2e/kWh",
  caption = "Source: Ember monthly electricity data. Kosovo: no data before 2022.",
  data   = ci_map_data
)
save_thesis(map_ci_pre, "map_ci_pre", width = 7.5, height = 6.2, dir = dir_maps)

# ---- 1.3 Change in carbon intensity, 2019 -> 2022 -------------------------------
map_ci_change <- draw_map(
  var    = "ci_change",
  breaks = c(-Inf, -100, -50, -10, 10, 50, 100, Inf),
  labels = c("< −100", "−100 to −50", "−50 to −10", "−10 to +10",
             "+10 to +50", "+50 to +100", "> +100"),
  pal    = th_div,
  title  = "Change in carbon intensity, 2019 to 2022",
  subtitle = "Annual mean 2022 minus annual mean 2019, gCO2e per kWh",
  legend_title = "Change",
  caption = "Source: Ember monthly electricity data. Blue = cleaner, orange = dirtier. Countries without 12 months in 2019 not shown.",
  data   = ci_map_data
)
save_thesis(map_ci_change, "map_ci_change_2019_2022", width = 7.5, height = 6.2, dir = dir_maps)


cat("Maps written.\n")
