################################################################################
# Master's thesis: Russian gas exposure and carbon intensity of electricity
# Script: 3_describe/35_data_chapter_tables.R
# Purpose: Tables, figures and in-text numbers for the data chapter
#          (style: code/theme_thesis.R)
#
# Input:  data/processed/final_panel.rds (2_build/22_monthly_panel.R)
# Output: output/tables/descriptives/tab_exposure_by_country.tex
#         output/tables/descriptives/tab_summary_stats.tex
#         output/tables/descriptives/tab_samples.tex
#         output/tables/descriptives/numbers_for_text.csv
#         output/figures/descriptives/exposure_by_country.pdf
#         output/figures/descriptives/ru_share_vs_gas_share.pdf
#         output/figures/descriptives/ru_share_flows_vs_eurostat.pdf
#
# Tables are written as bare tabular environments (booktabs): the caption,
# label and notes go into the LaTeX table environment in Overleaf, e.g.
#   \begin{table}\centering\caption{...}\label{tab:exposure}
#     \input{output/tables/descriptives/tab_exposure_by_country}
#     \begin{minipage}{\linewidth}\footnotesize Notes: ...\end{minipage}
#   \end{table}
# Needs \usepackage{booktabs, amssymb} in the preamble.
#
# Definitions used throughout:
#   Main sample   main_sample (35 countries), estimation period 2015-2024
#   Pre / post    Jan 2015 - Feb 2022 / Mar 2022 - Dec 2024 (the invasion on
#                 24 Feb 2022 counts as pre for these descriptives)
#   Exposure      E_i = RU_i x G_i, base period 2017-2019 (exposure_flow)
#   Groups        thirds of E_i in the main sample (as in 3_describe/34_russian_exposure_figures.R)
################################################################################

source("code/00_setup.R")
source("code/theme_thesis.R")
library(ggrepel)

panel <- readRDS(file.path(dir_processed, "final_panel.rds"))

dir_tab  <- file.path(dir_tables, "descriptives")
dir.create(dir_tab, recursive = TRUE, showWarnings = FALSE)
dir_desc <- fig_dir("descriptives")

post_start <- as.Date("2022-03-01")
base_years <- base_periods$main$years                      # 2017-2019

# Country-month data of the main sample in the estimation period
pm <- panel |>
  filter(main_sample, main_period) |>
  mutate(post = date >= post_start,
         net_imp_share = generation_t_wh_net_imports / generation_t_wh_demand)


################################################################################
# 0. LaTeX helpers
################################################################################

tex_escape <- function(x) gsub("&", "\\\\&", x)
fmt <- function(x, d = 2) ifelse(is.na(x), "--", formatC(x, format = "f", digits = d, big.mark = ","))
fmt_pct <- function(x, d = 0) ifelse(is.na(x), "--", formatC(100 * x, format = "f", digits = d))

write_tabular <- function(lines, file) {
  writeLines(enc2utf8(lines), file.path(dir_tab, file), useBytes = TRUE)
  cat("Written:", file.path(dir_tab, file), "\n")
}

row_tex <- function(...) paste0(paste(c(...), collapse = " & "), " \\\\")


################################################################################
# 1. Country-level data (one row per main-sample country)
################################################################################

ctry <- pm |>
  group_by(iso_3_code, geo) |>
  summarise(
    E        = first(exposure_flow),
    ru_flow  = first(ru_sup_flow_pre),
    ru_es    = first(ru_sup_eurostat_pre),
    G        = first(gas_share_gen_pre),
    coal_pre = first(coal_share_gen_pre),
    ren_pre  = first(ren_share_gen_pre),
    ci_pre   = mean(ci_gen[year %in% base_years], na.rm = TRUE),
    ci_2023  = mean(ci_gen[year == 2023], na.rm = TRUE),
    n_pre    = first(n_months_pre),
    # share of 2017-2019 gas import volume that comes from imputed flows
    imputed  = {
      w <- year %in% base_years & !is.na(flow_imputed_share_m) & !is.na(gas_import_mcm_m)
      if (sum(gas_import_mcm_m[w]) > 0)
        sum(flow_imputed_share_m[w] * gas_import_mcm_m[w]) / sum(gas_import_mcm_m[w]) else NA_real_
    },
    net_imp_pre  = sum(generation_t_wh_net_imports[year %in% base_years], na.rm = TRUE) /
                   sum(generation_t_wh_demand[year %in% base_years], na.rm = TRUE),
    net_imp_all  = sum(generation_t_wh_net_imports, na.rm = TRUE) /
                   sum(generation_t_wh_demand, na.rm = TRUE),
    ru_from_es   = first(ru_flow_filled),
    g_from_ember = first(gen_share_from_ember),
    no_gas_grid  = first(exp_zero_flag),
    short_pre    = first(short_pre),
    eurostat_s   = first(eurostat_sample),
    balanced_s   = first(balanced_sample),
    eu27         = first(eu27),
    .groups = "drop"
  ) |>
  mutate(ci_pre = ifelse(is.nan(ci_pre), NA, ci_pre),
         ci_2023 = ifelse(is.nan(ci_2023), NA, ci_2023),
         group = cut(E, breaks = quantile(E, c(0, 1/3, 2/3, 1)),
                     labels = names(th_group_cols), include.lowest = TRUE)) |>
  arrange(desc(E), geo)

