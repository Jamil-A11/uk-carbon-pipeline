SELECT
    r.region_id,
    r.region_name,
    ROUND(AVG(f.forecast_gco2), 1) AS avg_forecast_gco2
FROM {{ ref('fact_regional_intensity') }} AS f
JOIN {{ ref('dim_region') }} AS r
    ON f.region_id = r.region_id
WHERE r.is_aggregate = false
GROUP BY r.region_id, r.region_name
ORDER BY avg_forecast_gco2
