-- Q11 Dashboard KPIs
-- Compact KPI rows for counter visualizations.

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
    try_cast(close AS double) AS crcl_close
  FROM dune.ham37988.dataset_crcl_intraday_ohlcv
  WHERE coalesce(
      try_cast(ts_utc AS timestamp),
      try(date_parse(ts_utc, '%Y-%m-%dT%H:%i')),
      try(date_parse(ts_utc, '%Y-%m-%d %H:%i:%s'))
    ) >= now() - interval '60' day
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
    x.crclx_volume_usd,
    100.0 * ((x.crclx_volume_usd / nullif(x.crclx_amount, 0)) / nullif(s.crcl_close, 0) - 1.0) AS basis_pct
  FROM crclx_minute x
  INNER JOIN crcl_stock s ON x.minute_utc = s.minute_utc
),
summary AS (
  SELECT
    count(*) AS matched_minutes,
    sum(crclx_volume_usd) AS matched_volume_usd,
    approx_percentile(basis_pct, 0.5) AS median_basis_pct,
    min(basis_pct) AS min_basis_pct,
    max(basis_pct) AS max_basis_pct,
    count_if(basis_pct < 0) AS discount_minutes,
    sum(CASE WHEN basis_pct < 0 THEN crclx_volume_usd ELSE 0 END) AS discount_volume_usd
  FROM joined
)
SELECT 1 AS row_number, 'Matched CRCLx Volume' AS metric, matched_volume_usd AS value, '$' AS prefix, '' AS suffix FROM summary
UNION ALL
SELECT 2, 'Median Basis', median_basis_pct, '', '%' FROM summary
UNION ALL
SELECT 3, 'Discount Minutes', cast(discount_minutes AS double), '', '' FROM summary
UNION ALL
SELECT 4, 'Discount Volume', discount_volume_usd, '$', '' FROM summary
UNION ALL
SELECT 5, 'Minimum Basis', min_basis_pct, '', '%' FROM summary
UNION ALL
SELECT 6, 'Maximum Basis', max_basis_pct, '', '%' FROM summary
ORDER BY row_number;