stopifnot(nrow(ctry) == 35)


################################################################################
# 2. Table: exposure by country
################################################################################
# Superscripts (explain in the LaTeX notes):
#   a  RU_i from the Eurostat formula (no reliable monthly flow data)
#   b  G_i from Ember (no Eurostat value)
#   c  no gas network: E_i = 0 by construction
#   d  fewer than 36 months in 2017-2019

sup <- function(...) {
  s <- c(...)
  if (length(s) == 0) "" else paste0("$^{\\mathrm{", paste(s, collapse = ","), "}}$")
}

exp_rows <- vapply(seq_len(nrow(ctry)), function(k) {
  r <- ctry[k, ]
  marks <- sup(if (r$ru_from_es) "a", if (r$g_from_ember) "b",
               if (r$no_gas_grid) "c", if (r$short_pre) "d")
  row_tex(
    paste0(tex_escape(r$geo), marks),
    fmt(r$E, 3),
    fmt_pct(r$ru_flow),
    if (r$iso_3_code %in% eurostat_from_flow) "--" else fmt_pct(r$ru_es),
    fmt_pct(r$G),
    fmt_pct(r$imputed, 1),
    fmt(r$ci_pre, 0), fmt(r$ci_2023, 0),
    if (r$eurostat_s) "\\checkmark" else "",
    if (r$balanced_s) "\\checkmark" else ""
  )
}, character(1))

write_tabular(c(
  "\\begin{tabular}{l r rr r r rr cc}",
  "\\toprule",
  " & & \\multicolumn{2}{c}{$\\mathit{RU}_i$ (\\%)} & & & \\multicolumn{2}{c}{CI (gCO$_2$e/kWh)} & \\multicolumn{2}{c}{Sample} \\\\",
  "\\cmidrule(lr){3-4} \\cmidrule(lr){7-8} \\cmidrule(lr){9-10}",
  row_tex("Country", "$E_i$", "Flows", "Eurostat", "$G_i$ (\\%)", "Imputed (\\%)",
          "2017--19", "2023", "Eurostat", "Balanced"),
  "\\midrule",
  exp_rows,
  "\\bottomrule",
  "\\end{tabular}"
), "tab_exposure_by_country.tex")


################################################################################
# 3. Table: samples
################################################################################
# Which countries each sample drops, and why

all_iso <- panel |> distinct(iso_3_code, geo, main_sample, eurostat_sample, balanced_sample) |>
  group_by(iso_3_code, geo) |> summarise(across(everything(), any), .groups = "drop")
drop_list <- function(flag) {
  d <- all_iso |> filter(!.data[[flag]]) |> arrange(geo)
  if (nrow(d) == 0) "--" else paste(tex_escape(d$geo), collapse = ", ")
}
write_tabular(c(
  "\\begin{tabular}{l c p{0.55\\linewidth}}",
  "\\toprule",
  row_tex("Sample", "Countries", "Not included (of the 36 panel countries)"),
  "\\midrule",
  row_tex("Main", sum(all_iso$main_sample), drop_list("main_sample")),
  row_tex("Eurostat exposure", sum(all_iso$eurostat_sample), drop_list("eurostat_sample")),
  row_tex("Balanced, 2017--2024", sum(all_iso$balanced_sample), drop_list("balanced_sample")),
  "\\bottomrule",
  "\\end{tabular}"
), "tab_samples.tex")


################################################################################
# 4. Table: summary statistics
################################################################################
# Panel A: country-month variables, pre vs post (main sample, 2015-2024)
# Panel B: time-invariant country variables (main sample, N = 35)

