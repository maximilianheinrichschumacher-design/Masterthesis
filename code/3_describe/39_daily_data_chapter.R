################################################################################
# Master's thesis: The Carbon Cost of Gas Dependence
# Script: 3_describe/39_daily_data_chapter.R  (16 Dec 2026)
# Purpose: Tables, figures and in-text numbers for the data chapter in the
#          DAILY design (writing/thesis/data_chapter_notes.md, section 3.8).
#          The exposure tables and figures of part 2 (E_i) stay in
#          3_describe/35_data_chapter_tables.R.
#
# Input:  data/processed/daily_panel.rds        (2_build/29_daily_panel.R)
#         data/processed/daily_generation.rds   (2_build/26_daily_ci.R)
#         data/processed/final_panel.rds        (country names)
# Output: output/tables/descriptives/tab_country_daily.tex      Table 2
#         output/tables/descriptives/tab_summary_daily.tex      Table 3
#         output/tables/descriptives/numbers_for_text_daily.csv
#         output/figures/descriptives/g_vs_cap.pdf
#         output/figures/descriptives/switch_by_year.pdf
#         output/figures/descriptives/ci_by_year.pdf
#
# Definitions (descriptive only, no estimation choices):
#   Days         country-days with complete == TRUE (>= 23 h of ENTSO-E
#                generation data, flag from 26_daily_ci.R) and a CI value
#   Periods      pre-war = 2017-2019 (the base period of G_i and Cap_i),
#                2022, 2023
#   CI per year  generation-weighted: sum of emissions / sum of generation
#   Shares       daily coal (hard coal + lignite) and gas share of generation
#   Net imports  share of demand (ENTSO-E load); demand and flows from
#                2_build/28_daily_load_flows.R, days with 24 h of load only
################################################################################

source("code/00_setup.R")
source("code/theme_thesis.R")
library(ggrepel)
library(patchwork)

dp   <- readRDS(file.path(dir_processed, "daily_panel.rds"))
gen  <- readRDS(file.path(dir_processed, "daily_generation.rds"))
geo  <- readRDS(file.path(dir_processed, "final_panel.rds")) |> distinct(iso_3_code, geo)

dir_tab  <- file.path(dir_tables, "descriptives")
dir.create(dir_tab, recursive = TRUE, showWarnings = FALSE)
dir_desc <- fig_dir("descriptives")

pre_years <- 2017:2019

################################################################################
# 0. Helpers (as in 35_data_chapter_tables.R)
################################################################################
tex_escape <- function(x) gsub("&", "\\\\&", x)
fmt <- function(x, d = 2) ifelse(is.na(x) | is.nan(x), "--",
                                 formatC(x, format = "f", digits = d, big.mark = ","))
fmt_pct <- function(x, d = 0) fmt(100 * x, d)
row_tex <- function(...) paste0(paste(c(...), collapse = " & "), " \\\\")
write_tabular <- function(lines, file) {
  writeLines(enc2utf8(lines), file.path(dir_tab, file), useBytes = TRUE)
  cat("Written:", file.path(dir_tab, file), "\n")
}
sup <- function(...) {
  s <- c(...)
  if (length(s) == 0) "" else paste0("$^{\\mathrm{", paste(s, collapse = ","), "}}$")
}

################################################################################
# 1. Country-day data
################################################################################
shares <- gen |>
  group_by(iso_3_code, date) |>
  summarise(coal_twh = sum(twh[category %in% c("Hard coal", "Lignite")]),
            gas_twh  = sum(twh[category == "Gas"]),
            ren_twh  = sum(twh[category %in% c("Hydro", "Onshore wind", "Offshore wind",
                                               "Solar", "Bioenergy", "Other renewables")]),
            .groups = "drop")

d <- dp |>
  left_join(shares, by = c("iso_3_code", "date")) |>
  left_join(geo, by = "iso_3_code") |>
  mutate(use        = complete & !is.na(ci),
         period     = case_when(year %in% pre_years ~ "pre",
                                year == 2022 ~ "2022", year == 2023 ~ "2023"),
         coal_share = coal_twh / gen_twh,
         gas_share  = gas_twh / gen_twh,
         ren_share  = ren_twh / gen_twh,
         load_ok    = !is.na(load_hours) & load_hours >= 24,
         demand_gwh = if_else(load_ok, demand_mwh / 1e3, NA_real_),
         net_imp_share = if_else(load_ok & (island | coalesce(n_dir_data, 0L) > 0), net_imports_mwh / demand_mwh, NA_real_))

du <- d |> filter(use)

################################################################################
# 2. Table 2: country characteristics
################################################################################
ctry <- du |>
  group_by(iso_3_code, geo) |>
  summarise(
    G       = first(gas_share_gen_pre),
    Cap     = first(cap_dirty_share_pre),
    RU      = first(ru_sup_flow_pre),
    E       = first(exposure_flow),
    ci_pre  = sum(emis_kt[period %in% "pre"])  / sum(gen_twh[period %in% "pre"]),
    ci_2022 = sum(emis_kt[period %in% "2022"]) / sum(gen_twh[period %in% "2022"]),
    ci_2023 = sum(emis_kt[period %in% "2023"]) / sum(gen_twh[period %in% "2023"]),
    # only days with both load and flow data (LUX had no border files
    # before the 16 Dec download)
    netimp_pre = {w <- period %in% "pre" & load_ok & !is.na(net_imports_mwh) & (island | coalesce(n_dir_data, 0L) > 0)
                  if (any(w)) sum(net_imports_mwh[w]) / sum(demand_mwh[w]) else NA_real_},
    switch_2022 = mean(gas_dearer[period %in% "2022"], na.rm = TRUE),
    first_day = min(date),
    days      = n(),
    g_from_ember   = first(gen_share_from_ember),
    cap_from_entsoe = first(cap_from_entsoe),
    .groups = "drop") |>
  # all days in the country's span, to report the share of usable days
  left_join(d |> group_by(iso_3_code) |>
              summarise(span = as.numeric(max(date) - min(date)) + 1, .groups = "drop"),
            by = "iso_3_code") |>
  mutate(cov = days / span,
         # emis_kt / gen_twh = g/kWh
         across(starts_with("ci_"), ~ ifelse(is.nan(.x), NA, .x)),
         d_ci = ci_2022 - ci_pre) |>
  arrange(desc(G), geo)

