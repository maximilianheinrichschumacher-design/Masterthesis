"""
Master's thesis: The Carbon Cost of Gas Dependence
Script: 1_download/18_entsoe_capacity.py
Purpose: Installed generation capacity per production type (ENTSO-E A68,
         "installed capacity per production type", value at the start of the
         year) for all countries, base years 2017-2019.
         Needed for Cap_i (decision 8 Dec 2026): GBR and CHE have no Eurostat
         nrg_inf_epc values; their Cap_i is filled from ENTSO-E. The other
         countries are downloaded too, to compare ENTSO-E with Eurostat.

Same token and country codes as 14_entsoe_generation.py.

Output: C:/Masterarbeit_Daten/08. ENTSO-E/capacity/installed_capacity_2017_2019.csv
        (long: iso3, year, production_type, mw)

Run: python code/1_download/18_entsoe_capacity.py
"""

import importlib.util
import pathlib
import time

import pandas as pd
from entsoe import EntsoePandasClient
from entsoe.exceptions import NoMatchingDataError

_spec = importlib.util.spec_from_file_location(
    "gen", pathlib.Path(__file__).with_name("14_entsoe_generation.py"))
gen = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(gen)

YEARS = range(2017, 2020)
OUT = pathlib.Path("C:/Masterarbeit_Daten/08. ENTSO-E/capacity")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    client = EntsoePandasClient(api_key=gen.get_token())
    rows = []
    for iso3, code in gen.COUNTRIES.items():
        for y in YEARS:
            start = pd.Timestamp(f"{y}-01-01", tz="UTC")
            end = pd.Timestamp(f"{y}-12-31", tz="UTC")
            try:
                d = client.query_installed_generation_capacity(code, start=start, end=end)
                first = d.iloc[0]                     # value valid at the start of the year
                for ptype, mw in first.items():
                    rows.append({"iso3": iso3, "year": y,
                                 "production_type": ptype, "mw": mw})
                status = f"{len(first)} types"
            except NoMatchingDataError:
                status = "no data"
            except Exception as e:
                status = f"error: {type(e).__name__}: {e}"[:200]
            print(f"{iso3} {y}: {status}", flush=True)
            time.sleep(gen.PAUSE_S)
    pd.DataFrame(rows).to_csv(OUT / "installed_capacity_2017_2019.csv", index=False)


if __name__ == "__main__":
    main()
