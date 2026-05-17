-- Q3 Session Liquidity
-- New York market-session liquidity by observed DEX fills.

WITH params AS (
  SELECT 'XsueG8BtpquVJX9LVLLEGuViXUungE6WmK5YZ3p3bd1' AS solana_mint
),
base AS (
  SELECT
    block_time,
    block_time AT TIME ZONE 'America/New_York' AS block_time_et,
    date(block_time AT TIME ZONE 'America/New_York') AS block_date_et,
    trader_id,
    tx_id,
    amount_usd
  FROM dex_solana.trades t
  CROSS JOIN params p
  WHERE t.block_time >= now() - interval '60' day
    AND t.block_month >= date_trunc('month', current_date - interval '60' day)
    AND (
      t.token_bought_mint_address = p.solana_mint
      OR t.token_sold_mint_address = p.solana_mint
    )
),
classified AS (
  SELECT
    *,
    CASE
      WHEN day_of_week(block_time_et) IN (6, 7) THEN 'weekend_or_holiday'
      WHEN hour(block_time_et) * 60 + minute(block_time_et) >= 570
        AND hour(block_time_et) * 60 + minute(block_time_et) < 600 THEN 'open_30m'
      WHEN hour(block_time_et) * 60 + minute(block_time_et) >= 600
        AND hour(block_time_et) * 60 + minute(block_time_et) < 930 THEN 'regular_other'
      WHEN hour(block_time_et) * 60 + minute(block_time_et) >= 930
        AND hour(block_time_et) * 60 + minute(block_time_et) < 960 THEN 'close_30m'
      WHEN hour(block_time_et) * 60 + minute(block_time_et) >= 960
        AND hour(block_time_et) * 60 + minute(block_time_et) < 1200 THEN 'after_hours'
      WHEN hour(block_time_et) * 60 + minute(block_time_et) >= 1200
        OR hour(block_time_et) * 60 + minute(block_time_et) < 240 THEN 'overnight'
      WHEN hour(block_time_et) * 60 + minute(block_time_et) >= 240
        AND hour(block_time_et) * 60 + minute(block_time_et) < 570 THEN 'pre_market'
      ELSE 'unclassified'
    END AS market_session
  FROM base
),
session_stats AS (
  SELECT
    market_session,
    count(*) AS fills,
    count(DISTINCT tx_id) AS tx_count,
    count(DISTINCT trader_id) AS unique_traders,
    sum(amount_usd) AS total_volume_usd,
    sum(amount_usd) / nullif(count(DISTINCT block_date_et), 0) AS avg_daily_volume_usd,
    approx_percentile(amount_usd, 0.5) AS median_fill_usd,
    approx_percentile(amount_usd, 0.9) AS p90_fill_usd
  FROM classified
  GROUP BY 1
)
SELECT
  *,
  total_volume_usd / nullif(max(CASE WHEN market_session = 'open_30m' THEN total_volume_usd END) OVER (), 0) AS open_30m_volume_multiple
FROM session_stats
ORDER BY
  CASE market_session
    WHEN 'open_30m' THEN 1
    WHEN 'regular_other' THEN 2
    WHEN 'close_30m' THEN 3
    WHEN 'after_hours' THEN 4
    WHEN 'overnight' THEN 5
    WHEN 'pre_market' THEN 6
    WHEN 'weekend_or_holiday' THEN 7
    ELSE 8
  END;
