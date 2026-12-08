"""
Master's thesis: The Carbon Cost of Gas Dependence
Script: 1_download/16_neso_gbr_generation.py
Purpose: Download Great Britain's half-hourly electricity generation mix
         (2015-2024) from the National Energy System Operator (NESO) Open Data
         Portal (no API key required) to replace missing post-Brexit ENTSO-E
         data and ensure a consistent 2015-2024 series for GBR.

Needs:
- requests, pandas (already installed with entsoe-py)

Output: one CSV per year in
  C:/Masterarbeit_Daten/08. ENTSO-E/raw/GBR_<YYYY>.csv
  (index = time_utc at 30-min resolution, columns = '<ENTSO-E Type>|Actual Aggregated'
  in MW). Logs to C:/Masterarbeit_Daten/08. ENTSO-E/download_log.csv.

Run:
  python code/1_download/16_neso_gbr_generation.py --test
  python code/1_download/16_neso_gbr_generation.py --overwrite
"""

import argparse
import datetime
import io
import pathlib
import requests
import pandas as pd

RAW_DIR = pathlib.Path("C:/Masterarbeit_Daten/08. ENTSO-E/raw")
LOG_FILE = RAW_DIR.parent / "download_log.csv"
YEARS = range(2015, 2025)

# NESO CKAN dataset metadata endpoint (resolves current CSV download URL)
NESO_PACKAGE_API = (
    "https://api.neso.energy/api/3/action/package_show?id=historic-generation-mix"
)
# Direct fallback URL if CKAN metadata endpoint is temporarily unreachable
NESO_DIRECT_CSV = (
    "https://api.neso.energy/dataset/88313ae5-94e4-4ddc-a790-593554d8c6b9/"
    "resource/f93d1835-75bc-43e5-84ad-12472b180a98/download/df_fuel_ckan.csv"
)

# Mapping from NESO columns (MW) to ENTSO-E PSR Type names.
# 'IMPORTS' and 'STORAGE' (pumped storage) are excluded so only domestic
# generation enters the Carbon Intensity calculation.
NESO_TO_ENTSOE = {
    "GAS": "Fossil Gas",
    "COAL": "Fossil Hard coal",
    "NUCLEAR": "Nuclear",
    "WIND": "Wind Onshore",
    "WIND_EMB": "Wind Onshore",
    "HYDRO": "Hydro Run-of-river and pondage",
    "BIOMASS": "Biomass",
    "SOLAR": "Solar",
    "OTHER": "Other",
}


def resolve_csv_url() -> str:
    """Fetch the latest CSV download URL from NESO's CKAN API."""
    try:
        r = requests.get(NESO_PACKAGE_API, timeout=20)
        r.raise_for_status()
        resources = r.json()["result"]["resources"]
        for res in resources:
            if res.get("format", "").upper() == "CSV" and res.get("url"):
                return res["url"]
    except Exception:
        pass
    return NESO_DIRECT_CSV


def log(rows: list[dict]) -> None:
    out = pd.DataFrame(rows)
    out.to_csv(LOG_FILE, mode="a", header=not LOG_FILE.exists(), index=False)


def download_and_standardize() -> pd.DataFrame:
    """Download the full NESO historic CSV and map columns to ENTSO-E schema."""
    url = resolve_csv_url()
    print(f"Downloading NESO Historic Generation Mix from:\n  {url}", flush=True)
    resp = requests.get(url, timeout=120)
    resp.raise_for_status()

    df = pd.read_csv(io.BytesIO(resp.content))
    df.columns = [c.strip().upper() for c in df.columns]

    # NESO DATETIME column is already in UTC (ISO 8601)
    ts = pd.to_datetime(df["DATETIME"], utc=True)
    df = df.set_index(ts).sort_index()
    df = df[~df.index.duplicated(keep="first")]

    mapped = {}
    for raw_col, entsoe_type in NESO_TO_ENTSOE.items():
        if raw_col in df.columns:
            col_name = f"{entsoe_type}|Actual Aggregated"
            vals = pd.to_numeric(df[raw_col], errors="coerce").fillna(0.0)
            if col_name in mapped:
                mapped[col_name] = mapped[col_name] + vals
            else:
                mapped[col_name] = vals

    out = pd.DataFrame(mapped, index=df.index)
    out.index.name = "time_utc"
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--test", action="store_true",
                    help="GBR, January 2019 only; prints a summary")
    ap.add_argument("--years", nargs="*", type=int, default=list(YEARS))
    ap.add_argument("--overwrite", action="store_true",
                    help="Overwrite existing GBR_<YYYY>.csv files (recommended "
                         "if pre-2021 ENTSO-E files exist)")
    args = ap.parse_args()

    RAW_DIR.mkdir(parents=True, exist_ok=True)
    full_df = download_and_standardize()

    if args.test:
        df = full_df.loc["2019-01-01":"2019-01-31 23:30:00"]
        print(f"Rows: {len(df)}  from {df.index.min()} to {df.index.max()}")
        print(f"Resolution: {df.index.to_series().diff().mode().iloc[0]}")
        print("Columns:")
        for c in df.columns:
            print(f"  {c:55s} mean {df[c].mean():10.1f} MW  "
                  f"NA {df[c].isna().sum()}")
        return

    for year in args.years:
        out_file = RAW_DIR / f"GBR_{year}.csv"
        if out_file.exists() and not args.overwrite:
            print(f"GBR {year}: skipped (already exists; use --overwrite)",
                  flush=True)
            continue

        start_utc = pd.Timestamp(f"{year}-01-01 00:00:00", tz="UTC")
        end_utc = pd.Timestamp(f"{year + 1}-01-01 00:00:00", tz="UTC")
        df_y = full_df.loc[(full_df.index >= start_utc) & (full_df.index < end_utc)]

        entry = {
            "iso3": "GBR",
            "code": "GB_NESO",
            "start": f"{year}-01-01",
            "end": f"{year + 1}-01-01",
            "time": datetime.datetime.now().isoformat(),
            "status": "ok_neso" if len(df_y) > 0 else "no_data",
            "rows": len(df_y),
            "n_types": df_y.shape[1] if len(df_y) > 0 else 0,
        }
        if len(df_y) > 0:
            df_y.to_csv(out_file)
        log([entry])
        print(f"GBR {year}: {entry['status']} ({entry['rows']} rows)", flush=True)


if __name__ == "__main__":
    main()