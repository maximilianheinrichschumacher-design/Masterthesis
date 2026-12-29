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
        C:/Masterarbeit_Daten/08. ENTSO-E/flows_border/<FROM>_<TO>_<YYYY>.csv
          (11 Dec 2026: one file per directed border and year; the build
          script sums them to imports/exports per country. The old
          per-country files in flows/ are no longer used.)
        Log: C:/Masterarbeit_Daten/08. ENTSO-E/download_log_load_flows_v2.csv
        (all time stamps in UTC, values in MW)

Run: python code/1_download/17_entsoe_load_flows.py [--countries DEU FRA]
         [--years 2019] [--kinds load flows] [--part 1/4]
     Parallel: four runs with --part 1/4 ... 4/4 (rate limit 400/min).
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
LOG_FILE = BASE / "download_log_load_flows_v2.csv"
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


# Countries of the daily panel whose generation comes from ENTSO-E
# (11 Dec 2026): not ALB (no generation data, not in the panel), GBR (NESO),
# TUR (EPIAS), MLT (no ENTSO-E data at all).
PANEL = [c for c in gen.COUNTRIES if c not in ("ALB", "GBR", "TUR", "MLT")]
CODE2ISO = {v: k for k, v in gen.COUNTRIES.items()}
DIRS["flows"] = BASE / "flows_border"


def borders(panel):
    """Directed borders (from, to) with at least one panel country; each
    pair once per direction (11 Dec: the per-country layout fetched every
    border twice)."""
    out = set()
    for iso3 in panel:
        a = gen.COUNTRIES[iso3]
        for n in NEIGH.get(a, []):
            out.add((a, n))
            out.add((n, a))
    return sorted(out)


# 16 Dec 2026: borders missing from entsoe-py's neighbour map, found when
# comparing annual net imports with Ember: Kaliningrad is its own area
# (RU_KGD, ~3 TWh/yr to LTU; "RU" has no data at the LT border), and
# Luxembourg has no borders in the map at all (DE -> LU ~4.5 TWh/yr,
# BE <-> LU). Run with --extra.
EXTRA_BORDERS = [("RU_KGD", "LT"), ("LT", "RU_KGD"), ("DE", "LU"), ("LU", "DE"),
                 ("BE", "LU"), ("LU", "BE"), ("FR", "LU"), ("LU", "FR")]


def out_path(kind, key, year):
    if kind == "load":
        return DIRS["load"] / f"{key}_{year}.csv"
    a, b = (k.replace("_", "") for k in key)                 # RU_KGD -> RUKGD
    return DIRS["flows"] / f"{a}_{b}_{year}.csv"            # flow from a to b


def by_month(fetch, start, end):
    """Query month by month and concatenate (10 Dec 2026: year-long
    requests got HTTP 599 time-outs). Months without data are skipped."""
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


def log(entry):
    pd.DataFrame([entry]).to_csv(LOG_FILE, mode="a",
                                 header=not LOG_FILE.exists(), index=False)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--countries", nargs="*", default=PANEL)
    ap.add_argument("--years", nargs="*", type=int, default=list(YEARS))
    ap.add_argument("--kinds", nargs="*", default=KINDS, choices=KINDS)
    ap.add_argument("--part", default="1/1",
                    help="k/n: run only every n-th task starting at k (parallel runs)")
    ap.add_argument("--extra", action="store_true",
                    help="only the borders in EXTRA_BORDERS (16 Dec 2026)")
    ap.add_argument("--borders", nargs="*", default=None,
                    help="with --extra: only these borders, e.g. DE-LU (22 Dec 2026)")
    args = ap.parse_args()
    k, n = (int(x) for x in args.part.split("/"))

    # 11 Dec 2026: one retry after 10 s instead of the library's 60-second
    # loops; failed tasks are logged and picked up by a rerun.
    client = EntsoePandasClient(api_key=gen.get_token(), retry_count=2, retry_delay=10,
                                timeout=90)   # 11 Dec: without a timeout a dead request hangs forever
    for d in DIRS.values():
        d.mkdir(parents=True, exist_ok=True)

    tasks = []
    if args.extra:
        sel = [b for b in EXTRA_BORDERS
               if args.borders is None or f"{b[0]}-{b[1]}" in args.borders]
        tasks = [("flows", b, y) for b in sel for y in args.years]
    elif "load" in args.kinds:
        tasks += [("load", iso3, y) for iso3 in args.countries for y in args.years]
    if "flows" in args.kinds and not args.extra:
        tasks += [("flows", b, y) for b in borders(args.countries) for y in args.years]
    tasks = tasks[k - 1::n]
    print(f"part {k}/{n}: {len(tasks)} tasks", flush=True)

    for kind, key, year in tasks:
        f = out_path(kind, key, year)
        if f.exists():
            continue
        start = pd.Timestamp(f"{year}-01-01", tz="UTC")
        end = pd.Timestamp(f"{year + 1}-01-01", tz="UTC")
        label = key if kind == "load" else f"{key[0]}->{key[1]}"
        entry = {"key": label, "kind": kind, "year": year,
                 "time": datetime.datetime.now().isoformat()}
        try:
            if kind == "load":
                code = gen.COUNTRIES[key]
                df = by_month(lambda s, e: client.query_load(code, start=s, end=e), start, end)
            else:
                a, b = key
                df = by_month(lambda s, e: client.query_crossborder_flows(a, b, start=s, end=e),
                              start, end).rename("mw")
            if isinstance(df, pd.Series):
                df = df.to_frame()
            df = gen.flatten_columns(df)
            df.index = df.index.tz_convert("UTC")
            df.index.name = "time_utc"
            df.to_csv(f)
            entry.update(status="ok", rows=len(df))
        except NoMatchingDataError:
            entry.update(status="no_data", rows=0)
            if kind == "flows":                     # mark: border has no data
                pd.DataFrame(columns=["time_utc", "mw"]).to_csv(f, index=False)
        except Exception as e:  # network errors: logged, rerun picks them up
            entry.update(status=f"error: {type(e).__name__}: {e}"[:300], rows=0)
        log(entry)
        print(f"{label} {year} {kind}: {entry['status'][:80]} ({entry['rows']} rows)",
              flush=True)


if __name__ == "__main__":
    main()
