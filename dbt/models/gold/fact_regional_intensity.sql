SELECT
    from_ts,
    region_id,
    forecast_gco2,
    intensity_index
FROM {{ ref('silver_regional_intensity') }}