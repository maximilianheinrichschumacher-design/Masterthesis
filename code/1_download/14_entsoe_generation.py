"""
Master's thesis: The Carbon Cost of Gas Dependence
Script: 1_download/14_entsoe_generation.py
Purpose: Download ENTSO-E Transparency Platform "Actual Generation per
         Production Type" (document type A75, process type A16) per
         country, 2015-2024, at the original resolution (15 min / 30 min /
         60 min). Daily aggregation, mapping to Ember categories and the
         daily CI are done later in R.

Decision: frequency option B (daily, all countries), decisions_log.md,
7 Dec 2026.

Needs:
  - entsoe-py (pip install entsoe-py), tested with 1.0.0
  - the personal API token in the user environment variable ENTSOE_API_KEY
    (setx ENTSOE_API_KEY "..."). The token is never written to disk here.

Output: one CSV per country and year in
  C:/Masterarbeit_Daten/08. ENTSO-E/raw/<ISO3>_<YYYY>.csv
  (index = UTC timestamp, columns = production type / aggregated vs
  consumption). Files that already exist are skipped, so the script can be
  rerun after a crash. Countries/years without data are recorded in
  download_log.csv in the same folder.

Run:
  python code/1_download/14_entsoe_generation.py --test      # DEU, January 2019 only
  python code/1_download/14_entsoe_generation.py             # full download
  python code/1_download/14_entsoe_generation.py --countries DEU POL --years 2019 2020
"""

import argparse
import datetime
import os
import pathlib
import sys
import time

import pandas as pd
from entsoe import EntsoePandasClient
from entsoe.exceptions import NoMatchingDataError

RAW_DIR = pathlib.Path("C:/Masterarbeit_Daten/08. ENTSO-E/raw")
LOG_FILE = RAW_DIR.parent / "download_log.csv"
YEARS = range(2015, 2025)
PAUSE_S = 1.0  # well below the limit of ~400 requests per minute

# Panel ISO3 -> entsoe-py country/control-area code.
# Countries not on the platform are listed so the log documents them.
COUNTRIES = {
    "ALB": "AL", "AUT": "AT", "BEL": "BE", "BGR": "BG", "BIH": "BA",
    "CHE": "CH", "CYP": "CY", "CZE": "CZ", "DEU": "DE", "DNK": "DK",
    "ESP": "ES", "EST": "EE", "FIN": "FI", "FRA": "FR", "GBR": "GB",
    "GRC": "GR", "HRV": "HR", "HUN": "HU", "IRL": "IE", "ITA": "IT",
    "LTU": "LT", "LUX": "LU", "LVA": "LV", "MKD": "MK", "MLT": "MT",
    "MNE": "ME", "NLD": "NL", "NOR": "NO", "POL": "PL", "PRT": "PT",
    "ROU": "RO", "SRB": "RS", "SVK": "SK", "SVN": "SI", "SWE": "SE",
    "TUR": "TR", "XKX": "XK",
}


def get_token() -> str:
    """Read ENTSOE_API_KEY from the session, else from the Windows user env."""
    token = os.getenv("ENTSOE_API_KEY")
    if not token and sys.platform == "win32":
        import winreg
        try:
            with winreg.OpenKey(winreg.HKEY_CURRENT_USER, "Environment") as k:
                token, _ = winreg.QueryValueEx(k, "ENTSOE_API_KEY")
        except FileNotFoundError:
            token = None
    if not token:
        sys.exit("ENTSOE_API_KEY not set. Run: setx ENTSOE_API_KEY \"<token>\"")
    return token


def flatten_columns(df: pd.DataFrame) -> pd.DataFrame:
    """MultiIndex (type, Actual Aggregated/Consumption) -> 'type|kind'."""
    if isinstance(df.columns, pd.MultiIndex):
        df.columns = ["|".join(str(c) for c in col) for col in df.columns]
    return df


