"""
Master's thesis: The Carbon Cost of Gas Dependence
Script: 1_download/13_era5_t2m_grid.py
Purpose: Download what is needed to rebuild the C3S heating and cooling
         degree days at DAILY resolution (decision 8 Dec 2026):
         1. Daily mean 2m temperature on the 0.25 degree ERA5 grid, Europe
            (CDS dataset derived-era5-single-levels-daily-statistics),
            one request per year (CDS cost limit 400 per request).
         2. The C3S population weights and the country mask used for the
            degree-day aggregation (dataset sis-energy-global-reanalysis,
            static fields, 0.25 degree).

Why: the C3S energy dataset gives HDD/CDD only monthly, and its gridded
2m temperature only hourly and global (several hundred GB). C3S computes
HDD/CDD from daily mean 2m temperature per grid cell (HDD = 18 - T if
T < 15 C; CDD = T - 21 if T >= 24 C) and aggregates them to countries with
population weights (Product User Guide, "Electricity and Energy Demand
Models", section 2.1, https://confluence.ecmwf.int/x/rGYEJQ). The daily
values are built in R afterwards and checked against the monthly C3S
HDD/CDD in the panel.

How (changed 8 Dec 2026): the daily statistics are computed by CDS on
request and wait in its queue (the first request waited hours before
starting). So all years are SUBMITTED AT ONCE through the CDS REST API,
the job IDs are kept in t2m_daily_grid/jobs.json, and the script then
polls every POLL_MIN minutes and downloads each year when it is ready.
Restarting the script reuses the stored job IDs (no duplicate requests);
failed jobs are submitted again. It may run for days.

Time zone: daily means over UTC days (utc+00:00). The guide does not state
the time zone; the monthly check will show whether it matters.
Area: N 72, W -32, S 27, E 45 (all sample countries incl. Azores, Canary
Islands, Cyprus, Turkey).

Needs the CDS token in %USERPROFILE%/.cdsapirc and the licences of both
datasets accepted on their CDS pages.

Output: "06. Era5/t2m_daily_grid/t2m_daily_mean_<year>.nc" and
        "06. Era5/masks/c3s_popweights_masks.<ext>".

Run: python code/1_download/13_era5_t2m_grid.py [--years 2019] [--masks-only]
"""

import argparse
import datetime
import json
import os
import pathlib
import re
import time

import requests

RAW_ERA5 = pathlib.Path("C:/Masterarbeit_Daten/06. Era5")
T2M_DIR = RAW_ERA5 / "t2m_daily_grid"
MASK_DIR = RAW_ERA5 / "masks"
JOBS_FILE = T2M_DIR / "jobs.json"
AREA = [72, -32, 27, 45]          # N, W, S, E
YEARS = range(2015, 2025)         # daily design 2015-2024 (ENTSO-E)
DATASET = "derived-era5-single-levels-daily-statistics"
POLL_MIN = 10


def cds_auth():
    cfg = open(os.path.expanduser("~/.cdsapirc"), encoding="utf-8").read()
    url = re.search(r"url:\s*(\S+)", cfg).group(1).rstrip("/")
    key = re.search(r"key:\s*(\S+)", cfg).group(1)
    return url, {"PRIVATE-TOKEN": key}


def t2m_request(year):
    return {
        "product_type": "reanalysis",
        "variable": ["2m_temperature"],
        "year": str(year),
        "month": [f"{m:02d}" for m in range(1, 13)],
        "day": [f"{d:02d}" for d in range(1, 32)],
        "daily_statistic": "daily_mean",
        "time_zone": "utc+00:00",
        "frequency": "1_hourly",
        "area": AREA,
    }


def log(msg):
    print(f"{datetime.datetime.now():%Y-%m-%d %H:%M} {msg}", flush=True)


def submit(url, hdr, year):
    r = requests.post(f"{url}/retrieve/v1/processes/{DATASET}/execution",
                      headers=hdr, json={"inputs": t2m_request(year)},
                      timeout=60)
    r.raise_for_status()
    return r.json()["jobID"]


