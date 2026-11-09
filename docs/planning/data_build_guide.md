# Data Build Guide

Nov 7, 2026 · @Maximilian

## Target panel

You are building one file, `panel_country_month.rds`: one row per country and month, 31 countries × 120 months (Jan 2015 – Dec 2024) = 3,720 rows. Everything time-varying is monthly; everything pre-war is a single number per country, merged onto every row.

Keys on every row: `iso2` (Eurostat code, e.g. DE, EL for Greece, UK), `country`, `date` (first day of the month), `year`, `month` (1–12, used for the country × calendar-month fixed effect).

| Variable | Definition, unit | Source | Varies by | Role |
| --- | --- | --- | --- | --- |
| `ci_lc` | Carbon intensity of generation, gCO2e/kWh (lifecycle) | Ember monthly | country-month | Main outcome |
| `ci_direct` | Direct combustion intensity, gCO2/kWh (constructed) | Ember generation × direct factors | country-month | Robustness outcome |
| `gen_coal`, `gen_gas`, `gen_wind`, `gen_solar`, `gen_hydro`, `gen_nuclear`, `gen_total` | Generation, TWh | Ember monthly | country-month | Mechanism outcomes |
| `fossil_share` | Fossil / total generation | Ember (computed) | country-month | Mechanism outcome |
| `coal_share_fossil` | Coal / fossil generation | Ember (computed) | country-month | Mechanism outcome |
| `net_imports` | Net electricity imports, TWh | Ember monthly | country-month | Mechanism outcome |
| `ru_gas` | Russian share of gas supply, 2017–2019 mean, % | Eurostat nrg\_ind\_idogas | country | Exposure factor |
| `gas_gen` | Gas share of generation, 2017–2019 mean | Ember | country | Exposure factor |
| `E`, `E_std` | `ru_gas` × `gas_gen`; standardised on the main sample | Computed | country | Treatment intensity |
| `coal_gen_pre`, `ren_gen_pre` | Coal and renewables shares of generation, 2017–2019 | Ember | country | Controls × time |
| `coal_cap_pre` | Coal capacity / total capacity, 2017–2019 | Eurostat nrg\_inf\_epct and nrg\_inf\_epc | country | Control × time |
| `hdd`, `cdd` | Heating and cooling degree days | Eurostat nrg\_chdd\_m or ERA5 (C3S) | country-month | Weather controls |
| `cf_won`, `cf_spv`, `precip` | Onshore wind and solar PV potential, precipitation | ERA5 (C3S) | country-month | Weather controls |
| `ru_coal_pre` | Russian share of coal supply, 2017–2019 | Eurostat nrg\_ti\_sff + coal balance | country | Control × time (coal ban) |
| `ets` | 1 if under EU ETS in that month | Hand-coded | country-month | Robustness |
| `iberia_cap` | 1 for Spain and Portugal, Jun 2022 – Dec 2023 | Hand-coded | country-month | Robustness |
| `net_exporter`, `pipeline_ru` | Flags: structural zero exposure; direct pipeline link to Russia | Eurostat; hand-coded | country | Robustness |

The exposure inputs, `ru_coal_pre` and the alternative exposures (oil, primary energy, base years 2015–2019 and 2019 only) also go into a small separate file, `exposure_country.csv`, so you can inspect and map them on their own.

## Pipeline

&#91;embedded content: data pipeline · 5 sources, 2 cleaned files, 1 panel\]

Monthly files join the panel on country and month; the pre-war file joins on country alone. Ember feeds both: monthly outcomes and the 2017–2019 generation shares behind the exposure index.

## Source by source

Download each source once, save it under `data/raw/` with the download date in the file name, and never edit raw files. Ember updates twice a month and revises past months, so a dated copy is the only way to reproduce your numbers later.

### 1. Ember monthly electricity data (outcomes, pre-war shares)

