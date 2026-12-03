################################################################################
# Master's thesis: Russian gas exposure and carbon intensity of electricity
# Script: 03f_flow_coverage.R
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
#        (01a_entsog_flows.R -> data/processed/entsog_monthly.rds), in GWh,
#        mapped to the IEA border points. The API serves only the last five
#        years, so ENTSOG values exist from January 2021.
#   2. 01_gas_origin_flows.R, section 2, decides the source of every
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
# Volumes are before the route adjustments of 01_gas_origin_flows.R
# section 2b (Kaliningrad transit, TurkStream, Kipi, Russian LNG split),
# which move gas between labels but do not add or fill months.
#
# Output: output/tables/descriptives/tab_flow_coverage_year.tex
#         output/tables/descriptives/tab_flow_coverage_country.tex
#         output/tables/descriptives/flow_coverage_year.csv
#         output/tables/descriptives/flow_coverage_country.csv
################################################################################

source("code/00_setup.R")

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
# Countries with at least one non-IEA value or gap in 2017-2019; all
# others are fully reported by the IEA.

by_country <- pts |>
  filter(year %in% base_periods$main$years) |>
  group_by(geo) |>
  summarise(
    total_bcm  = sum(mcm_filled) / 1000 / 3,
    sh_imputed = sum(mcm_filled[source %in% c("imputed", "isaccea")]) / sum(mcm_filled),
    n_imputed  = sum(source %in% c("imputed", "isaccea")),
    n_gaps     = sum(gap),
    points     = paste(sort(unique(point[source %in% c("imputed", "isaccea")])),
                       collapse = ", "),
    .groups = "drop") |>
  filter(n_imputed > 0 | n_gaps > 0) |>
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
  "\\begin{tabular}{l r r r r p{0.35\\linewidth}}",
  "\\toprule",
  row_tex("Country", "bcm/year", "Imputed (\\%)", "Point-months", "Gaps", "Border points imputed"),
  "\\midrule",
  vapply(seq_len(nrow(by_country)), \(k) with(by_country[k, ],
    row_tex(geo, num(total_bcm, 1), pc(sh_imputed), n_imputed, n_gaps, points)), character(1)),
  "\\bottomrule",
  "\\end{tabular}"
)), file.path(dir_tab, "tab_flow_coverage_country.tex"), useBytes = TRUE)

cat("Flow coverage tables written to", dir_tab, "\n")
