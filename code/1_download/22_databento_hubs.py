"""
Master's thesis: The Carbon Cost of Gas Dependence
Script: 1_download/22_databento_hubs.py
Purpose: Download daily front-month gas hub prices from Databento (ICE) for
         the regional gas price extension (decision 21 Dec 2026: hub prices
         for the crisis period; main analysis stays on TTF 2015-2025).

Hubs (front month, continuous contract <ticker>.c.0):
  NDEX.IMPACT (ICE Endex): GNM = THE, IGA = PSV, AVM = CEGH VTP, PEG = PEG
  IFEU.IMPACT (ICE Futures Europe): GWM = UK NBP
  TTF (TFM) only as ohlcv-1d, to compare with the investing.com series.

Schemas:
  statistics  exchange statistics incl. the daily SETTLEMENT price
              (published also on days without trades)
  definition  contract definitions (currency, unit, expiry: needed to know
              which contract the front month is and in which unit it is quoted)
  ohlcv-1d    daily bars (only on days with trades) for comparison

Usage:
  python code/1_download/22_databento_hubs.py test   # March 2022 only
  python code/1_download/22_databento_hubs.py full   # 2018-12-23 to 2025-12-31

Prints the cost of every request before downloading; stops if the total
exceeds MAX_USD. Raw files are stored unchanged (.dbn.zst) in
raw_dir/07. Fuel and Carbon Prices/databento/<mode>/ and are never edited.

API key: environment variable DATABENTO_API_KEY (never in code or git).
"""

import os
import sys
from pathlib import Path

import databento as db

MODE = sys.argv[1] if len(sys.argv) > 1 else "test"
WINDOWS = {"test": ("2022-03-01", "2022-04-01"), "full": ("2018-12-23", "2026-01-01")}
START, END = WINDOWS[MODE]
MAX_USD = {"test": 2.0, "full": 40.0}[MODE]

OUT = Path(r"C:\Masterarbeit_Daten\07. Fuel and Carbon Prices\databento") / MODE
OUT.mkdir(parents=True, exist_ok=True)

REQUESTS = [  # (dataset, ticker, hub, schema)
    *[("NDEX.IMPACT", t, h, s)
      for t, h in [("GNM", "THE"), ("IGA", "PSV"), ("AVM", "CEGH"), ("PEG", "PEG")]
      for s in ("statistics", "definition", "ohlcv-1d")],
    *[("IFEU.IMPACT", "GWM", "NBP", s) for s in ("statistics", "definition", "ohlcv-1d")],
    ("NDEX.IMPACT", "TFM", "TTF", "ohlcv-1d"),
    ("NDEX.IMPACT", "TFM", "TTF", "definition"),
]

key = os.environ.get("DATABENTO_API_KEY")
if not key:
    sys.exit("DATABENTO_API_KEY is not set.")
client = db.Historical(key)

# 1. Cost first, for every request ----------------------------------------------
costs, ok = [], []
for req in REQUESTS:
    ds, tk, hub, schema = req
    try:
        c = client.metadata.get_cost(dataset=ds, symbols=[f"{tk}.c.0"], stype_in="continuous",
                                     schema=schema, start=START, end=END)
    except db.BentoClientError as e:           # e.g. no contract listed in the window
        print(f"{hub:5s} {tk}.c.0 {schema:11s} NOT AVAILABLE: {str(e).splitlines()[0][:80]}")
        continue
    costs.append(c)
    ok.append(req)
    print(f"{hub:5s} {tk}.c.0 {schema:11s} ${c:8.4f}")
total = sum(costs)
print(f"Total ({MODE}, {START} to {END}): ${total:.2f}")
if total > MAX_USD:
    sys.exit(f"Total exceeds the limit of ${MAX_USD}; nothing downloaded.")

# 2. Download, raw and unchanged -------------------------------------------------
for ds, tk, hub, schema in ok:
    path = OUT / f"{hub}_{tk}_c0_{schema}_{START}_{END}.dbn.zst"
    if path.exists():
        print("exists, skipped:", path.name)
        continue
    client.timeseries.get_range(dataset=ds, symbols=[f"{tk}.c.0"], stype_in="continuous",
                                schema=schema, start=START, end=END, path=str(path))
    print("saved:", path.name, f"{path.stat().st_size / 1e6:.2f} MB")
print("Done:", OUT)