ctry_rows <- vapply(seq_len(nrow(ctry)), \(k) {
  r <- ctry[k, ]
  marks <- sup(if (isTRUE(r$g_from_ember)) "a", if (isTRUE(r$cap_from_entsoe)) "b",
               if (r$first_day > as.Date("2017-01-01")) "c")
  row_tex(paste0(tex_escape(r$geo), marks),
          fmt_pct(r$G), fmt_pct(r$Cap), fmt_pct(r$RU), fmt(r$E, 3),
          fmt(r$ci_pre, 0), fmt(r$ci_2022, 0), fmt(r$ci_2023, 0),
          fmt_pct(r$netimp_pre), fmt_pct(r$switch_2022), fmt_pct(r$cov))
}, character(1))

write_tabular(c(
  "\\begin{tabular}{l rr rr rrr r r r}",
  "\\toprule",
  " & & & & & \\multicolumn{3}{c}{CI (gCO$_2$e/kWh)} & Net imp. & Gas dearer & Days \\\\",
  "\\cmidrule(lr){6-8}",
  row_tex("Country", "$G_i$ (\\%)", "$\\mathit{Cap}_i$ (\\%)", "$\\mathit{RU}_i$ (\\%)", "$E_i$",
          "2017--19", "2022", "2023", "(\\% dem.)", "2022 (\\%)", "used (\\%)"),
  "\\midrule",
  ctry_rows,
  "\\bottomrule",
  "\\end{tabular}"
), "tab_country_daily.tex")

################################################################################
# 3. Table 3: summary statistics of the daily panel
################################################################################
vars <- tribble(
  ~var,             ~label,                                       ~scale, ~d,
  "ci",             "Carbon intensity (gCO$_2$e/kWh)",            1,      0,
  "gen_twh",        "Generation (GWh/day)",                       1e3,    1,
  "coal_share",     "Coal share of generation (\\%)",             100,    1,
  "gas_share",      "Gas share of generation (\\%)",              100,    1,
  "ren_share",      "Renewable share of generation (\\%)",        100,    1,
  "demand_gwh",     "Demand (GWh/day)",                           1,      1,
  "net_imp_share",  "Net imports (\\% of demand)",                100,    1,
  "hdd",            "Heating degree days",                        1,      1,
  "cdd",            "Cooling degree days",                        1,      2,
  "wind_pot",       "Wind capacity factor",                       1,      2,
  "solar_pot",      "Solar capacity factor",                      1,      2,
  "mc_gas",         "Marginal cost gas (EUR/MWh$_{el}$)",         1,      1,
  "mc_coal",        "Marginal cost hard coal (EUR/MWh$_{el}$)",   1,      1,
  "spread",         "Spread gas -- coal (EUR/MWh$_{el}$)",        1,      1,
  "gas_dearer",     "Gas dearer than coal (\\% of days)",         100,    1
)
cell <- function(x, d) if (all(is.na(x))) "--" else
  paste0(fmt(mean(x, na.rm = TRUE), d), " (", fmt(sd(x, na.rm = TRUE), d), ")")

rows_a <- pmap_chr(vars, \(var, label, scale, d) {
  x <- du[[var]] * scale
  row_tex(label,
          cell(x[du$period %in% "pre"], d),
          cell(x[du$period %in% "2022"], d),
          cell(x[du$period %in% "2023"], d),
          format(sum(!is.na(x)), big.mark = ","))
})

# Market prices: one value per day (not per country)
# p_coal is stored in EUR/MWh_th (API2 EUR/t / 6.978, 25_marginal_costs.R);
# shown in EUR/t, the unit of the quote
prices <- dp |> distinct(date, year, p_gas, p_coal, p_eua) |>
  mutate(p_coal = p_coal * 6000 * 4.1868 / 3600) |>
  mutate(period = case_when(year %in% pre_years ~ "pre", year == 2022 ~ "2022",
                            year == 2023 ~ "2023"))
pvars <- tribble(~var, ~label, ~d,
                 "p_gas",  "TTF gas (EUR/MWh)",  1,
                 "p_coal", "API2 coal (EUR/t)",  1,
                 "p_eua",  "EUA (EUR/t CO$_2$)", 1)
rows_p <- pmap_chr(pvars, \(var, label, d) {
  x <- prices[[var]]
  row_tex(label, cell(x[prices$period %in% "pre"], d), cell(x[prices$period %in% "2022"], d),
          cell(x[prices$period %in% "2023"], d), format(sum(!is.na(x)), big.mark = ","))
})

# Country variables (time-invariant)
cvars <- tribble(~var, ~label, ~scale, ~d,
                 "G",   "$G_i$: gas share of generation, 2017--19 (\\%)",       100, 1,
                 "Cap", "$\\mathit{Cap}_i$: dirtier-than-gas capacity (\\%)",  100, 1,
                 "E",   "$E_i$: exposure to Russian gas",                       1,   3)
rows_c <- pmap_chr(cvars, \(var, label, scale, d) {
  x <- ctry[[var]] * scale
  row_tex(label, paste0(fmt(mean(x, na.rm = TRUE), d), " (", fmt(sd(x, na.rm = TRUE), d), ")"),
          paste0("[", fmt(min(x, na.rm = TRUE), d), ", ", fmt(max(x, na.rm = TRUE), d), "]"),
          "", sum(!is.na(x)))
})

