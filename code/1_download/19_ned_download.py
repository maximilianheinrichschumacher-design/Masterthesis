"""
Master's thesis: The Carbon Cost of Gas Dependence
Script: 1_download/19_ned_download.py
Purpose: Hourly Dutch generation from the Nationaal Energie Dashboard
         (NED, ned.nl), 2016-2024, for the NLD fix (10 Dec 2026):
           type 2   Solar          all solar incl. small-scale / behind the
                                   meter (model estimate; ENTSO-E records
                                   at most 0.5 TWh/yr of it)
           type 1   Wind           onshore (model estimate)
           type 17  WindOffshore   (ENTSO-E measurement, model where missing)
           type 27  ElectricityMix CO2 factor of the Dutch mix (check only)
         Fossil types exist in NED only from 2021 and are ENTSO-E data, so
         they are not downloaded. Data start on 25 Jan 2016.

API: https://api.ned.nl/v1/utilizations, key in header X-AUTH-TOKEN, at most
200 rows per page, rate limit 200 requests per 5 minutes. Hourly values
(granularity 5) with granularitytimezone 1; time stamps are UTC, so the
build script can sum them to UTC days like the ENTSO-E data.

Token: user environment variable NED_API_KEY (read from the process or,
if Claude Code was started before it was set, from the Windows user
environment). Never written anywhere.

Output: C:/Masterarbeit_Daten/09. NED/raw/<type>_<YYYY>.csv
        (time_utc, volume_kwh, capacity_kw, emission_kg, emissionfactor)
        One file per type and year; existing files are skipped.

Run: python code/1_download/19_ned_download.py
"""

import os
import pathlib
import time

import pandas as pd
import requests

URL = "https://api.ned.nl/v1/utilizations"
OUT = pathlib.Path("C:/Masterarbeit_Daten/09. NED/raw")
TYPES = {2: "solar", 1: "wind_onshore", 17: "wind_offshore", 27: "electricity_mix"}
YEARS = range(2016, 2025)
PAUSE_S = 1.6                     # 200 requests / 5 min = one per 1.5 s


def get_token():
    k = os.environ.get("NED_API_KEY")
    if k:
        return k
    import winreg
    with winreg.OpenKey(winreg.HKEY_CURRENT_USER, "Environment") as r:
        return winreg.QueryValueEx(r, "NED_API_KEY")[0]


def fetch_month(session, type_id, start, end):
    rows, page = [], 1
    while True:
        p = {"point": 0, "type": type_id, "granularity": 5, "granularitytimezone": 1,
             "classification": 2, "activity": 1, "itemsPerPage": 200, "page": page,
             "validfrom[after]": start.strftime("%Y-%m-%d"),
             "validfrom[strictly_before]": end.strftime("%Y-%m-%d")}
        for attempt in range(5):
            r = session.get(URL, params=p, timeout=60)
            if r.status_code == 429 or r.status_code >= 500:
                time.sleep(30 * (attempt + 1))
                continue
            r.raise_for_status()
            break
        else:
            r.raise_for_status()
        d = r.json()
        rows += d
        time.sleep(PAUSE_S)
        if len(d) < 200:
            return rows
        page += 1


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    s = requests.Session()
    s.headers.update({"X-AUTH-TOKEN": get_token(), "accept": "application/json"})
    for type_id, name in TYPES.items():
        for y in YEARS:
            f = OUT / f"{name}_{y}.csv"
            if f.exists():
                continue
            rows = []
            for m in pd.date_range(f"{y}-01-01", f"{y}-12-01", freq="MS"):
                # one day margin either side: UTC days at the year boundary
                rows += fetch_month(s, type_id, m - pd.Timedelta(days=1) if m.month == 1 else m,
                                    m + pd.offsets.MonthBegin(1) + (pd.Timedelta(days=1) if m.month == 12 else pd.Timedelta(0)))
            df = pd.DataFrame(rows)
            if df.empty:
                print(f"{name} {y}: no data", flush=True)
                continue
            df = (df.assign(time_utc=pd.to_datetime(df["validfrom"], utc=True))
                    .drop_duplicates("time_utc").sort_values("time_utc")
                    .rename(columns={"volume": "volume_kwh", "capacity": "capacity_kw",
                                     "emission": "emission_kg"})
                    .reindex(columns=["time_utc", "volume_kwh", "capacity_kw",
                                      "emission_kg", "emissionfactor"]))   # hourly rows may lack the emission fields
            df.to_csv(f, index=False)
            print(f"{name} {y}: {len(df)} hours, {df.volume_kwh.sum() / 1e9:.2f} TWh", flush=True)


if __name__ == "__main__":
    main()
