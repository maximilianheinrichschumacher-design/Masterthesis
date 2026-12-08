"""
Master's thesis: The Carbon Cost of Gas Dependence
Script: 1_download/13_era5_t2m_grid.py
Purpose: Download what is needed to rebuild the C3S heating and cooling
         degree days at DAILY resolution (decision 8 Dec 2026):
         1. Daily mean 2m temperature on the 0.25 degree ERA5 grid, Europe
            (CDS dataset derived-era5-single-levels-daily-statistics),
            one request per year (CDS cost limit 400 per request).
         2. The C3S population weights and the country mask used for the
            degree-day aggregation (dataset sis-energy-global-reanalysis,
            static fields, 0.25 degree).

Why: the C3S energy dataset gives HDD/CDD only monthly, and its gridded
2m temperature only hourly and global (several hundred GB). C3S computes
HDD/CDD from daily mean 2m temperature per grid cell (HDD = 18 - T if
T < 15 C; CDD = T - 21 if T >= 24 C) and aggregates them to countries with
population weights (Product User Guide, "Electricity and Energy Demand
Models", section 2.1, https://confluence.ecmwf.int/x/rGYEJQ). The daily
values are built in R afterwards and checked against the monthly C3S
HDD/CDD in the panel.

Time zone: daily means over UTC days (utc+00:00). The guide does not state
the time zone; the monthly check will show whether it matters.

Area: N 72, W -32, S 27, E 45 (covers all sample countries incl. Azores,
Canary Islands, Cyprus, Turkey).

Needs the CDS token in %USERPROFILE%/.cdsapirc and the licences of both
datasets accepted on their CDS pages.

Output: "06. Era5/t2m_daily_grid/t2m_daily_mean_<year>.nc" and
        "06. Era5/masks/c3s_popweights_masks.<ext>". Existing files are
        skipped, so the script can be restarted.

Run: python code/1_download/13_era5_t2m_grid.py [--years 2019] [--masks-only]
"""

import argparse
import pathlib

import cdsapi

RAW_ERA5 = pathlib.Path("C:/Masterarbeit_Daten/06. Era5")
T2M_DIR = RAW_ERA5 / "t2m_daily_grid"
MASK_DIR = RAW_ERA5 / "masks"
AREA = [72, -32, 27, 45]          # N, W, S, E
YEARS = range(2015, 2025)         # daily design 2015-2024 (ENTSO-E)


def download_t2m(client, year):
    target = T2M_DIR / f"t2m_daily_mean_{year}.nc"
    if target.exists():
        print(f"skip {target.name}")
        return
    request = {
        "product_type": "reanalysis",
        "variable": ["2m_temperature"],
        "year": str(year),
        "month": [f"{m:02d}" for m in range(1, 13)],
        "day": [f"{d:02d}" for d in range(1, 32)],
        "daily_statistic": "daily_mean",
        "time_zone": "utc+00:00",
        "frequency": "1_hourly",
        "area": AREA,
    }
    tmp = target.with_suffix(".part")
    client.retrieve("derived-era5-single-levels-daily-statistics",
                    request).download(str(tmp))
    tmp.rename(target)
    print(f"done {target.name}")


def download_masks(client):
    if any(MASK_DIR.glob("c3s_popweights_masks.*")):
        print("skip masks")
        return
    request = {
        "variable": ["population_weighting_coefficients",
                     "country_aggregation_mask_for_energy_demand"],
        "spatial_resolution": ["0_25_degree"],
        "version": ["1_00"],
        "file_format": ["netcdf_4"],
    }
    tmp = MASK_DIR / "c3s_popweights_masks.part"
    client.retrieve("sis-energy-global-reanalysis", request).download(str(tmp))
    # CDS may return a zip with several netcdf files; keep the extension right
    with open(tmp, "rb") as f:
        ext = "zip" if f.read(2) == b"PK" else "nc"
    tmp.rename(MASK_DIR / f"c3s_popweights_masks.{ext}")
    print(f"done masks ({ext})")


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--years", nargs="*", type=int, default=list(YEARS))
    ap.add_argument("--masks-only", action="store_true")
    args = ap.parse_args()

    T2M_DIR.mkdir(parents=True, exist_ok=True)
    MASK_DIR.mkdir(parents=True, exist_ok=True)
    client = cdsapi.Client()

    download_masks(client)
    if not args.masks_only:
        for y in args.years:
            download_t2m(client, y)