def job_status(url, hdr, job_id):
    r = requests.get(f"{url}/retrieve/v1/jobs/{job_id}", headers=hdr,
                     timeout=60)
    if r.status_code == 404:
        return "missing"
    if r.status_code >= 500:          # CDS server error: try again next round
        return "unknown"
    r.raise_for_status()
    return r.json()["status"]


def download_result(url, hdr, job_id, target):
    r = requests.get(f"{url}/retrieve/v1/jobs/{job_id}/results", headers=hdr,
                     timeout=60)
    r.raise_for_status()
    href = r.json()["asset"]["value"]["href"]
    tmp = target.with_suffix(".part")
    with requests.get(href, stream=True, timeout=600) as d:
        d.raise_for_status()
        with open(tmp, "wb") as f:
            for chunk in d.iter_content(1 << 20):
                f.write(chunk)
    tmp.rename(target)


def download_masks():
    """Static C3S fields (small; done 8 Dec 2026 with cdsapi)."""
    if any(MASK_DIR.glob("c3s_popweights_masks.*")):
        log("skip masks")
        return
    import cdsapi
    request = {
        "variable": ["population_weighting_coefficients",
                     "country_aggregation_mask_for_energy_demand"],
        "spatial_resolution": ["0_25_degree"],
        "version": ["1_00"],
        "file_format": ["netcdf_4"],
    }
    tmp = MASK_DIR / "c3s_popweights_masks.part"
    cdsapi.Client().retrieve("sis-energy-global-reanalysis",
                             request).download(str(tmp))
    with open(tmp, "rb") as f:
        ext = "zip" if f.read(2) == b"PK" else "nc"
    tmp.rename(MASK_DIR / f"c3s_popweights_masks.{ext}")
    log(f"done masks ({ext})")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--years", nargs="*", type=int, default=list(YEARS))
    ap.add_argument("--masks-only", action="store_true")
    args = ap.parse_args()

    T2M_DIR.mkdir(parents=True, exist_ok=True)
    MASK_DIR.mkdir(parents=True, exist_ok=True)
    download_masks()
    if args.masks_only:
        return

    url, hdr = cds_auth()
    jobs = json.loads(JOBS_FILE.read_text()) if JOBS_FILE.exists() else {}
    target = {y: T2M_DIR / f"t2m_daily_mean_{y}.nc" for y in args.years}
    todo = [y for y in args.years if not target[y].exists()]

    # 1. Submit every missing year that has no live job yet
    for y in todo:
        jid = jobs.get(str(y))
        st = job_status(url, hdr, jid) if jid else "missing"
        if st in ("missing", "failed", "dismissed", "rejected", "unknown"):
            jobs[str(y)] = submit(url, hdr, y)
            log(f"{y}: submitted {jobs[str(y)]}")
        else:
            log(f"{y}: existing job {jid} ({st})")
        JOBS_FILE.write_text(json.dumps(jobs, indent=1))

    # 2. Poll until every year is downloaded
    errors = {}
    while todo:
        for y in list(todo):
            jid = jobs[str(y)]
            st = job_status(url, hdr, jid)
            if st == "successful":
                download_result(url, hdr, jid, target[y])
                log(f"{y}: downloaded {target[y].name}")
                todo.remove(y)
            elif st == "unknown":
                errors[y] = errors.get(y, 0) + 1
                if errors[y] >= 6:    # an hour of server errors: new request
                    jobs[str(y)] = submit(url, hdr, y)
                    JOBS_FILE.write_text(json.dumps(jobs, indent=1))
                    log(f"{y}: job {jid} unreachable; resubmitted {jobs[str(y)]}")
                    errors[y] = 0
            elif st in ("failed", "dismissed", "rejected", "missing"):
                jobs[str(y)] = submit(url, hdr, y)
                JOBS_FILE.write_text(json.dumps(jobs, indent=1))
                log(f"{y}: job {jid} {st}; resubmitted {jobs[str(y)]}")
        if todo:
            log(f"waiting: {sorted(todo)}")
            time.sleep(POLL_MIN * 60)
    log("all years downloaded")


if __name__ == "__main__":
    main()
