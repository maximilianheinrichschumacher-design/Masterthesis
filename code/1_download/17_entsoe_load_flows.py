"""
Master's thesis: The Carbon Cost of Gas Dependence
Script: 1_download/17_entsoe_load_flows.py
Purpose: Download from the ENTSO-E Transparency Platform, per country and
         year (2015-2024):
           load     actual total load (A65)            -> demand
           flows    physical cross-border flows (A11) into and out of the
                    country, one column per neighbour and direction
         Flows are queried per country border (country codes, e.g. DE-FR),
         both directions, and stored in one file per country and year with
         columns import_<XX> and export_<XX> (8 Dec 2026: the library's
         "all borders" query works on bidding zones, e.g. DE_LU, not on
         countries).
         Needed for (8 Dec 2026): mechanism outcome (b) (demand and net
         imports, decided 7 Dec), and the spatial-structure options in open
         decision 11 (net imports as outcome, neighbour weights from pre-war
         trade shares, controls for shocks of neighbours such as French
         nuclear in 2022).

Same token, country codes, pause and log format as
14_entsoe_generation.py. Files that already exist are skipped, so the
script can be restarted; errors are logged and the run goes on.

Output: C:/Masterarbeit_Daten/08. ENTSO-E/load/<ISO3>_<YYYY>.csv
        C:/Masterarbeit_Daten/08. ENTSO-E/flows/<ISO3>_<YYYY>.csv
        Log: C:/Masterarbeit_Daten/08. ENTSO-E/download_log_load_flows.csv
        (all time stamps in UTC, values in MW)

Run: python code/1_download/17_entsoe_load_flows.py [--countries DEU FRA]
         [--years 2019] [--kinds load flows]
"""

import argparse
import datetime
import importlib.util
import pathlib
import sys
import time

import pandas as pd
from entsoe import EntsoePandasClient
from entsoe.exceptions import NoMatchingDataError

# Reuse token reader and country codes from the generation script
_spec = importlib.util.spec_from_file_location(
    "gen", pathlib.Path(__file__).with_name("14_entsoe_generation.py"))
gen = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(gen)

BASE = pathlib.Path("C:/Masterarbeit_Daten/08. ENTSO-E")
DIRS = {"load": BASE / "load", "flows": BASE / "flows"}
LOG_FILE = BASE / "download_log_load_flows.csv"
YEARS = range(2015, 2025)
KINDS = ["load", "flows"]


def country_neighbours():
    """Country-level neighbours from entsoe-py's bidding-zone map (zones
    collapsed to the country code), plus borders missing there."""
    from entsoe.mappings import NEIGHBOURS

    def ctry(z):
        if z in ("NIE",):                     # Northern Ireland: in IE_SEM
            return None
        return z.split("_")[0]

    nb = {}
    for z, ns in NEIGHBOURS.items():
        a = ctry(z)
        for n in ns:
            b = ctry(n)
            if a and b and a != b:
                nb.setdefault(a, set()).add(b)
                nb.setdefault(b, set()).add(a)
    extra = [("TR", "BG"), ("TR", "GR"), ("AL", "GR"), ("AL", "ME"),
             ("AL", "MK"), ("AL", "XK"), ("XK", "RS"), ("XK", "MK"), ("XK", "ME")]
    for a, b in extra:
        nb.setdefault(a, set()).add(b)
        nb.setdefault(b, set()).add(a)
    return {k: sorted(v) for k, v in nb.items()}


NEIGH = country_neighbours()


def out_path(kind, iso3, year):
    return DIRS[kind] / f"{iso3}_{year}.csv"


def by_month(fetch, start, end):
    """Query month by month and concatenate (10 Dec 2026: year-long
    requests got HTTP 599 time-outs from the server and hung in the
    library's 60-second retries; 14_entsoe_generation.py also queries
    by month). Months without data are skipped."""
    parts = []
    for m_start in pd.date_range(start, end, freq="MS", inclusive="left"):
        m_end = min(m_start + pd.offsets.MonthBegin(1), end)
        try:
            parts.append(fetch(m_start, m_end))
        except NoMatchingDataError:
            pass
        time.sleep(gen.PAUSE_S)
    if not parts:
        raise NoMatchingDataError
    out = pd.concat(parts).sort_index()
    return out[~out.index.duplicated(keep="first")]


def query(client, kind, code, start, end):
    if kind == "load":
        return by_month(lambda s, e: client.query_load(code, start=s, end=e),
                        start, end)
    cols = {}
    for n in NEIGH.get(code, []):
        for name, a, b in ((f"import_{n}", n, code), (f"export_{n}", code, n)):
            try:
                cols[name] = by_month(
                    lambda s, e: client.query_crossborder_flows(a, b, start=s, end=e),
                    start, end)
            except NoMatchingDataError:
                pass
    if not cols:
        raise NoMatchingDataError
    return pd.DataFrame(cols)


def log(entry):
    pd.DataFrame([entry]).to_csv(LOG_FILE, mode="a",
                                 header=not LOG_FILE.exists(), index=False)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--countries", nargs="*", default=list(gen.COUNTRIES))
    ap.add_argument("--years", nargs="*", type=int, default=list(YEARS))
    ap.add_argument("--kinds", nargs="*", default=KINDS, choices=KINDS)
    args = ap.parse_args()

    client = EntsoePandasClient(api_key=gen.get_token())
    for d in DIRS.values():
        d.mkdir(parents=True, exist_ok=True)

    for iso3 in args.countries:
        code = gen.COUNTRIES[iso3]
        for year in args.years:
            for kind in args.kinds:
                f = out_path(kind, iso3, year)
                if f.exists():
                    continue
                start = pd.Timestamp(f"{year}-01-01", tz="UTC")
                end = pd.Timestamp(f"{year + 1}-01-01", tz="UTC")
                entry = {"iso3": iso3, "code": code, "kind": kind, "year": year,
                         "time": datetime.datetime.now().isoformat()}
                try:
                    df = query(client, kind, code, start, end)
                    if isinstance(df, pd.Series):
                        df = df.to_frame()
                    df = gen.flatten_columns(df)
                    df.index = df.index.tz_convert("UTC")
                    df.index.name = "time_utc"
                    df.to_csv(f)
                    entry.update(status="ok", rows=len(df), cols=df.shape[1])
                except NoMatchingDataError:
                    entry.update(status="no_data", rows=0, cols=0)
                except Exception as e:  # network errors, unknown borders, ...
                    entry.update(status=f"error: {type(e).__name__}: {e}"[:300],
                                 rows=0, cols=0)
                log(entry)
                print(f"{iso3} {year} {kind}: {entry['status']} ({entry['rows']} rows)",
                      flush=True)
                time.sleep(gen.PAUSE_S)


if __name__ == "__main__":
    main()
