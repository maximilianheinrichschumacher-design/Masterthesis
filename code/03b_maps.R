################################################################################
# Master's thesis: Russian gas exposure and carbon intensity of electricity
# Script: 03b_maps.R
# Purpose: Maps comparing the two exposure measures and their ingredients
#          (style: code/theme_thesis.R, map blocks: code/map_helpers.R)
#
# Input:  data/processed/final_panel.rds (02_build_panel.R)
# Output: output/figures/map_ru_share_compare.pdf/.png   flows vs Eurostat
#         output/figures/map_ru_share_diff.pdf/.png      flows minus Eurostat
#         output/figures/map_exposure_compare.pdf/.png   flows vs Eurostat
#         output/figures/map_exposure_diff.pdf/.png      flows minus Eurostat
#         output/figures/map_gas_share_gen.pdf/.png      gas share of generation
#         output/figures/map_ru_share_change.pdf/.png    2023 vs 2017-2019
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
save_thesis(map_ru_compare, "map_ru_share_compare", width = 12, height = 6.2)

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
save_thesis(map_ru_diff, "map_ru_share_diff", width = 7.5, height = 6.2)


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
save_thesis(map_exp_compare, "map_exposure_compare", width = 12, height = 6.2)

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
save_thesis(map_exp_diff, "map_exposure_diff", width = 7.5, height = 6.2)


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
  caption = "Source: Ember monthly electricity data. Grey: no data for 2017–2019 (XKX).")
save_thesis(map_gas_gen, "map_gas_share_gen", width = 7.5, height = 6.2)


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
save_thesis(map_ru_change, "map_ru_share_change", width = 7.5, height = 6.2)

cat("Maps written.\n")
