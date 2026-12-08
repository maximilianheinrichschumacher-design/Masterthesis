################################################################################
# Master's thesis: Russian gas exposure and carbon intensity of electricity
# Script: 3_describe/36_flow_coverage_tables.R
# Purpose: Data-coverage tables for the gas flows: how much of the gas
#          entering the sample countries is reported by the IEA, filled from
#          ENTSOG, or imputed, by year and by country.
#
# Where the numbers come from (chain of scripts):
#   1. Raw data
#      - IEA Gas Trade Flows, Export_GTF_IEA_202608.xlsx, sheet "GTF_data"
#        (raw_dir/02. Gas Imports): one row per border point x direction
#        (point, exit country, entry country), one column per month, in mcm.
#        Missing months are "N/A".
#      - ENTSOG Transparency Platform, operational data "Physical Flow"
#        (1_download/11_entsog_flows.R -> data/processed/entsog_monthly.rds), in GWh,
#        mapped to the IEA border points. The API serves only the last five
#        years, so ENTSOG values exist from January 2021.
#   2. 2_build/21_gas_network.R, section 2, decides the source of every
#      point-month, in this order:
#        iea      the IEA value
#        entsog   ENTSOG GWh x conversion factor (sum IEA / sum ENTSOG over
#                 the months where both exist; median factor for series with
#                 fewer than 6 overlapping months)
#        imputed  mean of the same calendar month in the two previous years
#                 at that point (only years with data)
#        zero     no value; counted as a gap if the point carried gas before
#      Section 2a then replaces five Isaccea months that the IEA file records
#      as 0 (2017-07, 2017-10, 2018-05, 2018-06, 2019-11) with
#      Negru Voda x 1.046 (median ratio of the two ends of the Trans-Balkan
#      line): source "isaccea".
#      The result is saved as data/processed/gtf_point_sources.rds.
#   3. This script sums the point-months that enter the 35 main-sample
#      countries by year (Table A) and by country for 2017-2019 (Table B).
#
# Volumes are before the route adjustments of 2_build/21_gas_network.R
# section 2b (Kaliningrad transit, TurkStream, Kipi, Russian LNG split),
# which move gas between labels but do not add or fill months.
#
# Output: output/tables/descriptives/tab_flow_coverage_year.tex
#         output/tables/descriptives/tab_flow_coverage_country.tex
#         output/tables/descriptives/flow_coverage_year.csv
#         output/tables/descriptives/flow_coverage_country.csv
################################################################################

source("code/00_setup.R")
source("code/theme_thesis.R")      # write_table_notes()

dir_tab <- file.path(dir_tables, "descriptives")
dir.create(dir_tab, recursive = TRUE, showWarnings = FALSE)


################################################################################
# 1. Point x month values with their source
################################################################################

pts <- readRDS(file.path(dir_processed, "gtf_point_sources.rds"))
# columns: point, exit, entry, date, year, month,
#          mcm_iea (raw IEA value, NA = "N/A"), entsog_gwh,
#          mcm_filled (value used in the network), source, imputed, gap

cat("Isaccea ratio:", round(pts$isaccea_ratio[1], 3),
    "| median ENTSOG GWh -> mcm factor:", signif(pts$entsog_factor_median[1], 4), "\n")


################################################################################
# 2. Keep flows entering the main-sample countries
################################################################################
# Entry names in the IEA file are country names; a few are non-standard.

gtf_names <- c("Republic of Türkiye" = "TUR", "Slovak Republic" = "SVK",
               "Czech Republic" = "CZE", "Moldova, Republic" = "MDA")
sample_iso <- readRDS(file.path(dir_processed, "final_panel.rds")) |>
  filter(main_sample) |>
  distinct(iso_3_code, geo)

pts <- pts |>
  mutate(entry_iso = countrycode::countrycode(entry, "country.name", "iso3c",
                                              custom_match = gtf_names, warn = FALSE)) |>
  inner_join(sample_iso, by = c("entry_iso" = "iso_3_code"))


