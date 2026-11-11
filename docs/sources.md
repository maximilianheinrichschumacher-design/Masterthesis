# Data sources

One row per dataset: what it is, where it comes from, when it was downloaded and which filters were applied. This becomes the data appendix.

| Dataset | Code / file | Provider | Download date | Filters applied | Used for |
| --- | --- | --- | --- | --- | --- |
| Monthly electricity data | `release_generation_monthly_lower.csv` | Ember | TODO | Area type "Country or economy"; excl. RUS, UKR, BLR | Outcomes, pre-war generation shares |
| Natural gas import dependency by origin | `nrg_ind_idogas` | Eurostat (API, `eurostat` package) | at each run (TODO: save dated copy) | partner RU, TOTAL, NO, QA, US, UK, NG, DZ; G3000; PC; 2015–2020 | Exposure factor RU_i |
| Gas balance | `nrg_cb_gas` | Eurostat (API) | at each run | NRG_E, FC, FC_E, FC_NE, ID, IC_CAL, IC_OBS; G3000; TJ_GCV; 2010–2024 | Alternative exposure |
| Oil imports by partner | `nrg_ti_oil` | Eurostat (API) | at each run | RU, TOTAL; O4000; THS_T; 2010–2024 | Robustness exposure |
| Solid fossil fuel imports by partner | `nrg_ti_sff` | Eurostat (API) | at each run | RU, TOTAL; C0000X0350-0370; THS_T; 2010–2024 | Russian coal share (control × time) |
| Electricity capacity | `nrg_inf_epc` | Eurostat (API) | at each run | CAP_NET_ELC; TOTAL operator; MW; 2010–2024 | Coal capacity share |
| Gas Trade Flows (physical flows by border point, monthly, mcm) | `Export_GTF_IEA_202608.xlsx` | IEA (free account) | 11 Nov 2026 | Oct 2008 - Aug 2026; used 2013-2020 | Flow-based Russian share of gas supply |
| Gas imports / exports by partner | `nrg_ti_gas`, `nrg_te_gas` | Eurostat (API) | at each run | G3000; MIO_M3; 2015-2020 | Eurostat formula for the Russian supply share |
| Weather indicators | ERA5 T639 files (HDD, CDD, EDD, WON, SPV, IWP) | Copernicus C3S | TODO | Country level (ADM0), monthly | Weather controls |
| Hand-coded indicators | `ets`, `iberia_cap`, `pipeline_ru` | see data build guide | — | — | Robustness (to do) |

Note: the Eurostat tables are currently downloaded live every time `02_build_panel.R` runs, so the numbers can change when Eurostat revises them. The data build guide recommends saving a dated copy once (`data/raw/<code>_<date>.csv`).
