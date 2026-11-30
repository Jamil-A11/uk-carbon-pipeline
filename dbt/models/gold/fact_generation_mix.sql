SELECT
    from_ts,
    region_id,
    fuel,
    generation_pct
FROM {{ ref('silver_regional_generation_mix') }}