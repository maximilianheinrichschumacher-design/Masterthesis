# Raw data

Raw downloads are **not** stored in this repository (too large for Git). They live in

```
C:/Masterarbeit_Daten/
├── 01. European Electricity Generation and Emissions 2015–2026   Ember monthly (used)
├── 02. Gas Imports        Eurostat nrg_ind_idogas (xlsx; script downloads via API)
├── 03. Gas Consumption    Eurostat nrg_cb_gas    (xlsx; script downloads via API)
├── 04. Oil Imports        Eurostat nrg_ti_oil    (xlsx; script downloads via API)
├── 05. Coal Import        Eurostat nrg_ti_sff    (xlsx; script downloads via API)
├── 06. Era5               ERA5 / C3S monthly country files (used)
├── 98. Gas Pipelines
├── 99. Aufbereitet        old processed files (from the archived scripts)
└── Territorialco2
```

The path is set once in `code/00_setup.R` (`raw_dir`). If you move the folder, change it there.

Rule: never edit raw files. Save every new download with its date in the file name and log it in `docs/sources.md`.

## Exception: frozen Eurostat tables (in the repository)

`data/raw/eurostat/` holds the Eurostat API downloads used by the scripts (11 queries, about 120 KB, downloaded 18 Nov 2026). They are small, so they are versioned in Git and make the exposure reproducible even when Eurostat revises its data. `manifest.csv` lists each file with its dataset code, filters, download date and number of rows. See `get_eurostat_frozen()` in `code/00_setup.R`.
