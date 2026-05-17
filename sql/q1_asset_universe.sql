-- Q1 Asset Universe
-- Verified assets are included in downstream analytics.

WITH crclx_assets AS (
  SELECT *
  FROM (
    VALUES
      (
        'solana',
        'spl',
        'XsueG8BtpquVJX9LVLLEGuViXUungE6WmK5YZ3p3bd1',
        'CRCLx',
        'RWA.xyz + Solscan/OpenSea; Dune dex_solana.trades smoke tested',
        'high',
        true
      ),
      ('ethereum', 'erc20', '0xfebded1b0986a8ee107f5ab1a1c5a813491deceb', 'CRCLx/CRCLX', 'RWA.xyz + Etherscan', 'high', true),
      ('arbitrum', 'erc20', '0xfebded1b0986a8ee107f5ab1a1c5a813491deceb', 'CRCLx/CRCLX', 'RWA.xyz + Arbiscan', 'high', true),
      ('bnb', 'bep20', '0xfebded1b0986a8ee107f5ab1a1c5a813491deceb', 'CRCLx/CRCLX', 'RWA.xyz + BscScan', 'high', true),
      ('mantle', 'erc20', '0xfebded1b0986a8ee107f5ab1a1c5a813491deceb', 'CRCLx/CRCLX', 'RWA.xyz + Mantle explorer', 'high', true),
      ('gnosis', 'unverified', 'unverified', 'CRCLx brand only', 'Backed product page icon only', 'low', false),
      ('polygon', 'unverified', 'unverified', 'CRCLx brand only', 'Backed product page icon only', 'low', false),
      ('avalanche_c', 'unverified', 'unverified', 'CRCLx brand only', 'Backed product page icon only', 'low', false),
      ('fantom', 'unverified', 'unverified', 'CRCLx brand only', 'Backed product page icon only', 'low', false),
      ('base', 'unverified', 'unverified', 'CRCLx brand only', 'Backed product page icon only', 'low', false)
  ) AS t(chain, token_standard, contract_or_mint_address, symbol_representation, source_note, confidence, include_in_queries)
)
SELECT
  chain,
  token_standard,
  contract_or_mint_address,
  symbol_representation,
  source_note,
  confidence,
  include_in_queries
FROM crclx_assets
ORDER BY include_in_queries DESC, chain;