write_tabular(c(
  "\\begin{tabular}{l ccc r}",
  "\\toprule",
  row_tex("", "2017--2019", "2022", "2023", "N"),
  "\\midrule",
  "\\multicolumn{5}{l}{\\textit{Panel A: Country-day variables, mean (SD)}} \\\\[2pt]",
  rows_a,
  "\\midrule",
  "\\multicolumn{5}{l}{\\textit{Panel B: Market prices, one value per day, mean (SD)}} \\\\[2pt]",
  rows_p,
  "\\midrule",
  "\\multicolumn{5}{l}{\\textit{Panel C: Country variables, mean (SD) and [min, max]}} \\\\[2pt]",
  rows_c,
  "\\bottomrule",
  "\\end{tabular}"
), "tab_summary_daily.tex")

################################################################################
# 4. Figures
################################################################################
# ---- 4.1 G_i against Cap_i ---------------------------------------------------
# Dashed lines: sample medians (the group split of robustness spec C)
med_G <- median(ctry$G, na.rm = TRUE); med_C <- median(ctry$Cap, na.rm = TRUE)
r_gc  <- cor(ctry$G, ctry$Cap, use = "complete.obs")
hh    <- ctry |> filter(G > med_G, Cap > med_C)

p_gc <- ggplot(ctry, aes(G, Cap)) +
  geom_vline(xintercept = med_G, colour = th_col$ink3, linewidth = 0.35, linetype = "dashed") +
  geom_hline(yintercept = med_C, colour = th_col$ink3, linewidth = 0.35, linetype = "dashed") +
  geom_point(aes(colour = G > med_G & Cap > med_C), size = 2.3, show.legend = FALSE) +
  geom_text_repel(aes(label = iso_3_code), size = 2.8, family = th_font, colour = th_col$ink2,
                  min.segment.length = 0.2, segment.colour = "#bbbbbb", max.overlaps = 40, seed = 1) +
  scale_colour_manual(values = c(`FALSE` = th_group_cols[["Low"]], `TRUE` = th_focal)) +
  scale_x_continuous(labels = scales::percent, limits = c(0, NA), expand = expansion(mult = c(0.01, 0.04))) +
  scale_y_continuous(labels = scales::percent, limits = c(0, NA), expand = expansion(mult = c(0.01, 0.04))) +
  labs(title = "Gas dependence and switching capacity",
       subtitle = sprintf("Gas share of generation G_i against dirtier-than-gas capacity share Cap_i, 2017–2019; dashed: medians; ochre: above both medians (n = %d); correlation %.2f",
                          nrow(hh), r_gc),
       caption = sprintf("Daily sample, %d countries. Sources: Eurostat nrg_bal_peh, nrg_inf_epc, ENTSO-E (GBR, CHE capacity), Ember.", nrow(ctry)),
       x = expression("Gas share of generation " * G[i]),
       y = expression("Dirtier-than-gas capacity share " * Cap[i])) +
  theme_thesis()
save_thesis(p_gc, "g_vs_cap", width = 6.5, height = 5, dir = dir_desc)

# ---- 4.2 Fuel switch: spread and share of days with gas dearer -----------------
roll <- function(x, k) as.numeric(stats::filter(x, rep(1 / k, k), sides = 2))
sp_day <- dp |> group_by(date) |>
  summarise(med = median(spread, na.rm = TRUE), lo = quantile(spread, 0.1, na.rm = TRUE),
            hi = quantile(spread, 0.9, na.rm = TRUE), .groups = "drop") |>
  arrange(date) |> mutate(med7 = roll(med, 7))
pA <- ggplot(sp_day, aes(date)) +
  geom_hline(yintercept = 0, colour = th_col$ink3, linewidth = 0.35) +
  geom_ribbon(aes(ymin = lo, ymax = hi), fill = th_col$shade) +
  geom_line(aes(y = med7), colour = th_col$line, linewidth = 0.5, na.rm = TRUE) +
  layer_invasion() +
  scale_x_date(date_breaks = "2 years", date_labels = "%Y", expand = expansion(mult = 0.01)) +
  labs(title = "A  Spread between the marginal costs of gas and hard coal",
       subtitle = "EUR/MWh_el; median over countries (7-day mean), band: 10th–90th percentile; above 0: gas dearer",
       x = NULL, y = NULL) +
  theme_thesis(grid = "y")

sw_year <- dp |> group_by(iso_3_code, year) |>
  summarise(share = mean(gas_dearer, na.rm = TRUE), .groups = "drop")
sw_mean <- sw_year |> group_by(year) |> summarise(share = mean(share), .groups = "drop")
pB <- ggplot(sw_year, aes(year, share)) +
  geom_point(colour = th_group_cols[["Low"]], size = 1.2,
             position = position_jitter(width = 0.15, height = 0, seed = 1)) +
  geom_line(data = sw_mean, colour = th_col$line, linewidth = 0.6) +
  geom_point(data = sw_mean, colour = th_col$line, size = 1.8) +
  scale_x_continuous(breaks = 2015:2024) +
  scale_y_continuous(labels = scales::percent, limits = c(0, 1)) +
  labs(title = "B  Share of days on which gas is dearer than coal",
       subtitle = "Dots: countries (efficiencies differ by country); line: mean over countries",
       x = NULL, y = NULL) +
  theme_thesis(grid = "y")
p_sw <- (pA / pB) + plot_annotation(
  title = "When gas was dearer than coal",
  caption = "Marginal costs as Liebensteiner & Kimani (2026): fuel price / efficiency + EUA × emission factor / efficiency. Sources: investing.com (TTF, API2, EUA), ECB, Eurostat.")
save_thesis(p_sw, "switch_by_year", width = 6.5, height = 6.5, dir = dir_desc)

