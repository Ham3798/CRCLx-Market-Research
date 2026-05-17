-- Q14 Top Routes
-- Compact route concentration output for dashboard bar/pie charts.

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
ranked AS (
  SELECT
    concat(project, ' / ', trade_source) AS route_label,
    project,
    trade_source,
    count(*) AS fills,
    sum(amount_usd) AS volume_usd,
    sum(amount_usd) / nullif(sum(sum(amount_usd)) OVER (), 0) AS volume_share,
    row_number() OVER (ORDER BY sum(amount_usd) DESC NULLS LAST) AS concentration_rank
  FROM base
  GROUP BY 1, 2, 3
)
SELECT *
FROM ranked
WHERE concentration_rank <= 15
ORDER BY concentration_rank;
