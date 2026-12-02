"""Extract hospital-level HCAHPS files from CMS archive zips and report their periods."""
import io
import pathlib
import re
import zipfile

import duckdb

ROOT = pathlib.Path(__file__).resolve().parents[1]
ZIPS = ROOT / "data" / "raw" / "archive_zips"
OUT = ROOT / "data" / "raw" / "hcahps_archive"
PATTERN = re.compile(r"hcahps.*hospital.*\.csv$", re.I)


def find_hcahps(zf, label):
    """Yield (label, bytes) for hospital-level HCAHPS CSVs, looking inside nested zips too."""
    for name in zf.namelist():
        base = name.rsplit("/", 1)[-1]
        if base.lower().endswith(".zip"):
            with zipfile.ZipFile(io.BytesIO(zf.read(name))) as inner:
                yield from find_hcahps(inner, f"{label}__{pathlib.Path(base).stem}")
        elif PATTERN.search(base) and "pch" not in base.lower():
            yield label, zf.read(name)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    zips = sorted(ZIPS.glob("*.zip"))
    if not zips:
        print(f"No zip files found in {ZIPS}")
        return
    for z in zips:
        with zipfile.ZipFile(z) as zf:
            for label, data in find_hcahps(zf, z.stem):
                dest = OUT / f"{label}.csv"
                dest.write_bytes(data)
                try:
                    rows, start, end = duckdb.sql(
                        f"""select count(*), min("Start Date"), max("End Date")
                            from read_csv('{dest}', all_varchar = true)"""
                    ).fetchall()[0]
                    print(f"{dest.name:60s} rows={rows:>8,}  period: {start} -> {end}")
                except Exception as e:  # column names or encoding differ in older files
                    cols = duckdb.sql(f"select * from read_csv('{dest}', all_varchar = true) limit 1").columns
                    print(f"{dest.name}: could not read dates ({e.__class__.__name__}); columns = {cols}")


if __name__ == "__main__":
    main()

