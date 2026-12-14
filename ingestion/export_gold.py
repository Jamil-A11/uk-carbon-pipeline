from pathlib import Path

import duckdb

DB_PATH = "data/warehouse.duckdb"
EXPORT_DIR = Path("exports")
TABLES = [
    "gold_hourly_profile",
    "gold_region_summary",
    "gold_region_fuel_mix",
    "gold_daily_summary",
]


def main():
    EXPORT_DIR.mkdir(parents=True, exist_ok=True)
    con = duckdb.connect(DB_PATH, read_only=True)

    for table in TABLES:
        path = EXPORT_DIR / f"{table}.csv"
        con.sql(f"COPY {table} TO '{path}' (HEADER)")
        print(f"Exported {table} to {path}")


if __name__ == "__main__":
    main()