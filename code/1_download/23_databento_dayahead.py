"""
Master's thesis: The Carbon Cost of Gas Dependence
Script: 1_download/23_databento_dayahead.py
Purpose: Download daily (day-ahead) gas contracts from Databento (ICE Endex)
         for version 3 of the gas price (decision 22 Dec 2026: three versions,
         (1) TTF front month, (2) hubs front month, (3) hubs day-ahead).

Contracts (continuous <code>.c.0 = nearest expiring daily contract):
  All EUR/MWh, NDEX.IMPACT (ICE Endex); hubs per ICE product pages, checked
  against the front-month series in the June 2022 test (22 Dec 2026):
    TFE  Dutch TTF Natural Gas Daily Futures (physical)          from 2019
    TTL  Dutch TTF Natural Gas Daily Financial Futures (ICIS)    from late 2020
    TGP  German THE Natural Gas Daily Futures (physical)         from spring 2022
    TGN  German THE Natural Gas Daily Financial Futures (ICIS)   from spring 2022
    PSL  Italian PSV Natural Gas Daily Financial Futures (ICIS)  from spring 2022
    AVL  Austrian CEGH VTP Natural Gas Daily Futures (physical)  from Aug 2021

Schemas: statistics (settlement prices), definition (contract details).

Usage:
  python code/1_download/23_databento_dayahead.py test   # June 2022 only
  python code/1_download/23_databento_dayahead.py full   # 2018-12-23 to 2025-12-31

Prints the cost of every request first (free metadata call); downloads
nothing if the total exceeds MAX_USD. Raw files unchanged (.dbn.zst) in
raw_dir/07. Fuel and Carbon Prices/databento/dayahead_<mode>/.

API key: environment variable DATABENTO_API_KEY (never in code or git).
"""

import os
import sys
from pathlib import Path

import databento as db

MODE = sys.argv[1] if len(sys.argv) > 1 else "test"
WINDOWS = {"test": ("2022-06-01", "2022-07-01"), "full": ("2018-12-23", "2026-01-01")}
START, END = WINDOWS[MODE]
MAX_USD = {"test": 0.10, "full": 2.0}[MODE]

OUT = Path(r"C:\Masterarbeit_Daten\07. Fuel and Carbon Prices\databento") / f"dayahead_{MODE}"
CODES = ["TFE", "TTL", "TGP", "TGN", "PSL", "AVL"]
REQUESTS = [(code, schema) for code in CODES for schema in ("statistics", "definition")]

key = os.environ.get("DATABENTO_API_KEY")
if not key:
    sys.exit("DATABENTO_API_KEY is not set.")
client = db.Historical(key)

# 1. Cost first, for every request ----------------------------------------------
costs, ok = [], []
for code, schema in REQUESTS:
    try:
        c = client.metadata.get_cost(dataset="NDEX.IMPACT", symbols=[f"{code}.c.0"],
                                     stype_in="continuous", schema=schema, start=START, end=END)
    except db.BentoClientError as e:
        print(f"{code}.c.0 {schema:11s} NOT AVAILABLE: {str(e).splitlines()[0][:80]}")
        continue
    costs.append(c)
    ok.append((code, schema))
    print(f"{code}.c.0 {schema:11s} ${c:8.4f}")
total = sum(costs)
print(f"Total ({MODE}, {START} to {END}): ${total:.4f} (limit ${MAX_USD})")
if total > MAX_USD:
    sys.exit("Total exceeds the limit; nothing downloaded.")

# 2. Download, raw and unchanged -------------------------------------------------
OUT.mkdir(parents=True, exist_ok=True)
for code, schema in ok:
    path = OUT / f"{code}_c0_{schema}_{START}_{END}.dbn.zst"
    if path.exists():
        print(f"exists, skipped: {path.name}")
        continue
    client.timeseries.get_range(dataset="NDEX.IMPACT", symbols=[f"{code}.c.0"],
                                stype_in="continuous", schema=schema,
                                start=START, end=END, path=path)
    print(f"saved: {path.name}")
print("Done.")
