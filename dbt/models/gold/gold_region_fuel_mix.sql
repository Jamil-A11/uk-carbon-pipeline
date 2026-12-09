SELECT
    r.region_id,
    r.region_name,
    g.fuel,
    ROUND(AVG(g.generation_pct), 1) AS avg_generation_pct
FROM {{ ref('fact_generation_mix') }} AS g
JOIN {{ ref('dim_region') }} AS r
    ON g.region_id = r.region_id
WHERE r.is_aggregate = false
GROUP BY r.region_id, r.region_name, g.fuel
ORDER BY r.region_id, avg_generation_pct DESC