# ---- 4.3 Generation-weighted CI by year, high vs low G_i -------------------------
# XKX has no G_i: in "All countries" only, not in a group
ci_year <- du |>
  filter(!is.na(gas_share_gen_pre)) |>
  mutate(G_group = if_else(gas_share_gen_pre > med_G, "Above-median G", "Below-median G")) |>
  group_by(year, G_group) |>
  summarise(ci = sum(emis_kt) / sum(gen_twh), .groups = "drop") |>
  bind_rows(du |> group_by(year) |> summarise(ci = sum(emis_kt) / sum(gen_twh), .groups = "drop") |>
              mutate(G_group = "All countries"))
p_ci <- ggplot(ci_year, aes(year, ci, colour = G_group)) +
  geom_line(linewidth = 0.6) + geom_point(size = 1.6) +
  geom_vline(xintercept = 2022, colour = th_col$ink3, linewidth = 0.3, linetype = "dotted") +
  scale_colour_manual(values = c("All countries" = th_col$line,
                                 "Above-median G" = th_focal,
                                 "Below-median G" = th_group_cols[["Medium"]]), name = NULL) +
  scale_x_continuous(breaks = 2015:2024) +
  scale_y_continuous(limits = c(0, NA), expand = expansion(mult = c(0, 0.05))) +
  labs(title = "Carbon intensity of generation by year",
       subtitle = "gCO2e/kWh, generation-weighted (sum of emissions / sum of generation); groups: median of G_i",
       caption = "Complete days only. Sources: ENTSO-E, NESO, EPİAŞ, NED.nl; Ember life-cycle emission factors.",
       x = NULL, y = NULL) +
  theme_thesis(grid = "y") + legend_inside(0.98, 0.98)
save_thesis(p_ci, "ci_by_year", width = 6.5, height = 4, dir = dir_desc)

################################################################################
# 5. Numbers for the text
################################################################################
ci_all <- ci_year |> filter(G_group == "All countries") |> arrange(year)
sw_all <- sw_mean |> arrange(year)
nums <- tribble(
  ~item, ~value,
  "Countries / country-days used (complete days with CI)",
    sprintf("%d / %s", n_distinct(du$iso_3_code), format(nrow(du), big.mark = ",")),
  "Country-days in the panel / dropped as incomplete",
    sprintf("%s / %s", format(nrow(d), big.mark = ","), format(sum(!d$use), big.mark = ",")),
  "Daily CI: mean / median / SD / min / max",
    with(du, sprintf("%.0f / %.0f / %.0f / %.0f / %.0f", mean(ci), median(ci), sd(ci), min(ci), max(ci))),
  "Generation-weighted CI by year",
    paste(sprintf("%d %.0f", ci_all$year, ci_all$ci), collapse = " · "),
  "Share of days gas dearer than coal, mean over countries, by year",
    paste(sprintf("%d %.0f%%", sw_all$year, 100 * sw_all$share), collapse = " · "),
  "Correlation G_i and Cap_i", sprintf("%.2f", r_gc),
  "Medians G_i / Cap_i", sprintf("%.1f%% / %.1f%%", 100 * med_G, 100 * med_C),
  "Above both medians (high G, high Cap)", paste(hh$iso_3_code, collapse = ", "),
  "CI change 2022 vs 2017-19, largest rises",
    paste(with(ctry |> arrange(desc(d_ci)) |> head(5), sprintf("%s %+.0f", iso_3_code, d_ci)), collapse = "; "),
  "CI change 2022 vs 2017-19, largest falls",
    paste(with(ctry |> arrange(d_ci) |> head(5), sprintf("%s %+.0f", iso_3_code, d_ci)), collapse = "; "),
  "Net imports > 30% of demand, 2017-2019",
    paste(with(ctry |> filter(netimp_pre > 0.30) |> arrange(desc(netimp_pre)),
               sprintf("%s %.0f%%", iso_3_code, 100 * netimp_pre)), collapse = "; "),
  "Countries with < 95% usable days", paste(with(ctry |> filter(cov < 0.95),
               sprintf("%s %.0f%%", iso_3_code, 100 * cov)), collapse = "; ")
)
write.csv(nums, file.path(dir_tab, "numbers_for_text_daily.csv"), row.names = FALSE, fileEncoding = "UTF-8")
print(nums, n = Inf, width = Inf)

################################################################################
# 6. Table notes
################################################################################
write_table_notes(
  "tab_country_daily", dir_tab, label = "tab:country_daily",
  placement = "Main text or appendix (one row per country)", size = "small",
  caption = "Country characteristics in the daily sample",
  notes = paste0(
    nrow(ctry), " countries, sorted by $G_i$. ",
    "$G_i$: gas share of gross electricity generation, 2017--2019 (Eurostat). ",
    "$\\mathit{Cap}_i$: share of fossil capacity dirtier than gas (coal, lignite, oil shale, peat, oil, solid multi-fuel) in total capacity, 2017--2019. ",
    "$\\mathit{RU}_i$: Russian share of gas supply (network solved on physical flows); $E_i = \\mathit{RU}_i \\times G_i$. ",
    "CI: generation-weighted carbon intensity from daily ENTSO-E generation and Ember life-cycle emission factors, complete days only. ",
    "Net imp.: net electricity imports in \\% of demand (ENTSO-E load and physical flows), 2017--2019. ",
    "Gas dearer: share of days in 2022 on which the marginal cost of gas exceeds that of hard coal. ",
    "Days used: complete days with a CI value in \\% of days from the country's first to last day. ",
    "$^{\\mathrm{a}}$~$G_i$ from Ember. $^{\\mathrm{b}}$~$\\mathit{Cap}_i$ from ENTSO-E. ",
    "$^{\\mathrm{c}}$~Daily data start after 2017."))

