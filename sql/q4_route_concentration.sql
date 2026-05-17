-- Q4 Route Concentration
-- Volume share by route/source and venue.

WITH params AS (
  SELECT 'XsueG8BtpquVJX9LVLLEGuViXUungE6WmK5YZ3p3bd1' AS solana_mint
),
base AS (
  SELECT
    project,
    coalesce(trade_source, 'direct_or_unknown') AS trade_source,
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
by_route AS (
  SELECT
    project,
    trade_source,
    count(*) AS fills,
    sum(amount_usd) AS volume_usd
  FROM base
  GROUP BY 1, 2
)
SELECT
  project,
  trade_source,
  fills,
  volume_usd,
  volume_usd / nullif(sum(volume_usd) OVER (), 0) AS volume_share,
  row_number() OVER (ORDER BY volume_usd DESC NULLS LAST) AS concentration_rank
FROM by_route
ORDER BY volume_usd DESC NULLS LAST;
