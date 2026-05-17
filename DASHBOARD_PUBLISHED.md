# Published Dashboard State

Dashboard:

- URL: https://dune.com/ham37988/crclx-prop-amm-market-research
- Dashboard name: `CRCLx Prop-AMM Market Research`
- Dashboard ID: `212568`
- Uploaded CRCL OHLCV table: `dune.ham37988.dataset_crcl_intraday_ohlcv`
- Local publish manifest: `config/published_dashboard.json`

## Saved Queries

| Key | Query ID | Purpose |
| --- | ---: | --- |
| asset | `7522611` | CRCLx mint/contract universe |
| session | `7522612` | Solana DEX liquidity by New York market session |
| capacity | `7522613` | `$1k/$5k/$10k` session capacity screen |
| jupiter | `7522614` | Jupiter intent-level routing proxy |
| evm | `7522615` | verified EVM CRCLx activity scan |
| kpi | `7522616` | dashboard KPI rows |
| basis | `7522617` | hourly CRCLx/CRCL basis time series |
| reversion | `7522618` | discount-entry next-open reversion summary |
| routes | `7522619` | Solana route and venue concentration |

## Attached Visualizations

The public dashboard excludes duplicate KPI counter widgets, but keeps the main proof charts and tables attached.

| Key | Visualization ID | Widget |
| --- | ---: | --- |
| kpi_summary | `11473283` | KPI Summary table |
| basis_line | `11473293` | Hourly basis band |
| session_volume | `11473294` | Session volume |
| top_routes | `11473307` | Top routes by volume |
| route_share | `11473308` | Route volume share |
| reversion_table | `11473310` | Reversion summary |
| capacity_table | `11473311` | Capacity screen |
| jupiter_table | `11473312` | Jupiter intent capacity |
| asset_table | `11473315` | Asset universe |
| evm_table | `11473316` | EVM presence scan |

## Data Notes

- CRCL minute CSV range used by the uploaded dataset: `2025-06-05 16:38:00 UTC` to `2026-05-15 23:59:00 UTC`.
- CSV validation: `174,848` rows, `0` duplicate timestamps.
- Dashboard analysis window: recent `60` days.
- Jupiter data is an on-chain routing proxy, not RFQ or private liquidity.

## Maintenance

```bash
export PATH="$HOME/.local/bin:$PATH"
python3 scripts/update_dashboard_text.py
```