- Download the [Monthly Electricity Data](https://ember-energy.org/?p=815) CSV. It is long: one row per area × month × source, with generation (TWh), share (%), emissions (MtCO2e) and intensity (gCO2e/kWh) as columns.
- Keep your 31 countries and Jan 2015 – Dec 2024. Keep the single sources (coal, or hard coal and lignite if split; gas; wind; solar; hydro; nuclear; bioenergy; other fossil; other renewables) and the aggregate rows (Fossil, Renewables, Total generation, Demand, Net imports).
- `ci_lc` is the intensity on the Total generation row. Check it once: emissions / generation × 1,000 should reproduce it (MtCO2e per TWh = kg per kWh).
- Pivot to one row per country-month, then compute `fossil_share` and `coal_share_fossil`.
- Pre-war shares (`gas_gen`, `coal_gen_pre`, `ren_gen_pre`): sum 2017–2019 generation by source and divide by total. Ember's European monthly data are net generation, mostly from ENTSO-E, and [its methodology](https://files.ember-energy.org/public-downloads/ember_electricity_data_methodology.pdf) says monthly sums do not match its annual figures. Use the monthly file for consistency and note the gap to the yearly data in a footnote.

### 2. Russian share of gas supply (exposure factor 1)

- Dataset: Eurostat `nrg_ind_idogas`, natural gas import dependency by country of origin, partner = Russia, 2015–2020. Gas routed through other reporting countries is attributed to its origin, and the share is expressed relative to net imports plus domestic production ([methodology](https://ec.europa.eu/eurostat/cache/metadata/Annexes/nrg_ind_idogas_esmsip2_an_1.pdf)).
- It is not calculated where imports do not exceed exports. Those countries get `E = 0` and `net_exporter = 1`, as in your exposé.
- Coverage is the EU27, Norway, Iceland, candidate and potential candidate countries and Energy Community members. Check Switzerland and the UK first: if either is missing, decide now whether to drop it or fill it from `nrg_ti_gas` (imports by partner, not transit-corrected) and flag it.

### 3. Gas, oil and coal balances (alternative exposures, coal control)

- `nrg_cb_gas` (gas balance, TJ) and Eurostat's energy balance for gross available energy: Russian gas relative to primary energy, the alternative exposure.
- `nrg_ti_sff` (solid fossil fuel imports by partner, kt) divided by inland consumption from the coal balance gives `ru_coal_pre`. You need it as a control × time because the EU ban on Russian coal, agreed in April 2022, fully applied from 10 August 2022 ([Euronews](https://www.euronews.com/my-europe/2022/08/10/eu-embargo-on-russian-coal-comes-into-force)).
- `nrg_ti_oil` (oil imports by partner) for the oil-dependence variant.

### 4. Generating capacity (coal capacity share)

- `nrg_inf_epc` gives total net maximum capacity (MWe, 31 December), but [its metadata](https://ec.europa.eu/eurostat/cache/metadata/en/nrg_inf_epc_esms.htm) says the split by fuel for combustible-fuel plants is in `nrg_inf_epct`. Take coal-fired capacity from `nrg_inf_epct` and total capacity from `nrg_inf_epc`.
- Multi-fuel plants are the tricky part: decide whether coal-capable multi-fuel units count, write the rule down and apply it to all countries.

### 5. Weather (monthly controls)

- Degree days: Eurostat `nrg_chdd_m`, heating and cooling degree days by country and month, from 1980. The easiest source and already at the right level.
- Wind and solar potential and precipitation: the ERA5-based Copernicus (C3S) energy indicators from your exposé, at country level. You need a free Climate Data Store account and its API (R package `ecmwfr`). If the files come daily or hourly, average to months.

### 6. Hand-coded indicators

- `iberia_cap`: Spain and Portugal, June 2022 to December 2023. The mechanism started on 15 June 2022 ([Wikipedia](https://en.wikipedia.org/wiki/Iberian_exception)) and Spain's energy minister confirmed it would lapse on 31 December 2023 ([Alicante Plaza](https://alicanteplaza.es/alicanteplaza/riberaasumeelfinaldelmecanismoibericocuandoexpireel31dediciembre)).
- `ets`: EU27 plus Norway, Iceland and Liechtenstein throughout; Switzerland linked from January 2020; the UK left the EU ETS at the end of 2020. Check these dates against the European Commission's ETS pages before you use the variable.
- `pipeline_ru`: 1 for countries with a direct pre-war pipeline link to Russia. Code it from ENTSOG's capacity map and cite the map.

Keep a `sources.md` file listing every dataset, its code, the download date and the filters you applied. It becomes your data appendix.

## Week by week

The order puts the exposure index first, because its distribution decides your sample and is what Prof. Rausch needs to see. Weather comes in week two, with time to spare if the Copernicus download is slow. Each day ends with a saved script that runs from raw files to output.

### Week of 9 Nov · outcomes and exposure

- [ ] Mon: set up the project (see Project set-up), write `sources.md`, download Ember and all Eurostat tables with one script. Make a coverage table: which of your 31 countries appear in each source
- [ ] Wed: clean Ember: filter, pivot to country-month, compute shares, check the intensity recompute
- [ ] Thu: exposure. `ru_gas` and `gas_gen` as 2017–2019 means, `E`, net-exporter flags. Plot its distribution and list the ten most and least exposed countries. Add the 2015–2019 and 2019-only variants
- [ ] Sat: pre-war controls `coal_gen_pre` and `ren_gen_pre`; write `exposure_country.csv`

### Week of 16 Nov · capacity and weather

- [ ] Mon: coal capacity share from `nrg_inf_epct` and `nrg_inf_epc`; write down the multi-fuel rule
- [ ] Wed: degree days from `nrg_chdd_m`; create the Copernicus account and send the API request for wind, solar and precipitation, so it runs overnight
- [ ] Thu: process the Copernicus files to country-month and join all weather variables
- [ ] Sat: Russian coal and oil shares; `ru_coal_pre` and the alternative exposures

### Week of 23 Nov · hand-coded variables, merge, checks

- [ ] Mon: hand-coded `ets`, `iberia_cap` and `pipeline_ru`, each with its source in `sources.md`
- [ ] Wed: direct combustion intensity `ci_direct`
- [ ] Thu: merge everything into `panel_country_month.rds`, run every quality check below, fix what fails
- [ ] Check-in by Nov 27, 2026: send Prof. Rausch the exposure distribution, the final country list and the open decisions below

If something slips, drop `ci_direct` and the alternative exposures to December. They are robustness inputs, not part of the main specification.

## Project set-up

One R project under Git, one script per source, numbered in run order. Anyone (including you in February) should rebuild the panel from `data/raw/` with a single command. Use `renv` to freeze package versions.

```
thesis/
├── thesis.Rproj
├── data/
│   ├── raw/            dated downloads, never edited
│   ├── intermediate/   one cleaned file per source
│   └── final/          panel_country_month.rds, exposure_country.csv
├── code/
│   ├── 00_setup.R      packages, country list, crosswalk, years
│   ├── 01_download.R   all Eurostat tables
│   ├── 02_ember.R
│   ├── 03_exposure.R
│   ├── 04_capacity.R
│   ├── 05_weather.R
│   ├── 06_handcoded.R
│   └── 07_merge_checks.R
├── output/             figures/, tables/
└── docs/               sources.md, codebook.md
```

Country codes differ between sources: Ember uses ISO3, Eurostat ISO2 with its own exceptions (EL for Greece, UK for the United Kingdom). Keep a 31-row crosswalk file `countries.csv` (iso2, iso3, name) and join everything on `iso2`.

The download script, so every Eurostat table is saved with its date:

```r
# 01_download.R
library(eurostat); library(readr)
dl_date <- format(Sys.Date(), "%Y-%m-%d")
codes <- c("nrg_ind_idogas", "nrg_ti_gas", "nrg_cb_gas", "nrg_ti_sff",
           "nrg_cb_sff", "nrg_ti_oil", "nrg_inf_epc", "nrg_inf_epct",
           "nrg_chdd_m")
for (code in codes) {
  x <- get_eurostat(code, time_format = "raw", cache = FALSE)
  write_csv(x, file.path("data/raw", paste0(code, "_", dl_date, ".csv")))
}
```

The exposure script, the core of the design. Check the real column names with `glimpse()` first; the ones below are placeholders:

```r
# 03_exposure.R
library(tidyverse)
pre_years <- 2017:2019
ctry <- read_csv("data/countries.csv")

ru <- read_csv("data/raw/nrg_ind_idogas_<date>.csv") |>
  filter(partner == "RU", geo %in% ctry$iso2,
         as.integer(TIME_PERIOD) %in% pre_years) |>
  group_by(iso2 = geo) |>
  summarise(ru_gas = mean(values, na.rm = TRUE) / 100)

ember <- readRDS("data/intermediate/ember_country_month.rds")
shares <- ember |>
  filter(year %in% pre_years) |>
  group_by(iso2) |>
  summarise(gas_gen      = sum(gen_gas) / sum(gen_total),
            coal_gen_pre = sum(gen_coal) / sum(gen_total),
            ren_gen_pre  = sum(gen_renewables) / sum(gen_total))

expo <- shares |>
  left_join(ru, by = "iso2") |>
  mutate(net_exporter = is.na(ru_gas),   # check each flag by hand
         ru_gas = replace_na(ru_gas, 0),
         E      = ru_gas * gas_gen,
         E_std  = (E - mean(E)) / sd(E))

write_csv(expo, "data/final/exposure_country.csv")
```

`is.na(ru_gas)` catches both net exporters and countries Eurostat simply does not cover. Go through every flagged country by hand: only structural net exporters get a zero; uncovered countries are a sample decision.

## Quality checks

Put these in `07_merge_checks.R` as `stopifnot()` lines or printed tables, so they rerun every time the panel is rebuilt. The panel counts as done only when all of them pass or each failure is explained in `codebook.md`.

Structure

- [ ] Exactly 31 × 120 = 3,720 rows; no duplicate `iso2`–`date` pairs
- [ ] Pre-war variables (`E`, controls) are constant within each country

Missing values

- [ ] A table of missing values by variable and country; no gaps in the main outcome on the main sample, every other gap listed
- [ ] `coal_share_fossil` is undefined where a country has no fossil generation in a month: decide NA or exclusion, and note it

Identities

- [ ] The single sources add up to total generation, within rounding
- [ ] Generation plus net imports equals demand
- [ ] Your intensity recompute matches Ember's `ci_lc`
- [ ] All shares lie between 0 and 1

Plausibility

- [ ] Plot `ci_lc` per country over time and look for jumps that come from reporting changes rather than the power mix
- [ ] Compare 2019 coal and gas shares from your monthly sums with Ember's yearly data for three countries
- [ ] Exposure: net exporters at zero; countries known for high Russian gas dependence near the top
- [ ] Weather: degree days peak in the right season in every country
- [ ] `iberia_cap` is 1 for exactly 19 months each in Spain and Portugal, and 0 everywhere else

Reproducibility

- [ ] Delete `data/intermediate/` and `data/final/`, rerun all scripts, and confirm the new panel is identical (`all.equal()`)

## Decisions to settle with Prof. Rausch

Take these to the check-in on 27 November with your proposed answer for each, so he only has to agree or object.

| Decision | Options | Your default |
| --- | --- | --- |
| Countries not covered by `nrg_ind_idogas` (check Switzerland, UK) | Drop; fill from direct imports by partner and flag | Fill and flag, drop in a robustness check |
| Net exporters | Exposure zero; exclude | Zero and flag, as in the exposé |
| Small or import-dominated systems (e.g. Malta, Luxembourg) | Keep; drop in a restricted sample | Keep, show a restricted sample |
| Pre-war generation shares | Ember monthly sums; Ember yearly data | Monthly sums, for consistency with the outcomes |
| Coal capacity | Single-fuel coal plants only; including coal-capable multi-fuel plants | Ask; whichever, the same rule for all countries |
| Direct emission factors | One factor per fuel; country-specific factors | One factor per fuel, from a single published source |
| Panel end | Dec 2024; extend into 2025 | Extend if weather data cover it, so you can test whether the effect fades |
