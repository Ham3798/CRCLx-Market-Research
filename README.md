# CRCLx Prop-AMM Market Research

Public-safe Dune SQL and helper scripts for CRCLx on-chain liquidity, basis, and prop-AMM market research.

## Scope

- On-chain source: Dune curated Solana and EVM DEX tables.
- Stock source: external CRCL minute OHLCV uploaded to Dune as a public dataset.
- Main analysis window: recent 60 days.
- Primary question: whether CRCLx trades below CRCL outside regular US equity hours, and whether public on-chain liquidity is large enough to support a market-making or inventory-rebalancing workflow.

## Public Dashboard

- Dashboard: https://dune.com/ham37988/crclx-prop-amm-market-research
- Uploaded stock table used by the saved Dune queries: `dune.ham37988.dataset_crcl_intraday_ohlcv`

The dashboard text avoids private discussion history, local machine paths, API keys, and raw CSV redistribution.

## Data Notes

- CRCLx Solana mint: `XsueG8BtpquVJX9LVLLEGuViXUungE6WmK5YZ3p3bd1`
- Verified EVM contract used by v1: `0xfebded1b0986a8ee107f5ab1a1c5a813491deceb`
- Jupiter data is used as an intent-level on-chain routing proxy. It is not an RFQ, OTC, CEX, or private market-maker feed.
- Dune Free uploaded tables are public. Do not commit raw proprietary CSV files to git.

## Folder Layout

- `sql/`: DuneSQL query sources.
- `scripts/`: CLI helpers for fetching CSVs, uploading public-safe data, and updating dashboard text/layout.
- `config/`: dashboard/query/visualization IDs. These are operational metadata, not secrets.

## Rebuild Notes

The scripts assume the Dune CLI is installed and authenticated through the user's normal Dune CLI config. They do not require a `.env` file.

Common commands:

```bash
export PATH="$HOME/.local/bin:$PATH"
dune whoami -o json
dune query run-sql --sql "SELECT 1 AS pipeline_smoke" -o json
python3 scripts/update_dashboard_text.py
```
