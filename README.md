# UK Grid Carbon Intensity Pipeline

An end-to-end data pipeline that ingests half-hourly carbon intensity data for Great Britain's electricity grid from the National Energy System Operator's (NESO) Carbon Intensity API, models it using a medallion (bronze / silver / gold) architecture, and presents the results in a Tableau dashboard.

## Dashboard

**[View the live dashboard on Tableau Public](https://public.tableau.com/app/profile/jamil.ahmed6925/viz/BritainsCarbonIntensityTracker/CarbonIntensityTracker)**

[![Britain's Carbon Intensity Tracker dashboard](docs/dashboard.png)](https://public.tableau.com/app/profile/jamil.ahmed6925/viz/BritainsCarbonIntensityTracker/CarbonIntensityTracker)

## Key finding

In September 2026, electricity in Great Britain was cleanest around noon UK time (avg 74.5 g CO₂/kWh) and dirtiest around 7pm (avg 148.8 g CO₂/kWh), roughly twice as carbon-intensive. This means charging an electric car or running appliances at midday instead of the evening can halve their carbon footprint.

**Why:** the generation mix explains it. Solar peaks at 22.4% of GB generation around 11:00–12:00 UTC, the same hours as the lowest carbon intensity, while gas falls to 12.3%. By 18:00 UTC (7pm UK) solar has dropped to near zero just as demand peaks, and gas rises to 30.4% to fill the gap, the same hour as the highest carbon intensity.

| UTC hour | Carbon intensity (g/kWh) | Solar % | Gas % |
|---|---|---|---|
| 05:00 | 125.1 | 0.3 | 23.5 |
| 11:00 | **74.5** (lowest) | **22.4** (highest) | **12.3** (lowest) |
| 18:00 | **148.8** (highest) | 0.4 | **30.4** (highest) |

### More findings (September 2026)

- **Regions:** South Wales had the highest average forecast intensity (266.2 g/kWh, 67.5% gas), while North Scotland averaged 0.0 (98.2% wind).
- **Biomass matters too:** Yorkshire had less gas than the West Midlands (8.8% vs 19.0%) but a higher intensity (82.2 vs 78.8 g/kWh). Biomass made up 39.6% of its mix, and the API counts emissions for it.
- **Weekends:** about 20% cleaner on average (91.3 vs 114.3 g/kWh), but individual days varied far more, from 60.4 to 189.9. This is one month of data, so it is a pattern rather than a rule.

## Architecture

```
NESO Carbon Intensity API
        │  ingestion/backfill.py      (Python: extract)
        ▼
data/bronze/*.json                    raw API responses, one file per day
        │  ingestion/load_bronze.py   (DuckDB SQL: load)
        ▼
warehouse.duckdb
├── bronze_national_intensity           raw, timestamps as text
├── bronze_regional_intensity           raw, includes boundary duplicates
        │  dbt models + tests
        ▼
├── silver_national_intensity           1,440 rows   (one per half-hour)
├── silver_regional_intensity          25,920 rows   (one per region per half-hour)
└── silver_regional_generation_mix    233,280 rows   (one per fuel per region per half-hour)
        │
        ▼
├── dim_region, dim_time                star schema dimensions
├── fact_* (3 tables)                   national, regional, generation mix
└── gold_* (4 tables)                   KPI tables for the dashboard
        │  ingestion/export_gold.py   (DuckDB COPY: export)
        ▼
exports/*.csv → Tableau Public
```

### dbt lineage

![dbt lineage graph](docs/lineage.png)

## Silver layer (dbt)

| Model | Grain | Cleaning |
|---|---|---|
| `silver_national_intensity` | one half-hour | text → timestamps, columns renamed, filtered to UTC September |
| `silver_regional_intensity` | one region per half-hour | as above, plus boundary duplicates removed with `ROW_NUMBER()` and an `is_aggregate` flag for England/Scotland/Wales/GB |
| `silver_regional_generation_mix` | one fuel per region per half-hour | `generation_mix` list unpacked into rows with `unnest`, built on the regional model with `ref()` |

## Gold layer (dbt)

A star schema, so new questions can be answered without rebuilding the pipeline, plus four small KPI tables that feed the dashboard.

| Model | Grain |
|---|---|
| `dim_region` | one region (14 real regions + 4 aggregates, flagged) |
| `dim_time` | one half-hour, with UTC and UK time and a weekend flag |
| `fact_national_intensity` | one half-hour, with forecast, actual and forecast error |
| `fact_regional_intensity` | one region per half-hour |
| `fact_generation_mix` | one fuel per region per half-hour |
| `gold_hourly_profile` | one UK hour of the day |
| `gold_region_summary` | one real region |
| `gold_region_fuel_mix` | one fuel per real region |
| `gold_daily_summary` | one complete UK day |

## Tests

37 dbt data tests across silver and gold check the grain of the tables (`unique`, `not_null`), the allowed intensity labels (`accepted_values`) and that fact tables match their dimensions (`relationships`).

## Tech stack

Python (requests) · DuckDB · SQL · dbt · Tableau Public · Git/GitHub
Planned: GitHub Actions (CI/CD)

## Data quality issues found

The regional table had 26,460 rows instead of the expected 25,920. Using a `GROUP BY ... HAVING` query, I found that the 23:30–00:00 period appeared in two files: once as the last period of one day, and again as the first period of the next. I kept the bronze layer unchanged so it remains a faithful copy of what the API returned and can be replayed if the cleaning logic changes.

**Resolved in silver:** I first wrote a dbt uniqueness test on region + timestamp, which failed with exactly 522 duplicates (29 boundary periods × 18 regions). I then deduplicated with `ROW_NUMBER() OVER (PARTITION BY region_id, from_ts)`, and the test passed.

Also found and handled in silver:
- Timestamps arrive as text, not timestamps, so they are cast with `strptime`
- Regional data mixes 14 real regions with 4 aggregate rows (England, Scotland, Wales, GB), which would cause double counting, so they are flagged with `is_aggregate`
- The national endpoint returns UK-local days (BST) while regional requests used UTC days, so the two tables covered different windows. I backfilled one extra day in bronze and filtered both silver tables to exactly UTC September
- Regional data includes forecasts only (no actual values)

## How to run

```bash
pip install -r requirements.txt
python ingestion/backfill.py      # fetch 1 Sep – 1 Oct 2026 into data/bronze/
python ingestion/load_bronze.py   # build bronze tables in data/warehouse.duckdb
cd dbt
dbt run --profiles-dir .          # build silver and gold models
dbt test --profiles-dir .         # run data tests
cd ..
python ingestion/export_gold.py   # export KPI tables to exports/
```

## Status

- [x] Phase 1: Bronze ingestion (national + regional, September 2026)
- [x] Phase 2: Silver cleaning with dbt + data tests
- [x] Phase 3: Gold star schema + KPIs
- [ ] Phase 4: CI/CD with GitHub Actions
- [x] Phase 5: Tableau Public dashboard
