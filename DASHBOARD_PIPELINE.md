# Dashboard Pipeline

## Objective

Build a public Dune dashboard that tests whether CRCLx has:

- observable discounts versus CRCL outside regular US equity hours
- enough public on-chain liquidity for small sliced execution
- positive next-open basis reversion after discount entries

## Pipeline

1. Verify Dune CLI auth.
2. Search and inspect Dune datasets before writing SQL.
3. Upload public-safe CRCL minute OHLCV as a Dune dataset.
4. Validate uploaded stock data.
5. Run DEX queries with time and partition filters.
6. Join CRCLx minute VWAP with CRCL minute close.
7. Build saved queries, visualizations, and dashboard text.
8. Keep public dashboard text free of private discussion, local paths, API keys, and raw data redistribution.

## Query Set

| Query | Purpose |
| --- | --- |
| `q1_asset_universe.sql` | verified included/excluded CRCLx contract universe |
| `q3_session_liquidity.sql` | Solana DEX liquidity by US equity session |
| `q8_capacity_screen.sql` | `$1k/$5k/$10k` capacity screen |
| `q9_jupiter_intent_capacity.sql` | Jupiter intent-level routing proxy |
| `q10_evm_presence_scan.sql` | verified EVM presence scan |
| `q11_dashboard_kpis.sql` | compact dashboard KPI table |
| `q12_basis_hourly_timeseries.sql` | hourly CRCLx/CRCL basis band |
| `q13_reversion_summary.sql` | discount entry next-open reversion summary |
| `q14_top_routes.sql` | Solana route concentration |

## Interpretation Boundary

`jupiter_solana.aggregator_swaps` is not an RFQ feed. It is used to approximate routed on-chain user intent and swap-size distribution. RFQ, OTC, CEX, internalized liquidity, and private market-maker fills are outside this Dune coverage.

## Run All Strategy

The dashboard avoids duplicate KPI counter widgets because multiple visualizations backed by the same query can increase Dune `Run all queries` fanout. Heavier deep-dive widgets may still hit Dune rate limits on free plans; refresh them individually if needed.
