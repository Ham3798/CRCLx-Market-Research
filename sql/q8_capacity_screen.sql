-- Q8 Capacity Screen
-- Approximates whether small notionals fit inside observed session liquidity.

WITH params AS (
  SELECT 'XsueG8BtpquVJX9LVLLEGuViXUungE6WmK5YZ3p3bd1' AS solana_mint
),
notionals AS (
  SELECT *
  FROM (VALUES 1000.0, 5000.0, 10000.0) AS t(target_notional_usd)
),
base AS (
  SELECT
    block_time,
    block_time AT TIME ZONE 'America/New_York' AS block_time_et,
    date(block_time AT TIME ZONE 'America/New_York') AS block_date_et,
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
    sum(amount_usd) AS total_volume_usd,
    sum(amount_usd) / nullif(count(DISTINCT block_date_et), 0) AS avg_daily_volume_usd,
    approx_percentile(amount_usd, 0.5) AS median_fill_usd,
    approx_percentile(amount_usd, 0.9) AS p90_fill_usd
  FROM classified
  GROUP BY 1
)
SELECT
  s.market_session,
  n.target_notional_usd,
  s.total_volume_usd,
  s.avg_daily_volume_usd,
  s.median_fill_usd,
  s.p90_fill_usd,
  n.target_notional_usd / nullif(s.avg_daily_volume_usd, 0) AS target_vs_avg_daily_session_volume,
  n.target_notional_usd / nullif(s.p90_fill_usd, 0) AS target_vs_p90_fill,
  CASE
    WHEN n.target_notional_usd <= s.p90_fill_usd THEN 'single_p90_fill_observed'
    WHEN n.target_notional_usd <= 0.05 * s.avg_daily_volume_usd THEN 'likely_feasible_small_share'
    WHEN n.target_notional_usd <= 0.20 * s.avg_daily_volume_usd THEN 'possible_but_material_share'
    ELSE 'thin_for_target'
  END AS capacity_bucket
FROM session_stats s
CROSS JOIN notionals n
ORDER BY
  CASE s.market_session
    WHEN 'open_30m' THEN 1
    WHEN 'regular_other' THEN 2
    WHEN 'close_30m' THEN 3
    WHEN 'after_hours' THEN 4
    WHEN 'overnight' THEN 5
    WHEN 'pre_market' THEN 6
    WHEN 'weekend_or_holiday' THEN 7
    ELSE 8
  END,
  n.target_notional_usd;