write_table_notes(
  "tab_summary_daily", dir_tab, label = "tab:summary_daily",
  placement = "Main text, section 3.8",
  caption = "Summary statistics of the daily panel",
  notes = paste0(
    "Panel A: country-days with complete generation data (", format(nrow(du), big.mark = ","),
    " in 2015--2024); N counts all years. Demand and net imports only on days with 24 hours of load data. ",
    "Panel B: front-month closing prices, one value per calendar day (last close carried forward). ",
    "Panel C: one value per country. ",
    "Sources: ENTSO-E, NESO, EPİAŞ, NED.nl, Ember, ERA5 (C3S), investing.com, ECB, Eurostat."))

################################################################################
# 7. Production- vs consumption-based CI (16 Dec 2026)
################################################################################
# ci_cons from 2_build/28_daily_load_flows.R section 4b: own emissions plus
# imports valued at the direct neighbour's daily CI, over generation plus
# imports. PLACEHOLDERS there: imports from outside the daily panel (UKR,
# BLR, RUS, ALB, MDA, MLT) left out; neighbour's incomplete days take its
# monthly CI. Outputs:
#   output/tables/descriptives/tab_ci_gen_vs_cons.tex
#   output/figures/descriptives/ci_gen_vs_cons_pre.pdf       levels 2017-19
#   output/figures/descriptives/ci_gen_vs_cons_change.pdf    change 2022 vs 2017-19
#   output/figures/descriptives/ci_gen_vs_cons_series.pdf    30-day means, all countries

cc <- du |>
  group_by(iso_3_code, geo, period) |>
  summarise(ci_gen  = sum(emis_kt) / sum(gen_twh),
            ci_cons = sum(emis_kt + imp_emis_kt) / sum(gen_twh + imp_panel_twh),
            imp_sh  = sum(imp_panel_twh) / sum(gen_twh + imp_panel_twh),
            out_sh  = sum(imp_outside_twh) / sum(gen_twh + imp_panel_twh + imp_outside_twh),
            .groups = "drop") |>
  filter(!is.na(period))
cw <- cc |> pivot_wider(names_from = period, values_from = c(ci_gen, ci_cons, imp_sh, out_sh)) |>
  mutate(d_gen  = ci_gen_2022 - ci_gen_pre,
         d_cons = ci_cons_2022 - ci_cons_pre,
         gap_pre = ci_cons_pre - ci_gen_pre) |>
  arrange(desc(imp_sh_pre))

# ---- 7.1 Table ------------------------------------------------------------------
# a: imports from outside the daily panel > 5 % of supply (2017-19), not valued
cc_rows <- vapply(seq_len(nrow(cw)), \(k) {
  r <- cw[k, ]
  row_tex(paste0(tex_escape(r$geo), sup(if (isTRUE(r$out_sh_pre > 0.05)) "a")),
          fmt_pct(r$imp_sh_pre),
          fmt(r$ci_gen_pre, 0), fmt(r$ci_cons_pre, 0),
          fmt(r$ci_gen_2022, 0), fmt(r$ci_cons_2022, 0),
          fmt(r$d_gen, 0), fmt(r$d_cons, 0))
}, character(1))
write_tabular(c(
  "\\begin{tabular}{l r rr rr rr}",
  "\\toprule",
  " & Imports & \\multicolumn{2}{c}{2017--2019} & \\multicolumn{2}{c}{2022} & \\multicolumn{2}{c}{Change 2022} \\\\",
  "\\cmidrule(lr){3-4} \\cmidrule(lr){5-6} \\cmidrule(lr){7-8}",
  row_tex("Country", "(\\% supply)", "Gen.", "Cons.", "Gen.", "Cons.", "Gen.", "Cons."),
  "\\midrule", cc_rows, "\\bottomrule", "\\end{tabular}"
), "tab_ci_gen_vs_cons.tex")

# ---- 7.2 Levels 2017-19: scatter with 45-degree line -----------------------------
lab_big <- cw |> mutate(big = abs(gap_pre) > 40)
p_lv <- ggplot(lab_big, aes(ci_gen_pre, ci_cons_pre)) +
  geom_abline(slope = 1, intercept = 0, colour = th_col$ink3, linewidth = 0.35, linetype = "dashed") +
  geom_point(aes(size = imp_sh_pre), colour = th_group_cols[["Medium"]], alpha = 0.8) +
  geom_text_repel(aes(label = iso_3_code, fontface = ifelse(big, "bold", "plain")),
                  size = 2.8, family = th_font, colour = th_col$ink2,
                  min.segment.length = 0.2, segment.colour = "#bbbbbb", max.overlaps = 40, seed = 1) +
  scale_size_area(max_size = 5, labels = scales::percent, name = "Imports\n(% of supply)") +
  coord_equal(xlim = c(0, 900), ylim = c(0, 900)) +
  labs(title = "Production- vs consumption-based carbon intensity, 2017–2019",
       subtitle = "gCO2e/kWh; dashed: 45-degree line; above: imports dirtier than own generation; bold: gap above 40",
       caption = "Consumption-based: imports valued at the exporting neighbour's daily CI (no transit tracing). Imports from outside the panel (UKR, BLR, RUS, ALB, MDA, MLT) not valued. Sources: ENTSO-E, Ember.",
       x = "Production-based CI", y = "Consumption-based CI") +
  theme_thesis() + legend_inside(0.98, 0.02)
save_thesis(p_lv, "ci_gen_vs_cons_pre", width = 6, height = 6, dir = dir_desc)

# ---- 7.3 Change 2022 vs 2017-19: dumbbell --------------------------------------------
ch <- cw |> filter(!is.na(d_gen), !is.na(d_cons)) |>
  mutate(geo = reorder(geo, d_gen)) |>
  select(geo, d_gen, d_cons) |>
  pivot_longer(-geo, names_to = "measure", values_to = "d") |>
  mutate(measure = recode(measure, d_gen = "Production-based", d_cons = "Consumption-based"))
