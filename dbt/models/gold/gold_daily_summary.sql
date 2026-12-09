SELECT
    t.date_uk,
    t.day_name,
    t.is_weekend,
    COUNT(*) AS half_hours,
    ROUND(AVG(f.actual_gco2), 1) AS avg_actual_gco2
FROM {{ ref('fact_national_intensity') }} AS f
JOIN {{ ref('dim_time') }} AS t
    ON f.from_ts = t.from_ts
GROUP BY t.date_uk, t.day_name, t.is_weekend
HAVING COUNT(*) = 48
ORDER BY t.date_uk
