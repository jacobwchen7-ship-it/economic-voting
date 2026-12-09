"""
prepare_data.py - turn the three raw government downloads into clean CSVs
that load straight into PostgreSQL.

Run from the project root:
    python prep/prepare_data.py

Expects in data/raw/:
    countypres_2000-2024.csv  (or .tab)   MIT Election Lab county returns
    laucnty00.xlsx, laucnty04.xlsx, ...   BLS county unemployment, one per year
    CAINC1__ALL_AREAS_*.csv               BEA county personal income

Writes to data/clean/:
    elections.csv, unemployment.csv, income.csv
"""
from pathlib import Path
import re
import sys

import pandas as pd

RAW = Path("data/raw")
CLEAN = Path("data/clean")


def to_fips(series: pd.Series, width: int = 5) -> pd.Series:
    """'1001', '1001.0', ' 01001 ' -> '01001'. Anything unparseable -> NA."""
    s = series.astype("string").str.strip().str.replace(r"\.0$", "", regex=True)
    s = s.where(s.str.fullmatch(r"\d+"), pd.NA)
    return s.str.zfill(width)


def to_number(series: pd.Series) -> pd.Series:
    """'12,345' / '(NA)' / '' -> number or NaN."""
    s = series.astype("string").str.replace(",", "", regex=False).str.strip()
    return pd.to_numeric(s, errors="coerce")


# --------------------------------------------------------------------------
# 1. Elections (MIT Election Data + Science Lab)
# --------------------------------------------------------------------------
def prep_elections() -> pd.DataFrame:
    files = sorted(RAW.glob("countypres*"))
    if not files:
        sys.exit("Missing data/raw/countypres_2000-2024.csv (MIT Election Lab file)")
    f = files[0]
    df = pd.read_csv(f, dtype=str, sep="\t" if f.suffix == ".tab" else ",")
    df.columns = [c.strip().lower() for c in df.columns]

    # A few places report separately from their county with longer, non-county
    # codes. Kansas City, MO (2938000) reports apart from Jackson County; most
    # of the city is in Jackson County, so its votes are folded in there.
    # Any other non-county code is dropped and listed so you can see it.
    fips = to_fips(df["county_fips"])
    special = {"2938000": "29095"}          # Kansas City MO -> Jackson County
    too_long = (fips.str.len() > 5).fillna(False)
    other = sorted(set(fips[too_long & ~fips.isin(special)].dropna()))
    if other:
        print(f"  dropping non-county codes: {', '.join(other)}")
    fips = fips.where(~too_long, fips.map(special))

    out = pd.DataFrame({
        "year":           to_number(df["year"]).astype("Int64"),
        "state_po":       df["state_po"].str.strip(),
        "county_name":    df["county_name"].str.strip(),
        "county_fips":    fips,
        "candidate":      df["candidate"].str.strip(),
        "party":          df["party"].str.strip().str.upper(),
        "candidatevotes": to_number(df["candidatevotes"]).astype("Int64"),
        "mode":           df.get("mode", pd.Series("TOTAL", index=df.index)).str.strip().str.upper(),
    })
    out.to_csv(CLEAN / "elections.csv", index=False)
    return out


# --------------------------------------------------------------------------
# 2. Unemployment (BLS LAUS county annual averages, one Excel file per year)
#    Each file has title rows on top and footnotes at the bottom, plus an
#    empty spacer column. We keep only real data rows and drop empty columns.
# --------------------------------------------------------------------------
def prep_unemployment() -> pd.DataFrame:
    files = sorted(RAW.glob("laucnty*.xls*"))
    if not files:
        sys.exit("Missing data/raw/laucntyYY.xlsx files (BLS)")
    frames = []
    for f in files:
        raw = pd.read_excel(f, header=None, dtype=str)
        # data rows: column 1 = state FIPS (digits), column 2 = county FIPS (digits)
        is_data = (raw[1].astype("string").str.strip().str.fullmatch(r"\d{1,2}(\.0)?").fillna(False)
                   & raw[2].astype("string").str.strip().str.fullmatch(r"\d{1,3}(\.0)?").fillna(False))
        data = raw[is_data].dropna(axis=1, how="all")
        if data.shape[1] != 9:
            sys.exit(f"{f.name}: expected 9 columns after cleanup, found {data.shape[1]} - "
                     "open the file and check its layout")
        data.columns = ["laus_code", "state_fips", "county_fips", "name", "year",
                        "labor_force", "employed", "unemployed", "unemp_rate"]
        frames.append(pd.DataFrame({
            "fips":        to_fips(data["state_fips"], 2) + to_fips(data["county_fips"], 3),
            "year":        to_number(data["year"]).astype("Int64"),
            "labor_force": to_number(data["labor_force"]).astype("Int64"),
            "employed":    to_number(data["employed"]).astype("Int64"),
            "unemployed":  to_number(data["unemployed"]).astype("Int64"),
            "unemp_rate":  to_number(data["unemp_rate"]),
        }))
        print(f"  {f.name}: {len(data):,} counties")
    out = pd.concat(frames, ignore_index=True)
    out.to_csv(CLEAN / "unemployment.csv", index=False)
    return out


# --------------------------------------------------------------------------
# 3. Income (BEA CAINC1). Wide format: one column per year -> reshape long.
#    LineCode 3 = per capita personal income (dollars).
# --------------------------------------------------------------------------
def prep_income() -> pd.DataFrame:
    # BEA ships either one all-areas file or one file per state - accept both
    files = sorted(RAW.glob("CAINC1__ALL_AREAS*.csv")) or sorted(RAW.glob("CAINC1_*_*.csv"))
    if not files:
        sys.exit("Missing BEA CAINC1 files in data/raw/ (CAINC1_XX_1969_2024.csv)")
    df = pd.concat([pd.read_csv(f, dtype=str, encoding="latin-1") for f in files],
                   ignore_index=True)
    print(f"  read {len(files)} BEA file(s)")
    df.columns = [c.strip() for c in df.columns]
    df = df[df["LineCode"].astype("string").str.strip() == "3"].copy()
    df["fips"] = to_fips(df["GeoFIPS"].str.replace('"', "", regex=False))
    df = df[df["fips"].notna() & ~df["fips"].str.endswith("000")]   # drop US/state totals

    year_cols = [c for c in df.columns if re.fullmatch(r"\d{4}", c)]
    long = df.melt(id_vars="fips", value_vars=year_cols, var_name="year", value_name="pc_income")
    long["year"] = long["year"].astype(int)
    long["pc_income"] = to_number(long["pc_income"])
    long = long[(long["year"] >= 1996) & long["pc_income"].notna()]
    long = long.drop_duplicates(["fips", "year"])   # guards against overlapping files
    long.to_csv(CLEAN / "income.csv", index=False)
    return long


if __name__ == "__main__":
    CLEAN.mkdir(parents=True, exist_ok=True)
    print("Elections...");    e = prep_elections();    print(f"  {len(e):,} rows")
    print("Unemployment..."); u = prep_unemployment(); print(f"  {len(u):,} rows total")
    print("Income...");       i = prep_income();       print(f"  {len(i):,} rows")
    print("Done. Clean files are in data/clean/")