p_ch <- ggplot(ch, aes(d, geo)) +
  geom_vline(xintercept = 0, colour = th_col$ink3, linewidth = 0.35) +
  geom_line(aes(group = geo), colour = "#cccccc", linewidth = 0.6) +
  geom_point(aes(colour = measure), size = 2) +
  scale_colour_manual(values = c("Production-based" = th_col$line, "Consumption-based" = th_focal), name = NULL) +
  labs(title = "Change in carbon intensity, 2022 vs 2017–2019",
       subtitle = "gCO2e/kWh; sorted by the production-based change",
       caption = "Complete days only. Sources: ENTSO-E, Ember.",
       x = NULL, y = NULL) +
  theme_thesis(grid = "x") + legend_inside(0.98, 0.02)
save_thesis(p_ch, "ci_gen_vs_cons_change", width = 6.5, height = 7.5, dir = dir_desc)

# ---- 7.4 Time series, all countries (30-day centred means) ------------------------
ser <- du |>
  arrange(iso_3_code, date) |>
  group_by(iso_3_code) |>
  mutate(e = roll(emis_kt, 30), g = roll(gen_twh, 30),
         ei = roll(emis_kt + imp_emis_kt, 30), gi = roll(gen_twh + imp_panel_twh, 30),
         `Production-based` = e / g, `Consumption-based` = ei / gi) |>
  ungroup() |>
  select(iso_3_code, date, `Production-based`, `Consumption-based`) |>
  pivot_longer(-c(iso_3_code, date), names_to = "measure", values_to = "ci") |>
  mutate(iso_3_code = factor(iso_3_code, levels = cw$iso_3_code))   # sorted by import share
p_ser <- ggplot(ser, aes(date, ci, colour = measure)) +
  geom_vline(xintercept = as.Date("2022-02-24"), colour = th_col$ink3, linewidth = 0.25, linetype = "dashed") +
  geom_line(linewidth = 0.3, na.rm = TRUE) +
  facet_wrap(~ iso_3_code, ncol = 5, scales = "free_y") +
  scale_colour_manual(values = c("Production-based" = th_col$line, "Consumption-based" = th_focal), name = NULL) +
  scale_x_date(breaks = as.Date(c("2016-01-01", "2020-01-01", "2024-01-01")), date_labels = "%Y") +
  scale_y_continuous(limits = c(0, NA), expand = expansion(mult = c(0, 0.05))) +
  labs(title = "Production- and consumption-based carbon intensity, daily data",
       subtitle = "gCO2e/kWh, 30-day centred means; panels sorted by the import share of supply 2017–2019 (highest first)",
       caption = "Consumption-based: imports valued at the exporting neighbour's daily CI. Sources: ENTSO-E, Ember.",
       x = NULL, y = NULL) +
  theme_thesis(grid = "y") + theme(legend.position = "top", strip.text = element_text(size = 8),
                                    axis.text = element_text(size = 6.5))
save_thesis(p_ser, "ci_gen_vs_cons_series", width = 7.5, height = 10, dir = dir_desc)

# ---- 7.5 Numbers and table notes ----------------------------------------------------
w_all <- du |> group_by(year) |>
  summarise(gen = sum(emis_kt) / sum(gen_twh),
            cons = sum(emis_kt + imp_emis_kt) / sum(gen_twh + imp_panel_twh), .groups = "drop")
nums_cc <- tribble(
  ~item, ~value,
  "Correlation CI gen vs cons across countries, 2017-19", sprintf("%.2f", cor(cw$ci_gen_pre, cw$ci_cons_pre, use = "complete.obs")),
  "Mean absolute gap cons - gen, 2017-19 (g/kWh)", sprintf("%.0f", mean(abs(cw$gap_pre), na.rm = TRUE)),
  "Largest positive gaps 2017-19 (cons > gen)",
    paste(with(cw |> arrange(desc(gap_pre)) |> head(5), sprintf("%s %+.0f", iso_3_code, gap_pre)), collapse = "; "),
  "Largest negative gaps 2017-19 (cons < gen)",
    paste(with(cw |> arrange(gap_pre) |> head(5), sprintf("%s %+.0f", iso_3_code, gap_pre)), collapse = "; "),
  "Correlation of the 2022 change, gen vs cons", sprintf("%.2f", cor(cw$d_gen, cw$d_cons, use = "complete.obs")),
  "Countries where the 2022 change differs in sign",
    paste(with(cw |> filter(sign(d_gen) != sign(d_cons)), sprintf("%s (%+.0f / %+.0f)", iso_3_code, d_gen, d_cons)), collapse = "; "),
  "Panel-wide CI by year, gen / cons (complete days)",
    paste(sprintf("%d %.0f/%.0f", w_all$year, w_all$gen, w_all$cons), collapse = " · "),
  "Imports from outside the panel > 5% of supply, 2017-19 (not valued)",
    paste(with(cw |> filter(out_sh_pre > 0.05) |> arrange(desc(out_sh_pre)), sprintf("%s %.0f%%", iso_3_code, 100 * out_sh_pre)), collapse = "; ")
)
write.csv(nums_cc, file.path(dir_tab, "numbers_for_text_ci_cons.csv"), row.names = FALSE, fileEncoding = "UTF-8")
print(nums_cc, n = Inf, width = Inf)

write_table_notes(
  "tab_ci_gen_vs_cons", dir_tab, label = "tab:ci_gen_vs_cons",
  placement = "Data chapter (3.1) or appendix", size = "small",
  caption = "Production- and consumption-based carbon intensity",
  notes = paste0(
    "gCO$_2$e/kWh, generation-weighted over complete days; sorted by the import share. ",
    "Gen.: production-based CI (own generation). Cons.: consumption-based CI, ",
    "$(\\mathrm{Emis}_{it} + \\sum_j M_{ji,t}\\,\\mathrm{CI}_{jt}) / (\\mathrm{Gen}_{it} + \\sum_j M_{ji,t})$, ",
    "with $M_{ji,t}$ the physical flow from neighbour $j$ (ENTSO-E) and $\\mathrm{CI}_{jt}$ the neighbour's production-based daily CI (no transit tracing). ",
    "Imports: gross imports from panel neighbours in \\% of generation plus these imports, 2017--2019. ",
    "$^{\\mathrm{a}}$~Imports from outside the panel (Ukraine, Belarus, Russia, Albania, Moldova, Malta) above 5\\,\\% of supply; not included. ",
    "Sources: ENTSO-E, NESO, EPİAŞ, NED.nl, Ember."))

