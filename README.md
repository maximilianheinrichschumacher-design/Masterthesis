# Master's thesis — Russian gas exposure and the carbon intensity of electricity

Does higher pre-war dependence on Russian gas lead to more gas-to-coal switching, and therefore a higher carbon intensity of electricity, after February 2022? The design is a continuous-treatment event study on a country × month panel (about 31 European countries, 2015–2024). The exposure is E_i = Russian share of gas supply × gas share of generation, both averaged over 2017–2019.

**Key dates:** check-in with Prof. Rausch on 27 Nov 2026 · code freeze 5 Feb 2027 · full draft 26 Feb 2027 · submission 12 Mar 2027

## Folder structure

```
Masterthesis/
├── README.md                ← you are here
├── Masterthesis.Rproj       open this first (sets the working directory)
├── run_all.R                rebuilds everything from raw data, in order
│
├── code/
│   ├── 00_setup.R           packages, paths, periods, country lists (edit settings HERE)
│   ├── 01_gas_origin_flows.R  Russian share of gas supply: Eurostat formula + IEA physical flows
│   ├── 02_build_panel.R     Eurostat + Ember + ERA5 + gas shares → country × month panel
│   ├── exploration/         quick tests and plots, not part of the pipeline
│   └── archive/             superseded scripts, kept for reference
│
├── data/
│   ├── raw/                 README only: raw data live in C:/Masterarbeit_Daten
│   └── processed/           pipeline output (final_panel.rds, country_vars.rds, ...)
│
├── output/
│   ├── figures/             PDFs only, no title/caption (save_thesis(); text in each NOTES.md)
│   │   ├── maps/            choropleth maps (03_descriptives.R, 03b_maps.R)
│   │   ├── descriptives/    time series and scatter plots (03_descriptives.R, 03e_data_chapter.R)
│   │   ├── pipelines/       pipeline flow maps (03d_pipeline_flow_maps.R)
│   │   └── country/         country pages, appendix (03_descriptives.R)
│   └── tables/
│       ├── descriptives/    LaTeX tables (bare tabular) + numbers_for_text.csv (03e_data_chapter.R)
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
4. New analysis step = new numbered script in `code/` (`02_descriptives.R`, `03_event_study.R`, `04_mechanisms.R`, `05_robustness.R`), each starting with `source("code/00_setup.R")` and reading from `data/processed/`. Add it to `run_all.R`.
5. Figures and tables go to `output/`. The thesis is written in Overleaf, which gets a copy of `output/` via `sync_overleaf.ps1` (see 7), so include them as `\includegraphics{output/figures/...}` / `\input{output/tables/...}`.
6. For every data decision, add a line to `docs/decisions_log.md`. For every new variable, add a row to `docs/codebook.csv`.
7. **End of every working day: push to GitHub and Overleaf.**
   - GitHub: commit the day's changes and `git push origin main`.
   - Overleaf: `powershell -ExecutionPolicy Bypass -File ./sync_overleaf.ps1`. It mirrors `output/` (figures + tables) into the Overleaf project as `output/` (one-way; the `.tex` files written in Overleaf are never touched). Overleaf branch is `main`; the local clone lives in `.overleaf/` (gitignored), the token is stored in the Git Credential Manager.
   - In Overleaf, include files as `\includegraphics{output/figures/...}` and `\input{output/tables/...}`.

## Rules

- Never edit raw data; save new downloads with the date in the file name.
- Change settings (base years, excluded countries, `structural_zero`) only in `00_setup.R`.
- Quick experiments go in `code/exploration/`; move them into a numbered script once they belong in the thesis.
- Don't save the workspace on exit (RStudio → Tools → Global Options → General → "Save workspace" = Never). That stops the `.RData` / `.RDataTmp` files from piling up.