def query_by_month(client, code, start, end) -> pd.DataFrame:
    """Fallback: query month by month, give every month 'type|kind'
    columns (flat columns are generation, i.e. 'Actual Aggregated'),
    then concatenate. Months without data are skipped."""
    parts = []
    for m_start in pd.date_range(start, end, freq="MS", inclusive="left"):
        m_end = min(m_start + pd.offsets.MonthBegin(1), end)
        try:
            d = client.query_generation(code, start=m_start, end=m_end,
                                        psr_type=None)
        except NoMatchingDataError:
            continue
        if isinstance(d.columns, pd.MultiIndex):
            d = flatten_columns(d)
        else:
            d.columns = [f"{c}|Actual Aggregated" for c in d.columns]
        parts.append(d)
        time.sleep(PAUSE_S)
    if not parts:
        raise NoMatchingDataError
    df = pd.concat(parts).sort_index()
    return df[~df.index.duplicated(keep="first")]


def log(rows: list[dict]) -> None:
    out = pd.DataFrame(rows)
    out.to_csv(LOG_FILE, mode="a", header=not LOG_FILE.exists(), index=False)


def download(client, iso3, code, start, end, out_file) -> dict:
    status = "ok"
    entry = {"iso3": iso3, "code": code, "start": start.date(),
             "end": end.date(), "time": datetime.datetime.now().isoformat()}
    try:
        try:
            df = client.query_generation(code, start=start, end=end,
                                         psr_type=None)
        except NotImplementedError:
            # entsoe-py splits the year into months and fails to concat when
            # some months have MultiIndex columns (generation + consumption)
            # and others flat ones (8 Dec 2026: FIN 2015, GBR 2015, HUN 2018)
            df = query_by_month(client, code, start, end)
            status = "ok_monthwise"
    except NoMatchingDataError:
        return {**entry, "status": "no_data", "rows": 0}
    except Exception as e:  # network errors, unknown area codes, ...
        return {**entry, "status": f"error: {type(e).__name__}: {e}"[:300],
                "rows": 0}
    df = flatten_columns(df)
    df.index = df.index.tz_convert("UTC")
    df.index.name = "time_utc"
    df.to_csv(out_file)
    return {**entry, "status": status, "rows": len(df),
            "n_types": df.shape[1]}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--test", action="store_true",
                    help="DEU, January 2019 only; prints a summary")
    ap.add_argument("--countries", nargs="*", default=list(COUNTRIES))
    ap.add_argument("--years", nargs="*", type=int, default=list(YEARS))
    args = ap.parse_args()

    client = EntsoePandasClient(api_key=get_token())
    RAW_DIR.mkdir(parents=True, exist_ok=True)

    if args.test:
        start = pd.Timestamp("2019-01-01", tz="Europe/Brussels")
        end = pd.Timestamp("2019-02-01", tz="Europe/Brussels")
        df = client.query_generation("DE", start=start, end=end)
        df = flatten_columns(df)
        print(f"Rows: {len(df)}  from {df.index.min()} to {df.index.max()}")
        print(f"Resolution: {df.index.to_series().diff().mode().iloc[0]}")
        print("Columns:")
        for c in df.columns:
            print(f"  {c:55s} mean {df[c].mean():10.1f} MW  "
                  f"NA {df[c].isna().sum()}")
        return

    for iso3 in args.countries:
        code = COUNTRIES[iso3]
        for year in args.years:
            out_file = RAW_DIR / f"{iso3}_{year}.csv"
            if out_file.exists():
                continue
            start = pd.Timestamp(f"{year}-01-01", tz="UTC")
            end = pd.Timestamp(f"{year + 1}-01-01", tz="UTC")
            entry = download(client, iso3, code, start, end, out_file)
            log([entry])
            print(f"{iso3} {year}: {entry['status']} ({entry['rows']} rows)",
                  flush=True)
            time.sleep(PAUSE_S)


if __name__ == "__main__":
    main()

