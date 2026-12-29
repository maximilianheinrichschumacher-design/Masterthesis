"""
Master's thesis: The Carbon Cost of Gas Dependence
Script: 2_build/24a_hub_settlements.py
Purpose: Extract daily front-month SETTLEMENT prices per gas hub from the raw
         Databento files (1_download/22_databento_hubs.py) into one tidy CSV
         that R can read (24b_hub_prices.R). The raw .dbn.zst files are not
         changed.

Rules:
  - statistics records with stat_type 3 (settlement price), dated by ts_ref
    (the trading day the settlement belongs to); records without ts_ref are
    repeats of the same settlement and are dropped.
  - several records per trading day: the final one (stat_flags bit 0 set)
    is preferred, else the last one received.
  - contract details (raw_symbol, expiry, currency, unit) joined from the
    definition files via instrument_id, so the contract behind each day's
    front month is documented.
  - prices stay in the exchange unit (EUR/MWh; NBP in GBX = pence per therm);
    the conversion is done in 24b_hub_prices.R.

Hubs (decision 21/22 Dec 2026): THE (GNM), PSV (IGA), CEGH (AVM), PEG (PEG),
NBP (GWM). TTF stays on the investing.com series (24_prices.R).

Usage: python code/2_build/24a_hub_settlements.py
Output: data/processed/hub_settlements.csv
"""

from pathlib import Path

import databento as db
import pandas as pd

RAW = Path(r"C:\Masterarbeit_Daten\07. Fuel and Carbon Prices\databento\full")
OUT = Path(__file__).resolve().parents[2] / "data" / "processed" / "hub_settlements.csv"
SPAN = "2018-12-23_2026-01-01"
HUBS = {"THE": "GNM", "PSV": "IGA", "CEGH": "AVM", "PEG": "PEG", "NBP": "GWM"}

frames = []
for hub, code in HUBS.items():
    stats = db.DBNStore.from_file(RAW / f"{hub}_{code}_c0_statistics_{SPAN}.dbn.zst").to_df()
    defs = db.DBNStore.from_file(RAW / f"{hub}_{code}_c0_definition_{SPAN}.dbn.zst").to_df()

    s = stats[(stats["stat_type"] == 3) & stats["ts_ref"].notna()].copy()
    s["trade_date"] = pd.to_datetime(s["ts_ref"]).dt.tz_convert("UTC").dt.date
    s["final"] = (s["stat_flags"] & 1) == 1
    s = s.reset_index().sort_values(["trade_date", "final", "ts_recv"])
    s = s.groupby("trade_date").tail(1)  # final if present, else last received

    d = (defs.reset_index()
             .sort_values("ts_recv")
             .drop_duplicates("instrument_id", keep="last")
             [["instrument_id", "raw_symbol", "expiration", "currency", "unit_of_measure"]])
    s = s.merge(d, on="instrument_id", how="left")
    s["expiration"] = pd.to_datetime(s["expiration"]).dt.date
    s["hub"] = hub
    frames.append(s[["hub", "trade_date", "price", "final", "instrument_id", "raw_symbol",
                     "expiration", "currency", "unit_of_measure"]])
    print(f"{hub:5s} {s['trade_date'].min()} - {s['trade_date'].max()}  {len(s):5d} days  "
          f"final {s['final'].mean():.0%}  missing contract info {s['raw_symbol'].isna().sum()}  "
          f"currency {sorted(s['currency'].dropna().unique())}")

out = pd.concat(frames, ignore_index=True)
assert not out.duplicated(["hub", "trade_date"]).any()
assert out["price"].notna().all()
OUT.parent.mkdir(parents=True, exist_ok=True)
out.to_csv(OUT, index=False)
print(f"Saved {OUT} ({len(out)} rows)")
