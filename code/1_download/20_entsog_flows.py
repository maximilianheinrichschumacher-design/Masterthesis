"""
Master's thesis: The Carbon Cost of Gas Dependence
Script: 1_download/20_entsog_flows.py
Purpose: Daily physical gas flows from the ENTSOG Transparency Platform,
         2015-2024 (11 Dec 2026; revises the 8 Dec decision that a daily
         ENTSOG build was disproportionate):
           - all cross-border interconnection points (from-country differs
             from to-country), incl. the Russian routes: Nord Stream
             (Greifswald, Lubmin II), Yamal (Mallnow), Ukraine transit
             (Velke Kapusany, Beregdaroc/VIP Bereg, Isaccea, Budince, ...),
             TurkStream (Strandzha 2), Imatra, Narva, Varska, Luhamaa,
             Kotlovka
           - LNG terminals and domestic production into transmission
             (context: the replacement supply)
         Uses: part 2 shift-share (pre-war Russian share x daily Russian
         supply), dating the supply cuts (crisis periods K_t), descriptive
         figures.

API: https://transparency.entsog.eu/api/v1/ (public, no key).
  interconnections   point metadata (from/to country, system, operator)
  operationalData    indicator "Physical Flow", periodType day, kWh/d,
                     gas day 06:00-06:00 CET
All points per month in pages of 1,000 rows, filtered to the kept points
afterwards (the point filter of the API does not work reliably). Existing
months are skipped, errors are logged and a rerun picks them up.
The API serves only the last 5 years (rolling; from Dec 2021 as of
11 Dec 2026). Older months return an "archived" message and are logged as
such; they come from the TP Archives (separate step).

Output: C:/Masterarbeit_Daten/10. ENTSOG/interconnections.csv   (metadata)
        C:/Masterarbeit_Daten/10. ENTSOG/flows/<YYYY>_<MM>.csv
          (period_from, point_key, operator_key, direction, value_kwh_d,
           unit, flow_status, is_na)
        C:/Masterarbeit_Daten/10. ENTSOG/download_log.csv

Run: python code/1_download/20_entsog_flows.py
"""

import argparse
import datetime
import pathlib
import time

import pandas as pd
import requests

API = "https://transparency.entsog.eu/api/v1"
BASE = pathlib.Path("C:/Masterarbeit_Daten/10. ENTSOG")
FLOWS = BASE / "flows"
LOG = BASE / "download_log.csv"
YEARS = range(2015, 2025)
PAUSE_S = 0.5


class Archived(Exception):
    """Older than the rolling 5-year window of the API: TP Archives instead."""


def get(endpoint, params, tries=30):
    for attempt in range(tries):
        try:
            r = requests.get(f"{API}/{endpoint}", params=params, timeout=300)
            if r.status_code == 200 and "Too many exports" not in r.text[:100]:
                return r.json()
            if "No result" in r.text[:100]:
                return None
            if "archived" in r.text[:200]:   # API serves only the last 5 years (11 Dec 2026)
                raise Archived(params.get("from"))
        except (requests.RequestException, ValueError):
            pass
        time.sleep(min(60 * (attempt + 1), 600))   # "Too many exports are running": server throttle, wait up to 10 min
    raise RuntimeError(f"{endpoint} failed after {tries} tries: {params}")


def points():
    d = get("interconnections", {"limit": -1})["interconnections"]
    meta = pd.DataFrame(d)
    meta.to_csv(BASE / "interconnections.csv", index=False)
    cross = (meta.fromCountryKey.notna() & meta.toCountryKey.notna()
             & (meta.fromCountryKey != meta.toCountryKey))
    supply = meta.fromInfrastructureTypeLabel.isin(["LNG Terminals", "Production"])
    keep = meta[(cross | supply) & (meta.isInvalid != True)]
    return set(keep.pointKey)


COLS = {"periodFrom": "period_from", "pointKey": "point_key", "operatorKey": "operator_key",
        "directionKey": "direction", "value": "value_kwh_d", "unit": "unit",
        "flowStatus": "flow_status", "isNA": "is_na"}


def fetch_month(m_start, m_end):
    """All points, one month. The API filter by point does not work
    reliably (11 Dec 2026), so everything is fetched in pages of 1,000 rows
    (larger limits are cut silently) and filtered afterwards."""
    rows, offset = [], 0
    while True:
        d = get("operationalData", {
            "indicator": "Physical Flow", "periodType": "day", "timezone": "CET",
            "from": m_start.strftime("%Y-%m-%d"), "to": m_end.strftime("%Y-%m-%d"),
            "limit": 1000, "offset": offset})
        page = (d or {}).get("operationalData", [])
        rows += page
        offset += 1000
        time.sleep(PAUSE_S)
        # 12 Dec 2026: meta.total only echoes the page size (1000), and short
        # pages occur mid-stream (958 rows at offset 1000 of Feb 2022), so the
        # only reliable end is an empty page / "No result found" (404).
        if not page:
            return rows


def main():
    ap = argparse.ArgumentParser()
    # 12 Dec 2026: months before the rolling 5-year window only return
    # "archived" (about a minute each); --start 2021-12 skips them.
    ap.add_argument("--start", default=f"{min(YEARS)}-01", help="first month, YYYY-MM")
    args = ap.parse_args()
    FLOWS.mkdir(parents=True, exist_ok=True)
    keep = points()
    print(f"{len(keep)} points kept (cross-border, LNG, production)", flush=True)
    for m in pd.date_range(f"{args.start}-01", f"{max(YEARS)}-12-01", freq="MS"):
        f = FLOWS / f"{m:%Y_%m}.csv"
        if f.exists():
            continue
        m_end = m + pd.offsets.MonthEnd(0)
        entry = {"month": f"{m:%Y-%m}", "time": datetime.datetime.now().isoformat()}
        try:
            df = pd.DataFrame(fetch_month(m, m_end))
            df = df[df.pointKey.isin(keep)].rename(columns=COLS)[list(COLS.values())]
            df = df.drop_duplicates()
            df.to_csv(f, index=False)
            entry.update(status="ok", rows=len(df), points=df.point_key.nunique())
        except Exception as e:
            entry.update(status=f"error: {type(e).__name__}: {e}"[:300], rows=0, points=0)
        pd.DataFrame([entry]).to_csv(LOG, mode="a", header=not LOG.exists(), index=False)
        print(f"{m:%Y-%m}: {entry['status'][:60]} ({entry['rows']} rows, {entry['points']} points)",
              flush=True)


if __name__ == "__main__":
    main()