################################################################################
# 3. Table A: by year
################################################################################
# Volume shares: mcm from each source / all mcm entering the sample
# countries that year. Point-months: number of border point x direction
# x month cells filled by each method; gaps = cells left at 0 although the
# point carried gas before.

years_tab <- 2015:2024

by_year <- pts |>
  filter(year %in% years_tab) |>
  group_by(year) |>
  summarise(
    total_bcm   = sum(mcm_filled) / 1000,
    sh_iea      = sum(mcm_filled[source == "iea"])     / sum(mcm_filled),
    sh_entsog   = sum(mcm_filled[source == "entsog"])  / sum(mcm_filled),
    sh_imputed  = sum(mcm_filled[source == "imputed"]) / sum(mcm_filled),
    sh_isaccea  = sum(mcm_filled[source == "isaccea"]) / sum(mcm_filled),
    n_entsog    = sum(source == "entsog"),
    n_imputed   = sum(source %in% c("imputed", "isaccea")),
    n_gaps      = sum(gap),
    .groups = "drop")

# Base period 2017-2019 as one extra row
base <- pts |>
  filter(year %in% base_periods$main$years) |>
  summarise(
    total_bcm  = sum(mcm_filled) / 1000 / 3,               # per year
    sh_iea     = sum(mcm_filled[source == "iea"])     / sum(mcm_filled),
    sh_entsog  = sum(mcm_filled[source == "entsog"])  / sum(mcm_filled),
    sh_imputed = sum(mcm_filled[source == "imputed"]) / sum(mcm_filled),
    sh_isaccea = sum(mcm_filled[source == "isaccea"]) / sum(mcm_filled),
    n_entsog   = sum(source == "entsog"),
    n_imputed  = sum(source %in% c("imputed", "isaccea")),
    n_gaps     = sum(gap))

print(as.data.frame(by_year), digits = 3)
write.csv(by_year, file.path(dir_tab, "flow_coverage_year.csv"), row.names = FALSE)


################################################################################
# 4. Table B: by country, base period 2017-2019
################################################################################
# Countries whose imputed volume is at least 0.01 bcm per year in
# 2017-2019 (less cannot move a country's Russian share). Gaps (points
# without any value, mostly points no longer in use) are no reason to list
# a country (before 3 Dec 2026 they listed BEL and FRA with 0% imputed);
# they are reported in Table A only.
min_imputed_bcm <- 0.01

by_country <- pts |>
  filter(year %in% base_periods$main$years) |>
  group_by(geo) |>
  summarise(
    total_bcm  = sum(mcm_filled) / 1000 / 3,
    sh_imputed = sum(mcm_filled[source %in% c("imputed", "isaccea")]) / sum(mcm_filled),
    n_imputed  = sum(source %in% c("imputed", "isaccea")),
    points     = paste(sort(unique(point[source %in% c("imputed", "isaccea")])),
                       collapse = ", "),
    .groups = "drop") |>
  filter(total_bcm * sh_imputed >= min_imputed_bcm) |>
  arrange(desc(sh_imputed))

print(as.data.frame(by_country), digits = 3)
write.csv(by_country, file.path(dir_tab, "flow_coverage_country.csv"), row.names = FALSE)


################################################################################
# 5. LaTeX (bare tabular, booktabs; caption and notes go in Overleaf)
################################################################################

pc  <- function(x) formatC(100 * x, format = "f", digits = 1)
num <- function(x, d = 0) formatC(x, format = "f", digits = d, big.mark = ",")
row_tex <- function(...) paste0(paste(c(...), collapse = " & "), " \\\\")

year_row <- function(lbl, r) row_tex(lbl, num(r$total_bcm), pc(r$sh_iea), pc(r$sh_entsog),
                                    pc(r$sh_imputed), pc(r$sh_isaccea),
                                    r$n_entsog, r$n_imputed, r$n_gaps)

