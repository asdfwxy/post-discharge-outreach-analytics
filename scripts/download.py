"""Download raw CMS / CDC files into data/raw and record a manifest.

- Current CMS datasets: resolved through the Provider Data Catalog API, so the
  latest CSV is always fetched.
- Archived CMS hospital releases: three fixed snapshots whose HCAHPS periods
  tile the HRRP measurement window (Jul 2021 - Jun 2024). Skipped if already
  present, since archives never change.
- CDC PLACES county data.
"""
import datetime
import json
import pathlib
import shutil
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[1]
RAW = ROOT / "data" / "raw"
ARCHIVE_DIR = RAW / "archive_zips"
CMS_API = "https://data.cms.gov/provider-data/api/1/metastore/schemas/dataset/items/{}"
ARCHIVE_BASE = "https://data.cms.gov/provider-data/sites/default/files/dataset-archives/theme/hospitals/"

# Provider Data Catalog dataset ids
CMS_DATASETS = {
    "hcahps_hospital": "dgck-syfz",
    "hrrp_hospital": "9n3s-kdb3",
    "hospital_general_info": "xubh-q36u",
}

# Direct CSV links
OTHER = {
    "cdc_places_county": "https://data.cdc.gov/api/views/i46a-9kgh/rows.csv?accessType=DOWNLOAD",
}

# Archived hospital releases -> HCAHPS measurement period
ARCHIVES = {
    "hospitals_2023-04-06.zip": "Jul 2021 - Jun 2022",
    "hospitals_2024-04-24.zip": "Jul 2022 - Jun 2023",
    "hospitals_2025-04-30.zip": "Jul 2023 - Jun 2024",
}


def cms_csv_url(dataset_id):
    with urllib.request.urlopen(CMS_API.format(dataset_id), timeout=60) as r:
        meta = json.load(r)
    for dist in meta.get("distribution", []):
        d = dist.get("data", dist)
        url = d.get("downloadURL", "")
        if url.lower().endswith(".csv"):
            return url, meta.get("modified")
    raise RuntimeError(f"No CSV found for {dataset_id}")


def download(url, dest):
    with urllib.request.urlopen(url, timeout=300) as r, open(dest, "wb") as f:
        shutil.copyfileobj(r, f)
    return dest.stat().st_size


def main():
    RAW.mkdir(parents=True, exist_ok=True)
    ARCHIVE_DIR.mkdir(parents=True, exist_ok=True)
    manifest = []
    today = datetime.date.today().isoformat()

    # current datasets
    jobs = [(name, *cms_csv_url(ds)) for name, ds in CMS_DATASETS.items()]
    jobs += [(name, url, None) for name, url in OTHER.items()]
    for name, url, modified in jobs:
        dest = RAW / f"{name}.csv"
        print(f"Downloading {name} ...")
        size = download(url, dest)
        manifest.append({"name": name, "url": url, "source_modified": modified,
                         "downloaded_at": today, "bytes": size})
        print(f"  saved {dest.name} ({size / 1e6:.1f} MB)")

    # archived releases (immutable, so skip if already downloaded)
    for filename, period in ARCHIVES.items():
        dest = ARCHIVE_DIR / filename
        url = ARCHIVE_BASE + filename
        fetched = not dest.exists()
        if not fetched:
            print(f"Archive {filename} already present, skipping")
        else:
            print(f"Downloading archive {filename} (HCAHPS {period}) ...")
            download(url, dest)
            print(f"  saved {filename} ({dest.stat().st_size / 1e6:.1f} MB)")
        manifest.append({"name": filename, "url": url, "hcahps_period": period,
                         "downloaded_at": today if fetched else "earlier run",
                         "bytes": dest.stat().st_size})

    (RAW / "manifest.json").write_text(json.dumps(manifest, indent=2))


if __name__ == "__main__":
    main()
