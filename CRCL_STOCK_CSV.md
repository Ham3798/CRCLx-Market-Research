# CRCL Stock CSV

CRCL minute OHLCV is needed because Dune provides the on-chain CRCLx execution data, while the CRCL equity reference price must come from an external market data source.

## Required Schema

Use this public-safe schema for Dune upload:

```text
ts_utc,timestamp
ts_et,timestamp
open,double
high,double
low,double
close,double
volume,double
source,string
```

The current saved queries expect the uploaded table:

```text
dune.ham37988.dataset_crcl_intraday_ohlcv
```

For a different Dune namespace, update the table name in:

- `sql/validate_crcl_csv.sql`
- `sql/q6_crcl_spot_join.sql`
- `sql/q7_reversion_backtest.sql`
- `sql/q11_dashboard_kpis.sql`
- `sql/q12_basis_hourly_timeseries.sql`
- `sql/q13_reversion_summary.sql`

## Validation

Run the validation SQL after upload:

```bash
export PATH="$HOME/.local/bin:$PATH"
dune query run-sql --sql "$(cat sql/validate_crcl_csv.sql)" -o json --timeout 120
```

Expected checks:

- row count is non-zero
- `min(ts_utc)` and `max(ts_utc)` cover the intended window
- duplicate timestamp count is `0`
- OHLCV null count is `0`

## Public Data Rule

Dune Free uploaded tables are public. Do not upload or commit data unless the source license allows public redistribution or the dataset has been transformed into a public-safe derivative.

This repository intentionally does not commit raw CRCL minute CSV files.
