-- Q0 Token Metadata Check
-- Verifies CRCLx metadata on Solana and verified EVM chains.

WITH registry AS (
  SELECT *
  FROM (
    VALUES
      ('solana', 'XsueG8BtpquVJX9LVLLEGuViXUungE6WmK5YZ3p3bd1'),
      ('ethereum', '0xfebded1b0986a8ee107f5ab1a1c5a813491deceb'),
      ('arbitrum', '0xfebded1b0986a8ee107f5ab1a1c5a813491deceb'),
      ('bnb', '0xfebded1b0986a8ee107f5ab1a1c5a813491deceb'),
      ('mantle', '0xfebded1b0986a8ee107f5ab1a1c5a813491deceb')
  ) AS t(chain, address_text)
),
solana_meta AS (
  SELECT
    'solana' AS chain,
    token_mint_address AS address_text,
    symbol,
    name,
    decimals,
    CAST(NULL AS timestamp) AS updated_at
  FROM tokens_solana.fungible
  WHERE token_mint_address = 'XsueG8BtpquVJX9LVLLEGuViXUungE6WmK5YZ3p3bd1'
),
evm_meta AS (
  SELECT
    blockchain AS chain,
    lower(to_hex(contract_address)) AS address_text,
    symbol,
    name,
    decimals,
    CAST(_updated_at AS timestamp) AS updated_at
  FROM tokens.erc20
  WHERE blockchain IN ('ethereum', 'arbitrum', 'bnb', 'mantle')
    AND contract_address = 0xfebded1b0986a8ee107f5ab1a1c5a813491deceb
)
SELECT
  r.chain,
  r.address_text AS expected_address,
  coalesce(s.symbol, e.symbol) AS symbol,
  coalesce(s.name, e.name) AS name,
  coalesce(s.decimals, e.decimals) AS decimals,
  coalesce(s.updated_at, e.updated_at) AS updated_at,
  CASE WHEN s.address_text IS NOT NULL OR e.address_text IS NOT NULL THEN true ELSE false END AS found_in_metadata
FROM registry r
LEFT JOIN solana_meta s
  ON r.chain = s.chain AND r.address_text = s.address_text
LEFT JOIN evm_meta e
  ON r.chain = e.chain AND lower(replace(r.address_text, '0x', '')) = e.address_text
ORDER BY r.chain;