writeLines(enc2utf8(c(
  "\\begin{tabular}{l r rrrr rrr}",
  "\\toprule",
  " & & \\multicolumn{4}{c}{Share of volume (\\%)} & \\multicolumn{3}{c}{Point-months} \\\\",
  "\\cmidrule(lr){3-6} \\cmidrule(lr){7-9}",
  row_tex("Year", "bcm", "IEA", "ENTSOG", "Imputed", "Isaccea", "ENTSOG", "Imputed", "Gaps"),
  "\\midrule",
  vapply(seq_len(nrow(by_year)), \(k) year_row(by_year$year[k], by_year[k, ]), character(1)),
  "\\midrule",
  year_row("2017--2019", base),
  "\\bottomrule",
  "\\end{tabular}"
)), file.path(dir_tab, "tab_flow_coverage_year.tex"), useBytes = TRUE)

writeLines(enc2utf8(c(
  "\\begin{tabular}{l r r r p{0.4\\linewidth}}",
  "\\toprule",
  row_tex("Country", "bcm/year", "Imputed (\\%)", "Point-months", "Border points imputed"),
  "\\midrule",
  vapply(seq_len(nrow(by_country)), \(k) with(by_country[k, ],
    row_tex(geo, num(total_bcm, 1), pc(sh_imputed), n_imputed, points)), character(1)),
  "\\bottomrule",
  "\\end{tabular}"
)), file.path(dir_tab, "tab_flow_coverage_country.tex"), useBytes = TRUE)

################################################################################
# 6. Table notes (output/tables/descriptives/NOTES.md)
################################################################################

write_table_notes(
  "tab_flow_coverage_year", dir_tab,
  label = "tab:flow_coverage",
  placement = "Appendix (data); cite the 2017--2019 row in the text",
  caption = "Coverage of the gas flow data",
  notes = paste0(
    "Gas entering the ", nrow(sample_iso), " main-sample countries through border points and LNG terminals, ",
    "summed over all points and months (gross, so transit gas is counted at every border it crosses). ",
    "IEA: values reported in the IEA Gas Trade Flows. ",
    "ENTSOG: missing IEA months filled with ENTSOG physical flows (available from January 2021), ",
    "converted from GWh with a factor calibrated per point on the months both sources report. ",
    "Imputed: mean of the same calendar month in the two preceding years at that point. ",
    "Isaccea: five months in 2017--2019 that the IEA records as zero, set to the Negru Vod\\u{a} flow times ",
    formatC(pts$isaccea_ratio[1], format = "f", digits = 3),
    " (median ratio of the two ends of the Trans-Balkan line). ",
    "Point-months: border point $\\times$ direction $\\times$ month cells filled by each method; ",
    "gaps: cells with no value from any source at points that carried gas before, set to zero. ",
    "The 2017--2019 row gives bcm per year and shares over the three years. ",
    "Sources: IEA Gas Trade Flows, ENTSOG Transparency Platform."))

write_table_notes(
  "tab_flow_coverage_country", dir_tab,
  label = "tab:flow_coverage_country",
  placement = "Optional appendix table; one sentence in the text may be enough",
  size = "small",
  caption = "Imputed gas flows by country, 2017--2019",
  notes = paste0(
    "Countries with at least 0.01 bcm per year of imputed gas in 2017--2019; ",
    "in all other main-sample countries the imputed volume is smaller or zero. ",
    "bcm/year: gas entering the country (gross, mean 2017--2019). ",
    "Imputed: share of that volume that is imputed (same calendar month of the two preceding years, ",
    "or the Isaccea fill for Romania). ",
    "Point-months: border point $\\times$ direction $\\times$ month cells imputed. ",
    "Sources: IEA Gas Trade Flows, ENTSOG Transparency Platform."))

cat("Flow coverage tables written to", dir_tab, "\n")
