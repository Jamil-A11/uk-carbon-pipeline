WITH carbon_by_hour AS (
    SELECT
        t.hour_uk,
        ROUND(AVG(f.actual_gco2), 1) AS avg_actual_gco2
    FROM {{ ref('fact_national_intensity') }} AS f
    JOIN {{ ref('dim_time') }} AS t
        ON f.from_ts = t.from_ts
    GROUP BY t.hour_uk
),

fuel_by_hour AS (
    SELECT
        t.hour_uk,
        ROUND(AVG(CASE WHEN g.fuel = 'solar' THEN g.generation_pct END), 1) AS avg_solar_pct,
        ROUND(AVG(CASE WHEN g.fuel = 'gas' THEN g.generation_pct END), 1) AS avg_gas_pct
    FROM {{ ref('fact_generation_mix') }} AS g
    JOIN {{ ref('dim_time') }} AS t
        ON g.from_ts = t.from_ts
    JOIN {{ ref('dim_region') }} AS r
        ON g.region_id = r.region_id
    WHERE r.region_name = 'GB'
    GROUP BY t.hour_uk
)

SELECT
    c.hour_uk,
    c.avg_actual_gco2,
    f.avg_solar_pct,
    f.avg_gas_pct
FROM carbon_by_hour AS c
JOIN fuel_by_hour AS f
    ON c.hour_uk = f.hour_uk
ORDER BY c.hour_uk