"""
Master's thesis: The Carbon Cost of Gas Dependence
Script: 1_download/15_epias_generation.py
Purpose: Download Turkish hourly electricity generation by fuel type from
         EPİAŞ Transparency Platform (2015-2024) and format it identically
         to ENTSO-E raw CSVs so downstream R scripts can process TUR
         seamlessly alongside all other countries.

Needs:
- eptr2 (pip install eptr2)
- EPİAŞ credentials in Windows user environment variables:
    setx EPIAS_USERNAME "<your_email>"
    setx EPIAS_PASSWORD "<your_password>"

Output: one CSV per year in
  C:/Masterarbeit_Daten/08. ENTSO-E/raw/TUR_<YYYY>.csv
  (index = time_utc, columns = "<ENTSO-E Type>|Actual Aggregated").
  Logs to C:/Masterarbeit_Daten/08. ENTSO-E/download_log.csv.

Run:
  python code/1_download/15_epias_generation.py --test
  python code/1_download/15_epias_generation.py
  python code/1_download/15_epias_generation.py --years 2021 2022 2023 2024
  python code/1_download/15_epias_generation.py --overwrite   (replace files)
"""

import argparse
import datetime
import os
import pathlib
import sys
import time

import pandas as pd
from eptr2 import EPTR2

RAW_DIR = pathlib.Path("C:/Masterarbeit_Daten/08. ENTSO-E/raw")
LOG_FILE = RAW_DIR.parent / "download_log.csv"
YEARS = range(2015, 2025)
PAUSE_S = 1.0

# Sources (as Ember, Electricity Data Methodology, country notes "Türkiye":
# "Licensed and unlicensed generation data are combined"):
#   rt-gen      Real-Time Generation of licensed plants, hourly by source
#   ren-ul-gen  YEKDEM license-exempt (unlicensed) generation, hourly by source
# 8 Dec 2026: the first version used 'uevm' with a mapping whose names did not
# match the uevm columns (dam, stoneCoal, asphaltite, naphtha were dropped),
# so TUR was ~25 % below Ember. The mappings below cover the column names of
# both endpoints; any unmapped numeric column stops the script.
# 'importExport' is excluded: only domestic generation enters the CI.
RTGEN_TO_ENTSOE = {
    "naturalGas": "Fossil Gas",
    "lng": "Fossil Gas",
    "lignite": "Fossil Brown coal/Lignite",
    "importCoal": "Fossil Hard coal",
    "blackCoal": "Fossil Hard coal",
    "asphaltiteCoal": "Fossil Hard coal",
    "fueloil": "Fossil Oil",
    "naphta": "Fossil Oil",
    "dammedHydro": "Hydro Water Reservoir",
    "river": "Hydro Run-of-river and pondage",
    "wind": "Wind Onshore",
    "sun": "Solar",
    "geothermal": "Geothermal",
    "biomass": "Biomass",
    "wasteheat": "Other",
}
UNLICENSED_TO_ENTSOE = {
    "ruzgar": "Wind Onshore",            # wind
    "gunes": "Solar",                     # solar
    "kanalTipi": "Hydro Run-of-river and pondage",  # canal-type hydro
    "biyokutle": "Biomass",               # biomass
    "biyogaz": "Biomass",                 # biogas
    "diger": "Other",                     # other
}
NOT_GENERATION = {"hour", "time", "total", "toplam", "importExport"}


def get_env_var(name: str) -> str:
    """Read variable from session env, else from Windows HKCU\\Environment."""
    val = os.getenv(name)
    if not val and sys.platform == "win32":
        import winreg
        try:
            with winreg.OpenKey(winreg.HKEY_CURRENT_USER, "Environment") as k:
                val, _ = winreg.QueryValueEx(k, name)
        except FileNotFoundError:
            val = None
    if not val:
        sys.exit(f"{name} not set. Run: setx {name} \"<value>\"")
    return val


def log(rows: list[dict]) -> None:
    out = pd.DataFrame(rows)
    out.to_csv(LOG_FILE, mode="a", header=not LOG_FILE.exists(), index=False)


def standardize_epias(df: pd.DataFrame, start_utc: pd.Timestamp,
                      end_utc: pd.Timestamp, mapping: dict) -> pd.DataFrame:
    """Convert TRT timestamps to UTC, slice exact UTC year, and aggregate
    EPİAŞ fuels into '<ENTSO-E Type>|Actual Aggregated' columns (in MW)."""
    # EPİAŞ returns ISO timestamps with +03:00 offset in column 'date'
    ts = pd.to_datetime(df["date"], utc=True)
    df = df.set_index(ts).sort_index()
    df = df[~df.index.duplicated(keep="first")]

    # Slice exact UTC calendar year [start_utc, end_utc)
    df = df.loc[(df.index >= start_utc) & (df.index < end_utc)].copy()

    # Every numeric column must be mapped or known as non-generation
    unmapped = [c for c in df.select_dtypes("number").columns
                if c not in mapping and c not in NOT_GENERATION]
    if unmapped:
        raise ValueError(f"Unmapped EPİAŞ columns: {unmapped}")

    # Map and sum multiple EPİAŞ columns that belong to the same ENTSO-E type
    mapped = {}
    for raw_col, entsoe_type in mapping.items():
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


