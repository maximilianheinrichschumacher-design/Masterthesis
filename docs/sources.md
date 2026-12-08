# Data sources

One row per dataset: what it is, where it comes from, when it was downloaded and which filters were applied. This becomes the data appendix.

| Dataset | Code / file | Provider | Download date | Filters applied | Used for |
| --- | --- | --- | --- | --- | --- |
| Monthly electricity data | `release_generation_monthly_lower.csv` | Ember | TODO | Area type "Country or economy"; excl. RUS, UKR, BLR | Outcomes, pre-war generation shares |
| Natural gas import dependency by origin | `nrg_ind_idogas` | Eurostat (API, `eurostat` package) | 18 Nov 2026 (frozen, `data/raw/eurostat/`) | partner RU, TOTAL, NO, QA, US, UK, NG, DZ; G3000; PC; 2015–2020 | Exposure factor RU_i |
| Gas balance | `nrg_cb_gas` | Eurostat (API) | 18 Nov 2026 (frozen) | NRG_E, FC, FC_E, FC_NE, ID, IC_CAL, IC_OBS; G3000; TJ_GCV; 2010–2024 | Alternative exposure |
| Oil imports by partner | `nrg_ti_oil` | Eurostat (API) | 18 Nov 2026 (frozen) | RU, TOTAL; O4000; THS_T; 2010–2024 | Robustness exposure |
| Solid fossil fuel imports by partner | `nrg_ti_sff` | Eurostat (API) | 18 Nov 2026 (frozen) | RU, TOTAL; C0000X0350-0370; THS_T; 2010–2024 | Russian coal share (control × time) |
| Electricity capacity | `nrg_inf_epc` | Eurostat (API) | 18 Nov 2026 (frozen) | CAP_NET_ELC; TOTAL operator; MW; 2010–2024 | Coal capacity share |
| Gas Trade Flows (physical flows by border point, monthly, mcm) | `Export_GTF_IEA_202608.xlsx` | IEA (free account) | 11 Nov 2026 | Oct 2008 - Aug 2026; used 2008-2026 (2008-2009 only for imputation) | Flow-based Russian share of gas supply (annual, monthly, windows) |
| Gas imports / exports by partner | `nrg_ti_gas`, `nrg_te_gas` | Eurostat (API) | 18 Nov 2026 (frozen) | G3000; MIO_M3; 2015-2021 | Eurostat formula for the Russian supply share |
| Monthly gas balance | `nrg_cb_gasm` | Eurostat (API) | 18 Nov 2026 (frozen) | IPRD; G3000; MIO_M3 | Monthly production for monthly / window flow shares |
| Physical gas flows at border points (daily, kWh/d) | ENTSOG Transparency Platform API, `operationaldatas`, indicator Physical Flow | ENTSOG | 12 Nov 2026 (cached as CSV in `C:/Masterarbeit_Daten/02. Gas Imports/ENTSOG`) | 2021-01 - 2026-10; 20 point directions mapped in `code/1_download/11_entsog_flows.R`; API serves only the last five years | Fills months where the IEA Gas Trade Flows are N/A |
| Weather indicators | ERA5 energy indicators `sis-energy-global-reanalysis` (HDD, CDD, EDD, WON, SPV, IWP); download script `code/1_download/12_era5_download.py` | Copernicus C3S | 23 Nov 2026 (Jan 2010 – Oct 2026; replaces the 2015–2024 files from Oct 2026, archived in `06. Era5/archive_2015_2024_turbine2p5MW`) | Country level (ADM0), monthly, version 1_00, technological_specification ic6hh135e: onshore wind for a 6 MW turbine at 135 m hub height (before: 2.5 MW, 100 m; other variables identical) | Weather controls |
| Hand-coded indicators | `eu27`, `ets`, `iberia_cap`, `pipeline_ru`, `pipeline_ru_ukr` (country lists and dates in `code/00_setup.R`) | see below | 18 Nov 2026 | — | Robustness: EU-only / EU-ETS samples, no-Iberia sample, pipeline exposure |
| Gas pipeline network | SciGRID_gas IGGIELGN v1.1.2 (PipeSegments, BorderPoints, LNGs), raw_dir "98. Gas Pipelines/SciGRID_gas_IGGIELGN_v1.1.2" | DLR, Zenodo [10.5281/zenodo.4767098](https://zenodo.org/records/4767098), CC-BY 4.0 | 23 Nov 2026 | Cropped to the map extent; faint background network and LNG terminal locations (matched by name; terminals missing in SciGRID geocoded with OpenStreetMap Nominatim, cache `98. Gas Pipelines/lng_terminals_osm_geocoded.csv`). Named pipeline routes are simplified waypoints in `code/3_describe/32_pipeline_maps.R` | Pipeline maps (descriptive only) |

### Sources for the hand-coded indicators

- **`ets`**: EU ETS coverage under Directive 2003/87/EC. Croatia joined on 1 Jan 2013. Norway has been in it since 2008 through the EEA Agreement. The United Kingdom left the EU ETS at the end of the Brexit transition period (31 Dec 2020); the UK ETS started on 1 Jan 2021. The agreement linking the Swiss and EU ETS entered into force on 1 Jan 2020. Source: European Commission, DG CLIMA, EU ETS pages (TODO: add exact URLs and access date).
- **`iberia_cap`**: Spain, Real Decreto-ley 10/2022 (13 May 2022), approved by the European Commission in June 2022 (state aid case SA.102454; TODO: verify number and date), applied from 15 June 2022, extended until 31 Dec 2023 (TODO: cite the extension and access date).
- **`pipeline_ru`, `pipeline_ru_ukr`**: border entry points from the IEA Gas Trade Flows (entry-point names; TODO: confirm with the ENTSOG Transmission Capacity Map) (direct imports from Russia/Belarus 2017–2019, `ru_direct_mcm_m`). The flow data confirm every coded country except Latvia (Korneti), where the IEA data record no direct Russian imports.

Note: all Eurostat tables are frozen since 18 Nov 2026. `get_eurostat_frozen()` (`code/00_setup.R`) downloads each query once, saves it as `data/raw/eurostat/<id>_<hash>_<YYYYMMDD>.rds` and lists it in `data/raw/eurostat/manifest.csv`; later runs read the saved copy. To refresh a table, delete its file, rerun and log the new date here.