vars_a <- tribble(
  ~var,                                   ~label,                                     ~scale, ~d,
  "ci_gen",                               "Carbon intensity (gCO$_2$e/kWh)",          1,      0,
  "share_of_generation_percent_gas",      "Gas share of generation (\\%)",            1,      1,
  "share_of_generation_percent_coal",     "Coal share of generation (\\%)",           1,      1,
  "share_of_generation_percent_nuclear",  "Nuclear share of generation (\\%)",        1,      1,
  "share_of_generation_percent_renewables", "Renewable share of generation (\\%)",    1,      1,
  "net_imp_share",                        "Net electricity imports (\\% of demand)",  100,    1,
  "ru_sup_flow_m",                        "Russian share of gas supply (\\%)",        100,    1,
  "hdd",                                  "Heating degree days",                      1,      0,
  "cdd",                                  "Cooling degree days",                      1,      0,
  "wind_pot",                             "Wind capacity factor (onshore)",           1,      2,
  "solar_pot",                            "Solar PV capacity factor",                 1,      2,
  "precip",                               "Precipitation (hydro-capacity weighted)",  1,      1
)

stat_a <- function(v, s, d) {
  x  <- pm[[v]] * s
  pre <- x[!pm$post]; post <- x[pm$post]
  row_tex(vars_a$label[vars_a$var == v],
          fmt(mean(pre, na.rm = TRUE), d), fmt(sd(pre, na.rm = TRUE), d),
          fmt(mean(post, na.rm = TRUE), d), fmt(sd(post, na.rm = TRUE), d),
          fmt(mean(post, na.rm = TRUE) - mean(pre, na.rm = TRUE), d),
          format(sum(!is.na(x)), big.mark = ","))
}
rows_a <- unlist(Map(stat_a, vars_a$var, vars_a$scale, vars_a$d))

vars_b <- tribble(
  ~var,       ~label,                                        ~scale, ~d,
  "E",        "Exposure $E_i$",                              1,      3,
  "ru_flow",  "$\\mathit{RU}_i$, flows (\\%)",               100,    1,
  "ru_es",    "$\\mathit{RU}_i$, Eurostat (\\%)",            100,    1,
  "G",        "$G_i$, gas share of generation (\\%)",        100,    1,
  "coal_pre", "Coal share of generation (\\%)",              100,    1,
  "ren_pre",  "Renewable share of generation (\\%)",         100,    1,
  "ci_pre",   "Carbon intensity (gCO$_2$e/kWh)",             1,      0
)
stat_b <- function(v, s, d) {
  x <- ctry[[v]] * s
  if (v == "ru_es") x[ctry$iso_3_code %in% eurostat_from_flow] <- NA   # AUT: no declared origins
  row_tex(vars_b$label[vars_b$var == v],
          fmt(mean(x, na.rm = TRUE), d), fmt(sd(x, na.rm = TRUE), d),
          fmt(median(x, na.rm = TRUE), d), fmt(min(x, na.rm = TRUE), d),
          fmt(max(x, na.rm = TRUE), d), sum(!is.na(x)))
}
rows_b <- unlist(Map(stat_b, vars_b$var, vars_b$scale, vars_b$d))

n_c_pre  <- n_distinct(pm$iso_3_code[!pm$post])
n_c_post <- n_distinct(pm$iso_3_code[pm$post])
write_tabular(c(
  "\\begin{tabular}{l rr rr r r}",
  "\\toprule",
  "\\multicolumn{7}{l}{\\textit{Panel A: Country-month variables}} \\\\[2pt]",
  sprintf(" & \\multicolumn{2}{c}{Pre (Jan 2015--Feb 2022)} & \\multicolumn{2}{c}{Post (Mar 2022--Dec 2024)} & & \\\\"),
  "\\cmidrule(lr){2-3} \\cmidrule(lr){4-5}",
  row_tex("", "Mean", "SD", "Mean", "SD", "Difference", "N"),
  "\\midrule",
  rows_a,
  "\\midrule",
  "\\multicolumn{7}{l}{\\textit{Panel B: Country variables, base period 2017--2019}} \\\\[2pt]",
  row_tex("", "Mean", "SD", "Median", "Min", "Max", "N"),
  "\\midrule",
  rows_b,
  "\\bottomrule",
  "\\end{tabular}"
), "tab_summary_stats.tex")