################################################################################
# 8. Appendix table: plant efficiencies rho used in the marginal costs (20 Dec 2026)
################################################################################
# One fixed value per country and fuel (2_build/23_efficiency.R, rule of 7 Dec
# 2026). Countries of the daily panel only (the ones with marginal costs).
# rho varies by year for L&K values (Table A2, 2015-2024); shown as min--max.
eff_y <- readRDS(file.path(dir_processed, "efficiency.rds")) |>
  filter(fuel %in% c("gas", "hard_coal"), iso_3_code %in% unique(dp$iso_3_code))
eff <- eff_y |>
  group_by(iso_3_code, fuel, rho_source, coverage) |>
  summarise(rho_lo = min(rho), rho_hi = max(rho), .groups = "drop")
stopifnot(!anyDuplicated(eff[c("iso_3_code", "fuel")]))
fmt_range <- function(lo, hi) if (round(lo, 3) == round(hi, 3)) fmt(lo, 3) else paste0(fmt(lo, 3), "--", fmt(hi, 3))
lk_mean_rng <- eff_y |> group_by(fuel) |>
  summarise(txt = fmt_range(min(rho_lk_mean), max(rho_lk_mean))) |> tibble::deframe()

src_lab <- c(eurostat = "Eurostat", lk_country = "L\\&K", lk_mean = "L\\&K mean")
eff_wide <- eff |>
  mutate(rho = mapply(fmt_range, rho_lo, rho_hi)) |>
  select(iso_3_code, fuel, rho, rho_source, coverage) |>
  pivot_wider(names_from = fuel, values_from = c(rho, rho_source, coverage)) |>
  left_join(geo, by = "iso_3_code") |>
  arrange(geo)
stopifnot(nrow(eff_wide) == n_distinct(dp$iso_3_code), !anyNA(eff_wide$rho_gas),
          !anyNA(eff_wide$rho_hard_coal))

eff_rows <- vapply(seq_len(nrow(eff_wide)), \(k) {
  r <- eff_wide[k, ]
  row_tex(tex_escape(r$geo),
          r$rho_gas, src_lab[[r$rho_source_gas]], fmt_pct(r$coverage_gas),
          r$rho_hard_coal, src_lab[[r$rho_source_hard_coal]], fmt_pct(r$coverage_hard_coal))
}, character(1))

write_tabular(c(
  "\\begin{tabular}{l rlr rlr}",
  "\\toprule",
  " & \\multicolumn{3}{c}{Natural gas} & \\multicolumn{3}{c}{Hard coal} \\\\",
  "\\cmidrule(lr){2-4} \\cmidrule(lr){5-7}",
  row_tex("Country", "$\\rho$", "Source", "Cov. (\\%)", "$\\rho$", "Source", "Cov. (\\%)"),
  "\\midrule",
  eff_rows,
  "\\bottomrule",
  "\\end{tabular}"
), "tab_efficiency.tex")

n_src <- eff |> count(fuel, rho_source) |> tidyr::complete(fuel, rho_source, fill = list(n = 0L))
n_of  <- function(f, s) n_src$n[n_src$fuel == f & n_src$rho_source == s]

write_table_notes(
  "tab_efficiency", dir_tab, label = "tab:efficiency",
  placement = "Appendix (referred to in section 3.4, marginal costs)", size = "small",
  caption = "Plant efficiencies used in the marginal costs",
  notes = paste0(
    "$\\rho$: electrical efficiency (electricity output over fuel input) by country, fuel and year, ",
    "entering $MC_{f,i,t} = (p_{f,t} + \\eta_f\\,p^{EUA}_t)/\\rho_{f,i,y(t)}$; ranges show the lowest and highest value over 2015--2024. ",
    "L\\&K: annual capacity-weighted values of Liebensteiner and Kimani (2026, Table A2), used where available (Czechia, Germany, Ireland, Italy, the Netherlands, Poland); ",
    "they change only when plants come online or retire. ",
    "Otherwise Eurostat: gross electricity production over fuel input of main-activity electricity-only plants (nrg\\_bal\\_peh GEP\\_MAPE, nrg\\_bal\\_c TI\\_EHG\\_MAPE\\_E), ",
    "summed over 2017--2019 and fixed for all years, used if these plants produce at least 50\\,\\% of the fuel's electricity (Cov.) and at least 1\\,TWh per year; ",
    "else the annual mean of the six L\\&K countries (L\\&K mean: gas ", lk_mean_rng[["gas"]],
    ", hard coal ", lk_mean_rng[["hard_coal"]], "). ",
    "Cov.: share of the fuel's electricity from electricity-only plants, 2017--2019; -- if Eurostat reports none. ",
    "Sources of $\\rho$: gas ", n_of("gas", "eurostat"), " Eurostat, ", n_of("gas", "lk_country"), " L\\&K, ",
    n_of("gas", "lk_mean"), " L\\&K mean; hard coal ", n_of("hard_coal", "eurostat"), " Eurostat, ",
    n_of("hard_coal", "lk_country"), " L\\&K, ", n_of("hard_coal", "lk_mean"), " L\\&K mean. ",
    "Eurostat values are fixed pre-war because realised efficiencies respond to dispatch. Malta is not in the daily sample. ",
    "Sources: Eurostat, Liebensteiner and Kimani (2026)."))

