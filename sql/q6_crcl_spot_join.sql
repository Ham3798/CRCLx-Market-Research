-- Q6 CRCL Spot Join
-- Requires uploaded CSV table:
-- dune.ham37988.dataset_crcl_intraday_ohlcv
-- Expected columns: ts_utc, ts_et, open, high, low, close, volume, source.

WITH params AS (
  SELECT 'XsueG8BtpquVJX9LVLLEGuViXUungE6WmK5YZ3p3bd1' AS solana_mint
),
crcl_stock AS (
  SELECT
    date_trunc(
      'minute',
      coalesce(
        try_cast(ts_utc AS timestamp),
        try(date_parse(ts_utc, '%Y-%m-%dT%H:%i')),
        try(date_parse(ts_utc, '%Y-%m-%d %H:%i:%s'))
      )
    ) AS minute_utc,
    try_cast(close AS double) AS crcl_close,
    try_cast(volume AS double) AS crcl_stock_volume,
    source
  FROM dune.ham37988.dataset_crcl_intraday_ohlcv
),
stock_range AS (
  SELECT
    min(minute_utc) AS start_time,
    max(minute_utc) + interval '1' minute AS end_time,
    date_trunc('month', min(minute_utc)) AS start_month
  FROM crcl_stock
  WHERE minute_utc IS NOT NULL
    AND crcl_close IS NOT NULL
),
crclx_minute AS (
  SELECT
    date_trunc('minute', block_time) AS minute_utc,
    sum(amount_usd) AS crclx_volume_usd,
    sum(
      CASE
        WHEN token_bought_mint_address = p.solana_mint THEN token_bought_amount
        WHEN token_sold_mint_address = p.solana_mint THEN token_sold_amount
      END
    ) AS crclx_amount
  FROM dex_solana.trades t
  CROSS JOIN params p
  CROSS JOIN stock_range r
  WHERE t.block_time >= r.start_time
    AND t.block_time < r.end_time
    AND t.block_month >= r.start_month
    AND (
      t.token_bought_mint_address = p.solana_mint
      OR t.token_sold_mint_address = p.solana_mint
    )
  GROUP BY 1
),
joined AS (
  SELECT
    x.minute_utc,
    x.minute_utc AT TIME ZONE 'America/New_York' AS minute_et,
    s.crcl_close,
    x.crclx_volume_usd,
    x.crclx_amount,
    x.crclx_volume_usd / nullif(x.crclx_amount, 0) AS crclx_vwap_usd,
    100.0 * ((x.crclx_volume_usd / nullif(x.crclx_amount, 0)) / nullif(s.crcl_close, 0) - 1.0) AS basis_pct,
    s.source
  FROM crclx_minute x
  INNER JOIN crcl_stock s ON x.minute_utc = s.minute_utc
)
SELECT *
FROM joined
ORDER BY minute_utc DESC;
