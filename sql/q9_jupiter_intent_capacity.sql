-- Q9 Jupiter Intent Capacity
-- Intent-level CRCLx size/capacity using jupiter_solana.aggregator_swaps.
-- This complements raw dex_solana.trades, which can split one user swap across
-- multiple route legs.

WITH params AS (
  SELECT 'XsueG8BtpquVJX9LVLLEGuViXUungE6WmK5YZ3p3bd1' AS solana_mint
),
base AS (
  SELECT
    block_time,
    block_month,
    block_time AT TIME ZONE 'America/New_York' AS block_time_et,
    date(block_time AT TIME ZONE 'America/New_York') AS block_date_et,
    tx_id,
    tx_signer,
    amm,
    amm_name,
    jup_version,
    input_mint,
    output_mint,
    input_usd,
    output_usd,
    CASE
      WHEN output_mint = p.solana_mint THEN 'buy_crclx'
      WHEN input_mint = p.solana_mint THEN 'sell_crclx'
    END AS crclx_side,
    greatest(coalesce(input_usd, 0), coalesce(output_usd, 0)) AS intent_usd
  FROM jupiter_solana.aggregator_swaps s
  CROSS JOIN params p
  WHERE s.block_time >= now() - interval '60' day
    AND s.block_month >= date_trunc('month', current_date - interval '60' day)
    AND (s.input_mint = p.solana_mint OR s.output_mint = p.solana_mint)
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
  market_session,
  crclx_side,
  count(*) AS jupiter_swaps,
  count(DISTINCT tx_id) AS tx_count,
  count(DISTINCT tx_signer) AS unique_signers,
  sum(intent_usd) AS intent_volume_usd,
  approx_percentile(intent_usd, 0.5) AS median_intent_usd,
  approx_percentile(intent_usd, 0.9) AS p90_intent_usd,
  count_if(intent_usd >= 1000) AS intents_gte_1k,
  count_if(intent_usd >= 5000) AS intents_gte_5k,
  count_if(intent_usd >= 10000) AS intents_gte_10k
FROM classified
GROUP BY 1, 2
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
  END,
  crclx_side;