def call_retry(client: EPTR2, endpoint: str, tries: int = 4, **kw):
    """EPİAŞ sometimes times out (8 Dec 2026: 2018); retry with a longer
    timeout and a growing pause."""
    for i in range(tries):
        try:
            return client.call(endpoint, request_kwargs={"timeout": 180}, **kw)
        except Exception:
            if i == tries - 1:
                raise
            time.sleep(30 * (i + 1))


def fetch_year(client: EPTR2, year: int) -> tuple[pd.DataFrame, str]:
    """Licensed (rt-gen) + unlicensed (ren-ul-gen) generation for one UTC
    year, queried month by month in TRT with a buffer of one day."""
    start_utc = pd.Timestamp(f"{year}-01-01 00:00:00", tz="UTC")
    end_utc = pd.Timestamp(f"{year + 1}-01-01 00:00:00", tz="UTC")
    query_start = pd.Timestamp(f"{year - 1}-12-31")
    query_end = pd.Timestamp(f"{year + 1}-01-01")

    lic, unl = [], []
    for m_start in pd.date_range(query_start, query_end, freq="MS"):
        s_str = m_start.strftime("%Y-%m-%d")
        e_str = (m_start + pd.offsets.MonthEnd(1)).strftime("%Y-%m-%d")
        d = call_retry(client, "rt-gen", start_date=s_str, end_date=e_str)
        if d is not None and len(d) > 0:
            lic.append(d)
        time.sleep(PAUSE_S)
        u = call_retry(client, "ren-ul-gen", start_date=s_str, end_date=e_str)
        if u is not None and len(u) > 0:
            unl.append(u)
        time.sleep(PAUSE_S)

    if not lic:
        raise RuntimeError(f"No rt-gen data from EPİAŞ for {year}")
    out = standardize_epias(pd.concat(lic, ignore_index=True),
                            start_utc, end_utc, RTGEN_TO_ENTSOE)
    status = "rtgen"
    if unl:
        u = standardize_epias(pd.concat(unl, ignore_index=True),
                              start_utc, end_utc, UNLICENSED_TO_ENTSOE)
        out = out.add(u.reindex(out.index), fill_value=0)
        status = "rtgen+unlicensed"
    return out, status


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--test", action="store_true",
                    help="TUR, January 2019 only; prints a summary")
    ap.add_argument("--years", nargs="*", type=int, default=list(YEARS))
    ap.add_argument("--overwrite", action="store_true",
                    help="replace existing TUR files")
    args = ap.parse_args()

    client = EPTR2(
        username=get_env_var("EPIAS_USERNAME"),
        password=get_env_var("EPIAS_PASSWORD"),
    )
    RAW_DIR.mkdir(parents=True, exist_ok=True)

    if args.test:
        df, status = fetch_year(client, 2019)
        df = df.loc[df.index < pd.Timestamp("2019-02-01", tz="UTC")]
        print(f"Status: {status}  TWh Jan 2019: {df.sum().sum() / 1e6:.2f}")
        print(f"Rows: {len(df)}  from {df.index.min()} to {df.index.max()}")
        print(f"Resolution: {df.index.to_series().diff().mode().iloc[0]}")
        print("Columns:")
        for c in df.columns:
            print(f"  {c:55s} mean {df[c].mean():10.1f} MW  "
                  f"NA {df[c].isna().sum()}")
        return

    for year in args.years:
        out_file = RAW_DIR / f"TUR_{year}.csv"
        if out_file.exists() and not args.overwrite:
            continue

        entry = {
            "iso3": "TUR",
            "code": "TR_EPIAS",
            "start": f"{year}-01-01",
            "end": f"{year + 1}-01-01",
            "time": datetime.datetime.now().isoformat(),
        }
        try:
            df, endpoint = fetch_year(client, year)
            df.to_csv(out_file)
            entry.update({
                "status": f"ok_{endpoint}",
                "rows": len(df),
                "n_types": df.shape[1],
            })
        except Exception as e:
            entry.update({
                "status": f"error: {type(e).__name__}: {e}"[:300],
                "rows": 0,
            })

        log([entry])
        print(f"TUR {year}: {entry['status']} ({entry['rows']} rows)",
              flush=True)


if __name__ == "__main__":
    main()