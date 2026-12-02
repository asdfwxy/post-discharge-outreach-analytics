"""Download raw CMS / CDC files into data/raw and record a manifest."""
import datetime
import json
import pathlib
import shutil
import urllib.request

RAW = pathlib.Path(__file__).resolve().parents[1] / "data" / "raw"
CMS_API = "https://data.cms.gov/provider-data/api/1/metastore/schemas/dataset/items/{}"

# Provider Data Catalog dataset ids
CMS_DATASETS = {
    "hcahps_hospital": "dgck-syfz",
    "hrrp_hospital": "9n3s-kdb3",
    "hospital_general_info": "xubh-q36u",
}
# Direct CSV links (week 2)
OTHER = {
    "cdc_places_county": "https://data.cdc.gov/api/views/i46a-9kgh/rows.csv?accessType=DOWNLOAD",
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
    manifest = []
    today = datetime.date.today().isoformat()
    jobs = [(name, *cms_csv_url(ds)) for name, ds in CMS_DATASETS.items()]
    jobs += [(name, url, None) for name, url in OTHER.items()]
    for name, url, modified in jobs:
        dest = RAW / f"{name}.csv"
        print(f"Downloading {name} ...")
        size = download(url, dest)
        manifest.append({"name": name, "url": url, "source_modified": modified,
                         "downloaded_at": today, "bytes": size})
        print(f"  saved {dest.name} ({size / 1e6:.1f} MB)")
    (RAW / "manifest.json").write_text(json.dumps(manifest, indent=2))


if __name__ == "__main__":
    main()
    