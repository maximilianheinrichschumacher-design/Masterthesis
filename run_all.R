################################################################################
# run_all.R — rebuild everything from the raw data with one command.
# Open Masterthesis.Rproj, then: source("run_all.R")
#
# Add new scripts here in run order as you write them
# (e.g. 02_descriptives.R, 03_event_study.R, 04_mechanisms.R, 05_robustness.R).
################################################################################

scripts <- c(
  "code/01a_entsog_flows.R",      # ENTSOG flows for IEA gaps (cached downloads)
  "code/01_gas_origin_flows.R",   # Russian share of gas supply (Eurostat, flows)
  "code/02_build_panel.R",        # country x month panel
  "code/01d_efficiency.R",        # plant efficiencies rho (needs the panel's country list)
  "code/01e_prices.R",            # daily TTF, API2, EUA, USD/EUR on a full calendar
  "code/01f_marginal_costs.R"     # daily MC gas vs hard coal per country
)

for (s in scripts) {
  message("\n==== Running ", s, " ====")
  source(s, echo = FALSE)
}

message("\nDone. Outputs in data/processed/ and output/.")