################################################################################
# 5. Figures
################################################################################
# Text for the LaTeX captions is in labs() and lands in
# output/figures/descriptives/NOTES.md; the PDFs carry no title or caption.

grp_lab <- ctry |> group_by(group) |>
  summarise(lab = sprintf("%s (%.3f–%.3f)", first(group), min(E), max(E)), .groups = "drop")
grp_lab <- setNames(grp_lab$lab, grp_lab$group)

# ---- 5.1 Exposure by country (sorted bars) -------------------------------------
p_exp <- ggplot(ctry, aes(E, reorder(geo, E), fill = group)) +
  geom_col(width = 0.72) +
  scale_fill_manual(values = th_group_cols, labels = grp_lab) +
  scale_x_continuous(expand = expansion(mult = c(0, 0.04))) +
  labs(title = "Exposure to Russian gas in power generation, by country",
       subtitle = "E_i = Russian share of gas supply × gas share of generation, 2017–2019 (flow-based); colours: thirds of the main sample",
       caption = "Main sample, 35 countries. Sources: IEA Gas Trade Flows, ENTSOG, Eurostat, Ember.",
       x = expression("Exposure " * E[i]), y = NULL) +
  theme_thesis(grid = "x") + legend_inside(0.98, 0.02)
save_thesis(p_exp, "exposure_by_country", width = 6.5, height = 7, dir = dir_desc)

# ---- 5.2 Russian share against gas share of generation ----------------------
# Dashed curves: combinations with the same exposure (RU = E / G)
iso_E <- c(0.05, 0.10, 0.20)
g_grid <- seq(0.01, max(ctry$G, na.rm = TRUE) * 1.05, length.out = 300)
iso_d <- tidyr::expand_grid(E = iso_E, G = g_grid) |>
  mutate(RU = E / G) |> filter(RU <= 1)
iso_lab <- iso_d |> group_by(E) |> slice_max(G, n = 1) |> ungroup()

r_rg <- cor(ctry$ru_flow, ctry$G, use = "complete.obs")
p_rg <- ggplot(ctry, aes(G, ru_flow)) +
  geom_line(data = iso_d, aes(G, RU, group = E), inherit.aes = FALSE,
            colour = th_col$ink3, linewidth = 0.35, linetype = "dashed") +
  geom_text(data = iso_lab, aes(G, RU, label = sprintf("E = %.2f", E)), inherit.aes = FALSE,
            hjust = 1, vjust = -0.5, size = 2.8, family = th_font, colour = th_col$ink3) +
  geom_point(aes(colour = group), size = 2.3) +
  geom_text_repel(aes(label = iso_3_code), size = 2.8, family = th_font, colour = th_col$ink2,
                  min.segment.length = 0.2, segment.colour = "#bbbbbb",
                  max.overlaps = 40, seed = 1) +
  scale_colour_manual(values = th_group_cols, labels = grp_lab) +
  scale_x_continuous(labels = scales::percent, limits = c(0, NA),
                     expand = expansion(mult = c(0.01, 0.04))) +
  scale_y_continuous(labels = scales::percent, limits = c(0, 1),
                     expand = expansion(mult = c(0.01, 0.03))) +
  labs(title = "The two ingredients of exposure",
       subtitle = sprintf("Russian share of gas supply (flows) against gas share of generation, 2017–2019; dashed: equal exposure; correlation %.2f", r_rg),
       caption = "Main sample, 35 countries. Colours: thirds of exposure. Sources: IEA Gas Trade Flows, ENTSOG, Eurostat, Ember.",
       x = expression("Gas share of generation " * G[i]),
       y = expression("Russian share of gas supply " * RU[i])) +
  theme_thesis() + legend_inside(0.98, 0.98)
save_thesis(p_rg, "ru_share_vs_gas_share", width = 6.5, height = 5, dir = dir_desc)

# ---- 5.3 Flow-based against Eurostat-based Russian share ---------------------
fe <- ctry |> filter(!iso_3_code %in% eurostat_from_flow, !no_gas_grid,
                     !ru_from_es, !is.na(ru_es))
