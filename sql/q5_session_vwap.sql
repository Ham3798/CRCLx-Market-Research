-- Q5 CRCLx Session VWAP
-- VWAP by New York market session and CRCLx trade direction.

WITH params AS (
  SELECT 'XsueG8BtpquVJX9LVLLEGuViXUungE6WmK5YZ3p3bd1' AS solana_mint
),
base AS (
  SELECT
    block_time,
    block_time AT TIME ZONE 'America/New_York' AS block_time_et,
    amount_usd,
    CASE
      WHEN token_bought_mint_address = p.solana_mint THEN 'buy_crclx'
      WHEN token_sold_mint_address = p.solana_mint THEN 'sell_crclx'
    END AS crclx_side,
    CASE
      WHEN token_bought_mint_address = p.solana_mint THEN token_bought_amount
      WHEN token_sold_mint_address = p.solana_mint THEN token_sold_amount
    END AS crclx_amount
  FROM dex_solana.trades t
  CROSS JOIN params p
  WHERE t.block_time >= now() - interval '30' day
    AND t.block_month >= date_trunc('month', current_date - interval '30' day)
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
)
SELECT
  date(block_time_et) AS date_et,
  market_session,
  crclx_side,
  count(*) AS fills,
  sum(amount_usd) AS volume_usd,
  sum(crclx_amount) AS crclx_amount,
  sum(amount_usd) / nullif(sum(crclx_amount), 0) AS crclx_vwap_usd
FROM classified
WHERE crclx_amount > 0
GROUP BY 1, 2, 3
ORDER BY date_et DESC, market_session, crclx_side;
