-- Q7 Reversion Backtest
-- Requires uploaded CRCL stock table used in Q6.
-- Finds after-hours/overnight/pre-market CRCLx discounts and compares them
-- with the next observed regular open 30m CRCLx/CRCL basis.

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
    s.crcl_close,
    x.crclx_volume_usd,
    x.crclx_volume_usd / nullif(x.crclx_amount, 0) AS crclx_vwap_usd,
    100.0 * ((x.crclx_volume_usd / nullif(x.crclx_amount, 0)) / nullif(s.crcl_close, 0) - 1.0) AS basis_pct
  FROM crclx_minute x
  INNER JOIN crcl_stock s ON x.minute_utc = s.minute_utc
),
basis AS (
  SELECT
    minute_utc,
    minute_utc AT TIME ZONE 'America/New_York' AS minute_et,
    crcl_close,
    crclx_vwap_usd,
    basis_pct,
    crclx_volume_usd,
    CASE
      WHEN day_of_week(minute_utc AT TIME ZONE 'America/New_York') IN (6, 7) THEN 'weekend_or_holiday'
      WHEN hour(minute_utc AT TIME ZONE 'America/New_York') * 60 + minute(minute_utc AT TIME ZONE 'America/New_York') >= 570
        AND hour(minute_utc AT TIME ZONE 'America/New_York') * 60 + minute(minute_utc AT TIME ZONE 'America/New_York') < 600 THEN 'open_30m'
      WHEN hour(minute_utc AT TIME ZONE 'America/New_York') * 60 + minute(minute_utc AT TIME ZONE 'America/New_York') >= 960
        AND hour(minute_utc AT TIME ZONE 'America/New_York') * 60 + minute(minute_utc AT TIME ZONE 'America/New_York') < 1200 THEN 'after_hours'
      WHEN hour(minute_utc AT TIME ZONE 'America/New_York') * 60 + minute(minute_utc AT TIME ZONE 'America/New_York') >= 1200
        OR hour(minute_utc AT TIME ZONE 'America/New_York') * 60 + minute(minute_utc AT TIME ZONE 'America/New_York') < 240 THEN 'overnight'
      WHEN hour(minute_utc AT TIME ZONE 'America/New_York') * 60 + minute(minute_utc AT TIME ZONE 'America/New_York') >= 240
        AND hour(minute_utc AT TIME ZONE 'America/New_York') * 60 + minute(minute_utc AT TIME ZONE 'America/New_York') < 570 THEN 'pre_market'
      ELSE 'regular_or_other'
    END AS market_session
  FROM joined
),
entries AS (
  SELECT *
  FROM basis
  WHERE market_session IN ('after_hours', 'overnight', 'pre_market')
    AND basis_pct < 0
),
exits AS (
  SELECT *
  FROM basis
  WHERE market_session = 'open_30m'
)
SELECT
  e.minute_utc AS entry_minute_utc,
  e.minute_et AS entry_minute_et,
  e.market_session AS entry_session,
  e.basis_pct AS entry_basis_pct,
  e.crclx_volume_usd AS entry_crclx_volume_usd,
  min_by(x.minute_utc, x.minute_utc) AS exit_minute_utc,
  min_by(x.basis_pct, x.minute_utc) AS exit_basis_pct,
  min_by(x.crclx_volume_usd, x.minute_utc) AS exit_crclx_volume_usd,
  min_by(x.basis_pct, x.minute_utc) - e.basis_pct AS basis_reversion_pct_points
FROM entries e
LEFT JOIN exits x
  ON x.minute_utc > e.minute_utc
  AND x.minute_utc <= e.minute_utc + interval '3' day
GROUP BY 1, 2, 3, 4, 5
ORDER BY entry_minute_utc DESC;
