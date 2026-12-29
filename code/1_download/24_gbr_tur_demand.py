"""
Master's thesis: The Carbon Cost of Gas Dependence
Script: 1_download/24_gbr_tur_demand.py
Purpose: Electricity demand for the two countries without ENTSO-E load data
         (22 Dec 2026): GBR from NESO, TUR from EPİAŞ. Same sources as their
         generation data (16_neso_gbr_generation.py, 15_epias_generation.py).

Raw files (unchanged):
  08. ENTSO-E/neso_demand/demanddata_<YYYY>.csv     NESO "Historic Demand Data"
  08. ENTSO-E/epias_demand/TUR_rtcons_<YYYY>.csv    EPİAŞ real-time consumption (rt-cons)
Load files in the ENTSO-E format read by 2_build/28_daily_load_flows.R:
  08. ENTSO-E/load/<ISO3>_<YYYY>.csv   columns time_utc, Actual Load (MW)

Load definition (PROVISIONAL, to be confirmed with the user):
  GBR  ND + EMBEDDED_WIND_GENERATION + EMBEDDED_SOLAR_GENERATION (MW).
       ND (national demand) is transmission-level demand without embedded
       generation; NESO generation (GBR CI) includes embedded wind and solar,
       so demand is put on the same footing. Great Britain only (as the
       generation data). Settlement periods (half hours, UK local time,
       period 1 = 00:00-00:30) converted to UTC.
  TUR  EPİAŞ real-time consumption (rt-cons, from 1 Jan 2016), hourly MWh =
       average MW. Settlement-based consumption (uecm, also 2015) is saved raw
       for comparison only.
Other NESO columns (TSD, pumping, interconnector flows) stay in the raw file.

Needs: requests, pandas, eptr2; EPİAŞ credentials in the Windows user
environment variables EPIAS_USERNAME and EPIAS_PASSWORD.

Run:
  python code/1_download/24_gbr_tur_demand.py --test        (Jan 2019 only, no load files)
  python code/1_download/24_gbr_tur_demand.py               (2015-2024)
  python code/1_download/24_gbr_tur_demand.py --only GBR
"""

import argparse
import os
import pathlib
import sys
import time

import pandas as pd
import requests

BASE = pathlib.Path("C:/Masterarbeit_Daten/08. ENTSO-E")
LOAD_DIR = BASE / "load"
NESO_DIR = BASE / "neso_demand"
EPIAS_DIR = BASE / "epias_demand"
YEARS = range(2015, 2025)
NESO_PACKAGE_API = "https://api.neso.energy/api/3/action/package_show?id=historic-demand-data"


def env(name: str) -> str:
    v = os.environ.get(name)
    if not v and sys.platform == "win32":
        import winreg
        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, "Environment") as k:
            v = winreg.QueryValueEx(k, name)[0]
    if not v:
        sys.exit(f"{name} is not set.")
    return v


def write_load(df: pd.DataFrame, iso: str, year: int) -> None:
    start = pd.Timestamp(f"{year}-01-01", tz="UTC")
    end = pd.Timestamp(f"{year + 1}-01-01", tz="UTC")
    out = df.loc[(df.index >= start) & (df.index < end), ["Actual Load"]]
    out.index.name = "time_utc"
    out.to_csv(LOAD_DIR / f"{iso}_{year}.csv")
    print(f"  {iso} {year}: {len(out)} rows, mean {out['Actual Load'].mean():,.0f} MW -> load/{iso}_{year}.csv")


# ---- GBR (NESO) -------------------------------------------------------------------
def neso_urls() -> dict:
    res = requests.get(NESO_PACKAGE_API, timeout=60).json()["result"]["resources"]
    return {int(r["name"].split()[-1]): r["url"] for r in res
            if r["name"].startswith("Historic Demand Data") and r["name"].split()[-1].isdigit()}


def neso_to_load(path: pathlib.Path) -> pd.DataFrame:
    d = pd.read_csv(path)
    d.columns = [c.strip().upper() for c in d.columns]
    day = pd.to_datetime(d["SETTLEMENT_DATE"], format="mixed", dayfirst=True)
    # local midnight of the settlement day, then + (period - 1) half hours in absolute time
    midnight = day.dt.tz_localize("Europe/London", ambiguous=False, nonexistent="shift_forward")
    ts = midnight.dt.tz_convert("UTC") + pd.to_timedelta((d["SETTLEMENT_PERIOD"] - 1) * 30, unit="min")
    load = d["ND"] + d["EMBEDDED_WIND_GENERATION"] + d["EMBEDDED_SOLAR_GENERATION"]
    out = pd.DataFrame({"Actual Load": load.values}, index=ts.values).sort_index()
    out.index = pd.DatetimeIndex(out.index, tz="UTC") if out.index.tz is None else out.index
    dup = out.index.duplicated()
    if dup.any():
        print(f"  warning: {dup.sum()} duplicate time stamps dropped in {path.name}")
        out = out[~dup]
    return out


