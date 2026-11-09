################################################################################
# run_all.R — rebuild everything from the raw data with one command.
# Open Masterthesis.Rproj, then: source("run_all.R")
#
# Add new scripts here in run order as you write them
# (e.g. 02_descriptives.R, 03_event_study.R, 04_mechanisms.R, 05_robustness.R).
################################################################################

scripts <- c(
  "code/01_build_panel.R"
)

for (s in scripts) {
  message("\n==== Running ", s, " ====")
  source(s, echo = FALSE)
}

message("\nDone. Outputs in data/processed/ and output/.")