################################################################################
# 9. Appendix table: our Eurostat efficiencies vs Liebensteiner & Kimani (20 Dec 2026)
################################################################################
# L&K (2026, Table A2) assign engineering efficiencies by fuel, turbine type and
# vintage (their Table A1) to Platts PowerVision units, capacity-weighted. Ours
# are realised: Eurostat output / input of electricity-only plants. Compared for
# the six L&K countries, 2017-2019 means, whether or not our rule uses the
# Eurostat value. Second part: agreement of the daily switch (gas dearer than
# hard coal) computed with each set of efficiencies, same prices.
lk_cmp <- readRDS(file.path(dir_processed, "efficiency.rds")) |>
  filter(!is.na(rho_lk_country_1719)) |>
  distinct(iso_3_code, fuel, lk = rho_lk_country_1719, es = rho_eurostat, cov = coverage)
stopifnot(!anyDuplicated(lk_cmp[c("iso_3_code", "fuel")]))
eta_gas_tc  <- 0.2008   # tCO2/MWh_th, as in 2_build/25_marginal_costs.R
eta_coal_tc <- 0.3382

rho_sw <- lk_cmp |>
  filter(fuel != "lignite") |>
  mutate(es = coalesce(es, lk)) |>                      # POL: no Eurostat value -> same as L&K
  select(iso_3_code, fuel, lk, es) |>
  pivot_wider(names_from = fuel, values_from = c(lk, es))
sw <- readRDS(file.path(dir_processed, "mc_daily.rds")) |>
  filter(iso_3_code %in% rho_sw$iso_3_code, !is.na(p_gas)) |>
  left_join(rho_sw, by = "iso_3_code") |>
  mutate(cg = p_gas + eta_gas_tc * p_eua, cc = p_coal + eta_coal_tc * p_eua,
         d_lk = cg / lk_gas > cc / lk_hard_coal,
         d_es = cg / es_gas > cc / es_hard_coal) |>
  group_by(iso_3_code) |>
  summarise(agree_all  = mean(d_lk == d_es),
            agree_2022 = mean((d_lk == d_es)[year(date) == 2022]),
            sh_lk = mean(d_lk), sh_es = mean(d_es), .groups = "drop")
write.csv(lk_cmp |> mutate(diff = es - lk) |> left_join(sw, by = "iso_3_code"),
          file.path(dir_tables, "checks", "efficiency_vs_lk_daily.csv"), row.names = FALSE)

cell_lk <- function(cc, f) {
  r <- lk_cmp[lk_cmp$iso_3_code == cc & lk_cmp$fuel == f, ]
  if (nrow(r) == 0) return(c("--", "--"))
  c(fmt(r$lk, 3), fmt(r$es, 3))
}
lk_rows <- vapply(sort(unique(lk_cmp$iso_3_code)), \(cc) {
  s <- sw[sw$iso_3_code == cc, ]
  row_tex(tex_escape(geo$geo[geo$iso_3_code == cc]),
          cell_lk(cc, "gas"), cell_lk(cc, "hard_coal"), cell_lk(cc, "lignite"),
          fmt_pct(s$agree_all), fmt_pct(s$agree_2022))
}, character(1))

d_all <- lk_cmp$es - lk_cmp$lk
d_by  <- tapply(d_all, lk_cmp$fuel, \(x) mean(x, na.rm = TRUE))
write_tabular(c(
  "\\begin{tabular}{l rr rr rr rr}",
  "\\toprule",
  " & \\multicolumn{2}{c}{Natural gas} & \\multicolumn{2}{c}{Hard coal} & \\multicolumn{2}{c}{Lignite} & \\multicolumn{2}{c}{Same switch (\\%)} \\\\",
  "\\cmidrule(lr){2-3} \\cmidrule(lr){4-5} \\cmidrule(lr){6-7} \\cmidrule(lr){8-9}",
  row_tex("Country", "L\\&K", "Eurostat", "L\\&K", "Eurostat", "L\\&K", "Eurostat", "2015--24", "2022"),
  "\\midrule",
  lk_rows,
  "\\midrule",
  row_tex("Mean difference", "", sprintf("%+.3f", d_by[["gas"]]), "", sprintf("%+.3f", d_by[["hard_coal"]]),
          "", sprintf("%+.3f", d_by[["lignite"]]), "", ""),
  "\\bottomrule",
  "\\end{tabular}"
), "tab_efficiency_vs_lk.tex")

write_table_notes(
  "tab_efficiency_vs_lk", dir_tab, label = "tab:efficiency_vs_lk",
  placement = "Appendix, next to tab:efficiency", size = "small",
  caption = "Plant efficiencies: Eurostat (this thesis) vs.\\ Liebensteiner and Kimani (2026)",
  notes = paste0(
    "Mean of 2017--2019. L\\&K: capacity-weighted engineering efficiencies by fuel, turbine type and vintage (Platts PowerVision; Liebensteiner and Kimani 2026, Tables A1--A2). ",
    "Eurostat: realised efficiency, gross electricity production over fuel input of main-activity electricity-only plants (nrg\\_bal\\_peh, nrg\\_bal\\_c). ",
    "For these six countries the marginal costs use the annual L\\&K values (Table~\\ref{tab:efficiency}); Eurostat values are used only for countries without an L\\&K value, so the comparison shows how close the two sources are where both exist. ",
    "Mean absolute difference over all ", sum(!is.na(d_all)), " pairs: ", fmt(mean(abs(d_all), na.rm = TRUE), 3), ". ",
    "-- : no Eurostat value (Poland: almost all gas and hard coal power from CHP plants) or no such plants (lignite in Ireland and the Netherlands). ",
    "Same switch: share of days on which the indicator $\\mathbb{1}(MC_{\\text{gas}} > MC_{\\text{coal}})$ is identical under both sets of efficiencies (same daily prices; Poland identical by construction). ",
    "Sources: Eurostat, Liebensteiner and Kimani (2026)."))