r_fe <- cor(fe$ru_flow, fe$ru_es)
fe_lab <- fe |> mutate(gap = abs(ru_flow - ru_es))
p_fe <- ggplot(fe_lab, aes(ru_es, ru_flow)) +
  geom_abline(slope = 1, intercept = 0, colour = th_col$ink3, linewidth = 0.35, linetype = "dashed") +
  geom_point(colour = th_col$flows, size = 2.3) +
  geom_text_repel(aes(label = iso_3_code, fontface = ifelse(gap > 0.10, "bold", "plain")),
                  size = 2.8, family = th_font, colour = th_col$ink2,
                  min.segment.length = 0.2, segment.colour = "#bbbbbb",
                  max.overlaps = 40, seed = 1) +
  scale_x_continuous(labels = scales::percent, limits = c(0, 1), expand = expansion(mult = 0.02)) +
  scale_y_continuous(labels = scales::percent, limits = c(0, 1), expand = expansion(mult = 0.02)) +
  coord_equal() +
  labs(title = "Russian share of gas supply: physical flows vs Eurostat",
       subtitle = sprintf("2017–2019; dashed: 45-degree line; bold: difference above 10 pp; correlation %.2f, n = %d", r_fe, nrow(fe)),
       caption = paste("Excluded: AUT (Eurostat reports no origins), countries without a gas network (CYP, MNE)",
                       "and countries whose flow value is the Eurostat value (BIH, EST, LVA, MLT, NOR).",
                       "Sources: IEA Gas Trade Flows, ENTSOG, Eurostat."),
       x = "Eurostat formula (declared origins)", y = "Network solved on physical flows") +
  theme_thesis()
save_thesis(p_fe, "ru_share_flows_vs_eurostat", width = 5.5, height = 5.5, dir = dir_desc)


################################################################################
# 6. Numbers for the text
################################################################################

grp_rng <- ctry |> group_by(group) |>
  summarise(n = n(), lo = min(E), hi = max(E), members = paste(iso_3_code, collapse = ", "),
            .groups = "drop")

nums <- tribble(
  ~item, ~value,
  "Countries in main / Eurostat / balanced sample",
    sprintf("%d / %d / %d", sum(all_iso$main_sample), sum(all_iso$eurostat_sample), sum(all_iso$balanced_sample)),
  "Country-months, main sample 2015-2024", format(nrow(pm), big.mark = ","),
  "Exposure E_i: mean / median / SD", sprintf("%.3f / %.3f / %.3f", mean(ctry$E), median(ctry$E), sd(ctry$E)),
  "Exposure E_i: max (country)", sprintf("%.3f (%s)", max(ctry$E), ctry$geo[which.max(ctry$E)]),
  "Countries with E_i = 0", paste(ctry$iso_3_code[ctry$E == 0], collapse = ", "),
  "Top 5 by E_i", paste(sprintf("%s %.3f", ctry$iso_3_code[1:5], ctry$E[1:5]), collapse = "; "),
  "Correlation RU_i (flows) and G_i", sprintf("%.2f", r_rg),
  "Correlation RU_i flows vs Eurostat (comparable countries)", sprintf("%.2f (n = %d)", r_fe, nrow(fe)),
  "Largest flow - Eurostat gaps (pp)",
    paste(head(with(arrange(fe_lab, desc(gap)), sprintf("%s %+.0f", iso_3_code, 100 * (ru_flow - ru_es))), 6), collapse = "; "),
  "Imputed share of 2017-2019 gas import volume, all countries",
    sprintf("%.1f%%", 100 * with(pm |> filter(year %in% base_years, !is.na(flow_imputed_share_m), !is.na(gas_import_mcm_m)),
                                 sum(flow_imputed_share_m * gas_import_mcm_m) / sum(gas_import_mcm_m))),
  "Countries with imputed share > 5% (2017-2019)",
    paste(with(ctry |> filter(imputed > 0.05) |> arrange(desc(imputed)),
               sprintf("%s %.0f%%", iso_3_code, 100 * imputed)), collapse = "; "),
  "LUX net imports, % of demand, 2017-2019", sprintf("%.0f%%", 100 * ctry$net_imp_pre[ctry$iso_3_code == "LUX"]),
  "LUX net imports, % of demand, 2015-2024", sprintf("%.0f%%", 100 * ctry$net_imp_all[ctry$iso_3_code == "LUX"]),
  "Net imports > 30% of demand, 2017-2019",
    paste(with(ctry |> filter(net_imp_pre > 0.30) |> arrange(desc(net_imp_pre)),
               sprintf("%s %.0f%%", iso_3_code, 100 * net_imp_pre)), collapse = "; "),
  "Mean carbon intensity pre / post (main sample, gCO2e/kWh)",
    sprintf("%.0f / %.0f", mean(pm$ci_gen[!pm$post], na.rm = TRUE), mean(pm$ci_gen[pm$post], na.rm = TRUE)),
  "Countries in pre / post period", sprintf("%d / %d", n_c_pre, n_c_post)
) |>
  bind_rows(grp_rng |> transmute(item = paste("Exposure group", group),
                                 value = sprintf("n = %d, E %.3f-%.3f: %s", n, lo, hi, members)))

