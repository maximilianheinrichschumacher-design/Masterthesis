"""
Master's thesis: Russian gas exposure and carbon intensity of electricity
Script: 1_download/12_era5_download.py
Purpose: Download the ERA5 energy indicators (Copernicus C3S, dataset
         sis-energy-global-reanalysis), per country (admin_0), 2010-2026.
         Set to DAILY resolution (1_day) on 8 Dec 2026 for the daily design:
         only wind (WON) and solar (SPV) exist daily; HDD/CDD/EDD and IWP
         are monthly only (degree days rebuilt daily in
         1_download/13_era5_t2m_grid.py, IWP monthly value per day).
         The monthly files (temporal_resolution "1_month", 23 Nov 2026)
         feed the weather controls in 2_build/22_monthly_panel.R (section 3.3).

Same request as "06. Era5/Era5api.txt" (23 Nov 2026). Replaces the
2015-2024 files downloaded in Oct/Nov 2026, so the weather controls cover
the whole panel (Ember and flows run to 2026).

Needs a CDS account, the dataset licence accepted on its CDS page, and the
personal access token in %USERPROFILE%/.cdsapirc:
    url: https://cds.climate.copernicus.eu/api
    key: <personal access token>

Output: a zip in "06. Era5/download_<YYYYMMDD>/", unpacked there. The CSVs
are moved next to the old ones only after the check in 2_build/22_monthly_panel.R.

Run: python code/1_download/12_era5_download.py
"""

import datetime
import pathlib
import zipfile

import cdsapi

RAW_ERA5 = pathlib.Path("C:/Masterarbeit_Daten/06. Era5")
out_dir = RAW_ERA5 / f"download_{datetime.date.today():%Y%m%d}"
out_dir.mkdir(parents=True, exist_ok=True)

dataset = "sis-energy-global-reanalysis"
request = {
    "spatial_coverage": "global",
    "technological_specification": ["ic6hh135e"],
    "spatial_resolution": ["admin_0"],
    "temporal_resolution": ["1_day"],
    "year": [str(y) for y in range(2010, 2027)],
    "month": [f"{m:02d}" for m in range(1, 13)],
    "version": "1_00",
    "file_format": "csv",
    "variable": [
        "installed_capacity_weighted_total_precipitation",   # IWP
        "solar_photovoltaic_generation_capacity_factor",     # SPV
        "wind_power_onshore_capacity_factor",                # WON
        "energy_degree_days",                                # EDD
        "cooling_degree_days",                               # CDD
        "heating_degree_days",                               # HDD
    ],
}

target = out_dir / "era5_energy_2010_2026.zip"
cdsapi.Client().retrieve(dataset, request).download(str(target))

# Unpack (zip from CDS; check member names stay inside out_dir)
with zipfile.ZipFile(target) as z:
    for name in z.namelist():
        dest = (out_dir / name).resolve()
        if out_dir.resolve() not in dest.parents:
            raise ValueError(f"unexpected path in zip: {name}")
    z.extractall(out_dir)

csvs = sorted(out_dir.rglob("*.csv"))
print(f"{len(csvs)} CSV files in {out_dir}")
