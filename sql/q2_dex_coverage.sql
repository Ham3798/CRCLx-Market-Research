-- Q2 CRCLx DEX Coverage
-- Coverage by chain/project/source for verified CRCLx assets.

WITH params AS (
  SELECT
    30 AS days_back,
    'XsueG8BtpquVJX9LVLLEGuViXUungE6WmK5YZ3p3bd1' AS solana_mint
),
solana_trades AS (
  SELECT
    'solana' AS chain,
    project,
    coalesce(trade_source, 'direct_or_unknown') AS trade_source,
    block_time,
    trader_id,
    tx_id,
    amount_usd
  FROM dex_solana.trades t
  CROSS JOIN params p
  WHERE t.block_time >= now() - interval '30' day
    AND t.block_month >= date_trunc('month', current_date - interval '30' day)
    AND (
      t.token_bought_mint_address = p.solana_mint
      OR t.token_sold_mint_address = p.solana_mint
    )
)
SELECT
  chain,
  project,
  trade_source,
  count(*) AS fills,
  count(DISTINCT tx_id) AS tx_count,
  count(DISTINCT trader_id) AS unique_traders,
  sum(amount_usd) AS volume_usd,
  min(block_time) AS first_seen,
  max(block_time) AS last_seen
FROM solana_trades
GROUP BY 1, 2, 3
ORDER BY volume_usd DESC NULLS LAST;