write.csv(nums, file.path(dir_tab, "numbers_for_text.csv"), row.names = FALSE, fileEncoding = "UTF-8")


################################################################################
# 7. Table notes (output/tables/descriptives/NOTES.md)
################################################################################

src_flows <- "IEA Gas Trade Flows, ENTSOG, Eurostat (nrg\\_ti\\_gas, nrg\\_te\\_gas, nrg\\_cb\\_gas, nrg\\_cb\\_gasm)"

write_table_notes(
  "tab_exposure_by_country", dir_tab,
  label = "tab:exposure",
  placement = "Appendix (35 rows); refer to it where the text discusses the distribution of $E_i$",
  size = "small",
  caption = "Exposure to Russian gas by country, 2017--2019",
  notes = paste0(
    "Main sample (", nrow(ctry), " countries), sorted by exposure. ",
    "$E_i = \\mathit{RU}_i \\times G_i$, base period 2017--2019. ",
    "$\\mathit{RU}_i$: Russian share of gas supply; Flows: network solved on physical flows (main measure); ",
    "Eurostat: Eurostat's formula on declared origins (none for Austria, which reports no origins). ",
    "$G_i$: gas share of gross electricity generation. ",
    "Imputed: share of the gas entering the country in 2017--2019 that is imputed (Table~\\ref{tab:flow_coverage}). ",
    "CI: mean carbon intensity of generation (life-cycle, gCO$_2$e/kWh). ",
    "Sample: included in the Eurostat-based and the balanced sample (Table~\\ref{tab:samples}). ",
    "$^{\\mathrm{a}}$~$\\mathit{RU}_i$ from Eurostat's formula (no reliable monthly flow data). ",
    "$^{\\mathrm{b}}$~$G_i$ from Ember (no Eurostat value). ",
    "$^{\\mathrm{c}}$~No gas network; $E_i = 0$ by construction. ",
    "$^{\\mathrm{d}}$~Fewer than 36 months in 2017--2019. ",
    "Sources: ", src_flows, ", Eurostat nrg\\_bal\\_peh, Ember."))

write_table_notes(
  "tab_samples", dir_tab,
  label = "tab:samples",
  placement = "Main text, sample section (or a footnote-sized table in the appendix)",
  caption = "Estimation samples",
  notes = paste0(
    "The panel covers ", nrow(all_iso), " European countries; Russia, Ukraine and Belarus are not included. ",
    "Main: flow-based exposure available and at least 12 months of electricity data in 2017--2019 ",
    "(Kosovo: Ember data start in January 2022). ",
    "Eurostat exposure: the Eurostat-based Russian share is also available. ",
    "Balanced: carbon intensity observed in every month from January 2017 to December 2024."))

write_table_notes(
  "tab_summary_stats", dir_tab,
  label = "tab:summary",
  placement = "Main text, descriptive statistics",
  size = "small",
  caption = "Summary statistics",
  notes = paste0(
    "Main sample, ", n_c_pre, " countries. ",
    "Panel A: country-month observations, January 2015 to December 2024 (N = ",
    format(nrow(pm), big.mark = ","), " over both periods). ",
    "Pre: January 2015 -- February 2022; post: March 2022 -- December 2024. ",
    "Difference: post mean minus pre mean. ",
    "Generation shares and carbon intensity (life-cycle) from Ember; net imports relative to demand. ",
    "Russian share: monthly flow-based share of gas supply. ",
    "Weather: ERA5-based energy indicators (Copernicus C3S), country level; degree days per month, ",
    "capacity factors between 0 and 1, precipitation weighted by installed hydro capacity. ",
    "Panel B: one observation per country, base period 2017--2019; ",
    "the Eurostat-based share is missing for Austria (no declared origins) and Switzerland. ",
    "Sources: Ember, ", src_flows, ", Eurostat nrg\\_bal\\_peh, Copernicus C3S."))
print(as.data.frame(nums), right = FALSE)
cat("Data chapter tables and figures written.\n")
