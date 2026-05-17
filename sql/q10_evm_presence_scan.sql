-- Q10 EVM Presence Scan
-- Scans verified EVM CRCLx contracts for DEX activity. EVM is a secondary
-- analysis layer unless this scan shows meaningful activity.

WITH registry AS (
  SELECT *
  FROM (
    VALUES
      ('ethereum', 0xfebded1b0986a8ee107f5ab1a1c5a813491deceb),
      ('arbitrum', 0xfebded1b0986a8ee107f5ab1a1c5a813491deceb),
      ('bnb', 0xfebded1b0986a8ee107f5ab1a1c5a813491deceb),
      ('mantle', 0xfebded1b0986a8ee107f5ab1a1c5a813491deceb)
  ) AS t(blockchain, token_address)
),
raw_dex AS (
  SELECT
    'dex.trades' AS source_table,
    t.blockchain,
    t.project,
    t.block_time,
    t.tx_hash,
    t.taker,
    t.amount_usd
  FROM dex.trades t
  INNER JOIN registry r ON t.blockchain = r.blockchain
  WHERE t.block_time >= now() - interval '60' day
    AND t.block_month >= date_trunc('month', current_date - interval '60' day)
    AND (
      t.token_bought_address = r.token_address
      OR t.token_sold_address = r.token_address
    )
),
agg_dex AS (
  SELECT
    'dex_aggregator.trades' AS source_table,
    t.blockchain,
    t.project,
    t.block_time,
    t.tx_hash,
    t.taker,
    t.amount_usd
  FROM dex_aggregator.trades t
  INNER JOIN registry r ON t.blockchain = r.blockchain
  WHERE t.block_time >= now() - interval '60' day
    AND t.block_month >= date_trunc('month', current_date - interval '60' day)
    AND (
      t.token_bought_address = r.token_address
      OR t.token_sold_address = r.token_address
    )
),
combined AS (
  SELECT * FROM raw_dex
  UNION ALL
  SELECT * FROM agg_dex
)
SELECT
  source_table,
  blockchain,
  project,
  count(*) AS fills,
  count(DISTINCT tx_hash) AS tx_count,
  count(DISTINCT taker) AS unique_takers,
  sum(amount_usd) AS volume_usd,
  min(block_time) AS first_seen,
  max(block_time) AS last_seen
FROM combined
GROUP BY 1, 2, 3
ORDER BY volume_usd DESC NULLS LAST;
