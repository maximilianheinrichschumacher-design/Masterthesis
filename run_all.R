################################################################################
# run_all.R — rebuild everything from the raw data with one command.
# Open Masterthesis.Rproj, then: source("run_all.R")
#
# Pipeline (folders in run order; numbers = run order inside a folder):
#   code/00_setup.R        paths, packages, design settings (sourced by every script)
#   code/1_download/       raw data downloads. The Python scripts run by hand
#                          (python code/1_download/<script>.py); they are slow
#                          and write to C:/Masterarbeit_Daten. Only the ENTSOG
#                          step is R and runs here (cached downloads).
#   code/2_build/          gas network -> monthly panel -> efficiencies ->
#                          prices -> marginal costs (later: daily CI, daily
#                          weather, daily panel)
#   code/3_describe/       maps, country pages, figures and tables for the
#                          data chapter (set run_describe <- TRUE to include)
#   code/4_analysis/       estimation (to come)
#   code/checks/           stand-alone checks behind single decisions
################################################################################

run_describe <- FALSE   # descriptive figures and tables take a few minutes

scripts <- c(
  "code/1_download/11_entsog_flows.R",    # ENTSOG flows for IEA gaps (cached downloads)
  "code/2_build/21_gas_network.R",        # Russian share of gas supply (flows, Eurostat formula)
  "code/2_build/22_monthly_panel.R",      # country x month panel, country-level G_i, Cap_i, E_i
  "code/2_build/23_efficiency.R",         # plant efficiencies rho (needs the panel's country list)
  "code/2_build/24_prices.R",             # daily TTF, API2, EUA, USD/EUR on a full calendar
  "code/2_build/25_marginal_costs.R"      # daily MC gas vs hard coal per country
)

if (run_describe) scripts <- c(scripts,
  "code/3_describe/31_maps.R",                     # exposure and CI maps
  "code/3_describe/32_pipeline_maps.R",            # pipeline flow maps
  "code/3_describe/33_country_pages.R",            # two pages per country
  "code/3_describe/34_russian_exposure_figures.R", # figures by Russian exposure group
  "code/3_describe/35_data_chapter_tables.R",      # data chapter tables and numbers
  "code/3_describe/36_flow_coverage_tables.R"      # gas flow data coverage tables
)

for (s in scripts) {
  message("\n==== Running ", s, " ====")
  source(s, echo = FALSE)
}

message("\nDone. Outputs in data/processed/ and output/.")
