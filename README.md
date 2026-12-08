# Master's thesis — The Carbon Cost of Gas Dependence: Evidence from Europe's 2022 Energy Crisis

How much did Europe's dependence on gas raise the carbon intensity of electricity when gas became expensive in 2022, through which channel (switching from gas to dirtier fuels), and did dependence on *Russian* gas matter beyond the common price shock? Daily country panel (35 European countries, 2015–2024, ENTSO-E generation × Ember emission factors). Main design: carbon intensity on gas dependence G_i × switching capacity Cap_i × crisis, with day fixed effects. Overview of decisions and steps: `docs/planning/thesis_outline.md`.

**Key dates:** meeting with Prof. Rausch 18 Dec 2026 · code freeze 5 Feb 2027 · full draft 26 Feb 2027 · submission 12 Mar 2027

## Folder structure

```
Masterthesis/
├── README.md                ← you are here
├── Masterthesis.Rproj       open this first (sets the working directory)
├── run_all.R                rebuilds everything from raw data, in order
│
├── code/
│   ├── 00_setup.R           packages, paths, periods, country lists (edit settings HERE)
│   ├── theme_thesis.R, map_helpers.R   figure style and map building blocks
│   ├── 1_download/          raw data downloads (ENTSOG in R; ERA5, ENTSO-E in Python, run by hand)
│   ├── 2_build/             gas network → monthly panel → efficiencies → prices → marginal costs
│   ├── 3_describe/          maps, country pages, figures and tables for the data chapter
│   ├── 4_analysis/          estimation (to come)
│   └── checks/              stand-alone checks behind single decisions
│
├── data/
│   ├── raw/                 README only: raw data live in C:/Masterarbeit_Daten
│   └── processed/           pipeline output (final_panel.rds, country_vars.rds, ...)
│
├── output/
│   ├── figures/             PDFs only, no title/caption (save_thesis(); text in each NOTES.md)
│   │   ├── maps/            choropleth maps (3_describe/31_maps.R)
│   │   ├── descriptives/    time series and scatter plots (3_describe/34_russian_exposure_figures.R, 3_describe/35_data_chapter_tables.R)
│   │   ├── pipelines/       pipeline flow maps (3_describe/32_pipeline_maps.R)
│   │   └── country/         country pages, appendix (3_describe/33_country_pages.R)
│   └── tables/
│       ├── descriptives/    LaTeX tables (bare tabular) + numbers_for_text.csv (3_describe/35_data_chapter_tables.R)
│       └── checks/          CSV consistency checks (not for the thesis)
│
├── docs/
│   ├── codebook.csv         every panel variable: definition, source, role, to-dos
│   ├── decisions_log.md     data decisions with date and reason
│   ├── sources.md           dataset, code, download date, filters (data appendix)
│   ├── references/          source documentation (Eurostat idogas methodology, ENTSOG API manual)
│   ├── planning/
│   │   ├── work_plan.md         phases, weekly rhythm, milestones, risks
│   │   └── data_build_guide.md  target panel, source-by-source steps, checks
│   └── archive/             notes from the earlier EXIOBASE / trade idea
│
└── writing/
    ├── expose/              masterthesis_expose.tex
    └── thesis/              main.tex (the thesis itself)
```

## Workflow

1. Open `Masterthesis.Rproj` in RStudio. All paths are relative to the project root.
2. To rebuild the panel: `source("run_all.R")`. It needs internet (Eurostat API) and the raw folder `C:/Masterarbeit_Daten`.
3. To analyse without rebuilding: `final_panel <- readRDS("data/processed/final_panel.rds")`.
4. New script = numbered file in the folder of its stage (`code/1_download/`, `code/2_build/`, `code/3_describe/`, `code/4_analysis/`; first digit = stage, second = run order), starting with `source("code/00_setup.R")` and reading from `data/processed/`. Add it to `run_all.R`.
5. Figures and tables go to `output/`. The thesis is written in Overleaf, which gets a copy of `output/` via `sync_overleaf.ps1` (see 7), so include them as `\includegraphics{output/figures/...}` / `\input{output/tables/...}`.
6. For every data decision, add a line to `docs/decisions_log.md`. For every new variable, add a row to `docs/codebook.csv`.
7. **End of every working day: push to GitHub and Overleaf.**
   - GitHub: commit the day's changes and `git push origin main`.
   - Overleaf: `powershell -ExecutionPolicy Bypass -File ./sync_overleaf.ps1`. It mirrors `output/` (figures + tables) into the Overleaf project as `output/` (one-way; the `.tex` files written in Overleaf are never touched). Overleaf branch is `main`; the local clone lives in `.overleaf/` (gitignored), the token is stored in the Git Credential Manager.
   - In Overleaf, include files as `\includegraphics{output/figures/...}` and `\input{output/tables/...}`.

## Rules

- Never edit raw data; save new downloads with the date in the file name.
- Change settings (base years, excluded countries, `structural_zero`) only in `00_setup.R`.
- Quick experiments go in a scratch file outside the repo or in `code/checks/` if they document a decision; move them into a numbered script once they belong in the thesis.
- Don't save the workspace on exit (RStudio → Tools → Global Options → General → "Save workspace" = Never). That stops the `.RData` / `.RDataTmp` files from piling up.

## Script names before 8 Dec 2026

`docs/decisions_log.md` and older notes use the old names. Map old → new:

| Old | New |
|---|---|
| `01a_entsog_flows.R` | `1_download/11_entsog_flows.R` |
| `01b_era5_download.py` | `1_download/12_era5_download.py` |
| `01b2_era5_t2m_grid_download.py` | `1_download/13_era5_t2m_grid.py` |
| `01c_entsoe_download.py` | `1_download/14_entsoe_generation.py` |
| `01_gas_origin_flows.R` | `2_build/21_gas_network.R` |
| `02_build_panel.R` | `2_build/22_monthly_panel.R` |
| `01d_efficiency.R` | `2_build/23_efficiency.R` |
| `01e_prices.R` | `2_build/24_prices.R` |
| `01f_marginal_costs.R` | `2_build/25_marginal_costs.R` |
| `03b_maps.R` + section 1 of `03_descriptives.R` | `3_describe/31_maps.R` |
| `03d_pipeline_flow_maps.R` | `3_describe/32_pipeline_maps.R` |
| section 2 of `03_descriptives.R` | `3_describe/33_country_pages.R` |
| sections 3–4 of `03_descriptives.R` | `3_describe/34_russian_exposure_figures.R` |
| `03e_data_chapter.R` | `3_describe/35_data_chapter_tables.R` |
| `03f_flow_coverage.R` | `3_describe/36_flow_coverage_tables.R` |
| `code/exploration/check_*.R` | `checks/check_*.R` |