def run_gbr(test: bool) -> None:
    NESO_DIR.mkdir(parents=True, exist_ok=True)
    urls = neso_urls()
    years = [2019] if test else list(YEARS) + [max(YEARS) + 1]   # next year: last UTC hours of 31 Dec
    frames = []
    for y in years:
        path = NESO_DIR / f"demanddata_{y}.csv"
        if not path.exists():
            r = requests.get(urls[y], timeout=300)
            r.raise_for_status()
            path.write_bytes(r.content)
            print(f"  NESO {y}: downloaded ({len(r.content) / 1e6:.1f} MB)")
        frames.append(neso_to_load(path))
    df = pd.concat(frames).sort_index()
    df = df[~df.index.duplicated()]
    if test:
        print(df.loc["2019-01"].head(6)); print(df.loc["2019-03-31"].head(4))   # DST day
        return
    LOAD_DIR.mkdir(parents=True, exist_ok=True)
    for y in YEARS:
        write_load(df, "GBR", y)


# ---- TUR (EPİAŞ) --------------------------------------------------------------------
def run_tur(test: bool) -> None:
    from eptr2 import EPTR2
    EPIAS_DIR.mkdir(parents=True, exist_ok=True)
    client = EPTR2(username=env("EPIAS_USERNAME"), password=env("EPIAS_PASSWORD"))
    years = [2019] if test else list(YEARS)

    def fetch(endpoint: str, y: int) -> pd.DataFrame:
        """Monthly calls Dec(y-1) - Dec(y), so the UTC year is complete (TR is UTC+2/+3)."""
        months = pd.date_range(f"{y - 1}-12-01" if not test else f"{y}-01-01",
                               f"{y}-12-01" if not test else f"{y}-01-01", freq="MS")
        parts = []
        for m in months:
            e = (m + pd.offsets.MonthEnd(0)).strftime("%Y-%m-%d")
            for attempt in range(4):
                try:
                    parts.append(client.call(endpoint, start_date=m.strftime("%Y-%m-%d"), end_date=e,
                                             request_kwargs={"timeout": 180}))
                    break
                except Exception as ex:
                    print(f"  retry {endpoint} {m:%Y-%m} ({ex.__class__.__name__})"); time.sleep(10 * (attempt + 1))
            else:
                sys.exit(f"{endpoint} failed for {m:%Y-%m}")
            time.sleep(1)
        return pd.concat(parts, ignore_index=True)

    # rt-cons (real-time consumption, from 1 Jan 2016) -> load files;
    # uecm (settlement-based consumption, also 2015) -> raw only, for comparison
    # (choice between the two: open, 22 Dec 2026).
    for y in years:
        for endpoint, tag in [("rt-cons", "rtcons"), ("uecm", "uecm")]:
            raw_path = EPIAS_DIR / f"TUR_{tag}_{y}.csv"
            if raw_path.exists() and not test:
                continue
            raw = fetch(endpoint, y)
            if test:
                print(endpoint, len(raw)); print(raw.head(3)); continue
            raw.to_csv(raw_path, index=False)
            print(f"  TUR {endpoint} {y}: {len(raw)} rows -> {raw_path.name}")
        if test:
            return
        # year y plus the next year's file: the last UTC hours of 31 Dec are 1 Jan local time
        files = [EPIAS_DIR / f"TUR_rtcons_{yy}.csv" for yy in (y, y + 1)]
        raws = [pd.read_csv(f) for f in files if f.exists() and f.stat().st_size > 5]
        raw = pd.concat(raws, ignore_index=True) if raws and files[0].stat().st_size > 5 else pd.DataFrame()
        if raw.empty:
            print(f"  TUR {y}: no rt-cons data (series starts 1 Jan 2016), no load file")
            continue
        ts = pd.to_datetime(raw["date"], utc=True)
        df = pd.DataFrame({"Actual Load": pd.to_numeric(raw["consumption"]).values}, index=ts).sort_index()
        df = df[~df.index.duplicated()]
        write_load(df, "TUR", y)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--test", action="store_true")
    ap.add_argument("--only", choices=["GBR", "TUR"])
    a = ap.parse_args()
    if a.only in (None, "GBR"):
        print("GBR (NESO)"); run_gbr(a.test)
    if a.only in (None, "TUR"):
        print("TUR (EPIAS)"); run_tur(a.test)
