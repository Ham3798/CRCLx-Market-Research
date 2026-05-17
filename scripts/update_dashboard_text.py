#!/usr/bin/env python3
"""Replace the CRCLx dashboard text widgets with methodology-first notes."""

from __future__ import annotations

import json
import os
import subprocess
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
DASHBOARD_ID = "212568"
DASHBOARD_NAME = "CRCLx Prop-AMM Market Research"


def run_dune(args: list[str]) -> dict:
    env = os.environ.copy()
    env["PATH"] = f"{Path.home() / '.local' / 'bin'}:{env.get('PATH', '')}"
    proc = subprocess.run(
        ["dune", *args, "-o", "json"],
        cwd=ROOT,
        env=env,
        text=True,
        capture_output=True,
        check=False,
    )
    if proc.returncode != 0:
        raise SystemExit(f"command failed: dune {' '.join(args)}\n{proc.stdout}\n{proc.stderr}")
    return json.loads(proc.stdout)


TEXT_WIDGETS = [
    {
        "position": {"row": 0, "col": 0, "size_x": 6, "size_y": 6},
        "text": """# CRCLx Prop-AMM Market Research

**Purpose:** market research for a CRCLx prop-AMM / market-making strategy before deployment.

**Core question:** when US equity markets are closed, does `CRCLx` trade below `CRCL`, and is public on-chain liquidity deep enough to buy that discount and rebalance around the next regular open?

**Decision frame:** this dashboard does not prove a finished arbitrage. It checks whether the market is worth a deeper MM / inventory-rebalancing backtest.

[Scope](#scope) · [Methodology](#methodology) · [Chart Guide](#chart-guide) · [Decision Rules](#decision-rules)""",
    },
    {
        "position": {"row": 6, "col": 0, "size_x": 6, "size_y": 12},
        "text": """## Scope

**Asset correction**
- `CRCL` is treated as a **NYSE / US equity session** asset, not a NASDAQ-specific asset.
- `CRCLx` is not the common stock itself. It is a tokenized tracker exposure to `CRCL`, so primary issuance/redemption friction and eligibility constraints matter.

**Data boundary**
- CRCLx DEX execution: `dex_solana.trades`
- Jupiter routed intent proxy: `jupiter_solana.aggregator_swaps`
- EVM activity scan: `dex.trades` and `dex_aggregator.trades`
- CRCL stock reference: external minute OHLCV uploaded to Dune as `dataset_crcl_intraday_ohlcv`
- Analysis window: recent 60 days

**Important boundary:** Jupiter data is an on-chain routing / intent proxy. It is **not** RFQ, OTC, CEX, internalized liquidity, or private market-maker flow.""",
    },
    {
        "position": {"row": 18, "col": 0, "size_x": 6, "size_y": 15},
        "text": """## Methodology

```mermaid
graph TD;
    A["CRCL minute OHLCV CSV"]-->B["Dune uploaded table"];
    C["CRCLx Solana trades from dex_solana.trades"]-->D["Minute CRCLx VWAP"];
    B-->E["Join by UTC minute"];
    D-->E;
    E-->F["Basis = CRCLx VWAP / CRCL close - 1"];
    F-->G["Find after-hours / pre-market discount entries"];
    G-->H["Compare with next open_30m basis"];
    C-->I["Session liquidity and route capacity"];
```

**Price construction**

```
CRCLx minute VWAP = sum(amount_usd) / sum(CRCLx token amount)
basis_pct = 100 * (CRCLx minute VWAP / CRCL minute close - 1)
```

**Session classification**
- `open_30m`: 09:30-10:00 ET
- `regular_other`: 10:00-15:30 ET
- `close_30m`: 15:30-16:00 ET
- `after_hours`: 16:00-20:00 ET
- `overnight`: 20:00-04:00 ET
- `pre_market`: 04:00-09:30 ET
- `weekend_or_holiday`: weekends; holiday and early-close calendar is a v1 gap

**Why raw trades:** CRCLx strategy prices are rebuilt from actual DEX executions instead of generic token price feeds, because session-level discounts and stale references are the object being tested.""",
    },
    {
        "position": {"row": 33, "col": 0, "size_x": 6, "size_y": 15},
        "text": """## Chart Guide

**KPI Summary**
- Shows matched CRCLx volume, median basis, discount minutes, and discount volume.
- Use this to decide whether the signal is large enough to discuss.

**Hourly Basis Band**
- Shows hourly `p10 / median / p90` CRCLx-vs-CRCL basis.
- Percentile bands are used instead of min/max so isolated outliers do not dominate the chart.

**Session Volume**
- Compares liquidity across open, regular, close, after-hours, overnight, pre-market, and weekend buckets.
- Use this to see whether liquidity disappears after the stock market close.

**Route Concentration**
- Shows whether flow is concentrated in Raydium, Jupiter-routed paths, or other venues.
- Use this to decide whether a prop-AMM needs routing integration rather than passive quoting only.

**Reversion Summary**
- Finds after-hours/pre-market minutes where `basis_pct < 0`.
- Compares them with the next observed `open_30m` basis within 3 days.

**Capacity Screen / Jupiter Intent Capacity**
- Compares `$1k / $5k / $10k` targets against observed volume, fill size, and Jupiter intent size.
- Use this as an execution feasibility screen, not a live order-book depth model.""",
    },
    {
        "position": {"row": 48, "col": 0, "size_x": 6, "size_y": 12},
        "text": """## Decision Rules

**Go**
- Discounts appear repeatedly outside regular hours.
- Next-open basis reversion remains positive after using CRCL minute bars.
- `$5k` intent or sliced execution looks plausible in the relevant exit window.
- Route concentration is manageable through Jupiter/Raydium-style routing.

**Borderline**
- Discounts exist but mostly come from stale close anchors, weekends, or thin overnight periods.
- `$1k` execution is plausible but `$5k+` capacity is weak.

**No-Go**
- Discounts disappear against next-open CRCL prices.
- Exit capacity is too small for intended notional.
- Expected gross edge cannot cover fees, slippage, inventory risk, and CRCL open-gap risk.

**Current dashboard thesis:** CRCLx public on-chain liquidity and discount/reversion behavior are measurable enough to justify deeper prop-AMM research, but execution should be modeled as sliced MM / inventory rebalancing, not risk-free arbitrage.""",
    },
    {
        "position": {"row": 60, "col": 0, "size_x": 6, "size_y": 8},
        "text": """## Caveats

- **Not a risk-free arbitrage:** CRCL can gap at the next open.
- **Reference price risk:** after the close, CRCL spot is stale or less reliable; CRCLx may be doing real price discovery.
- **Coverage gap:** Dune captures on-chain DEX data, not CEX, OTC, RFQ, or internalized liquidity.
- **Calendar gap:** weekends are handled; holidays and early closes are not fully encoded in v1.
- **Execution gap:** observed fills are a proxy for capacity, not a live orderbook simulation.
- **Legal/ops gap:** redemption, issuance, custody, and tokenized stock constraints must be checked separately.

**Use this dashboard as a consensus layer:** it answers whether the market is interesting enough for a deeper strategy model, not whether the trade should be deployed unchanged.""",
    },
]


CORE_VISUALIZATION_IDS = [
    11473283,  # KPI Summary
    11473293,  # Hourly basis band
    11473294,  # Session volume
    11473307,  # Top routes
    11473308,  # Route share
    11473310,  # Reversion summary
    11473311,  # Capacity screen
    11473312,  # Jupiter intent capacity
    11473315,  # Asset universe
    11473316,  # EVM presence scan
]


def reposition_visualizations() -> list[dict]:
    updated = []
    start_row = 68
    for index, visualization_id in enumerate(CORE_VISUALIZATION_IDS):
        row = start_row + (index // 2) * 8
        col = 0 if index % 2 == 0 else 3
        updated.append(
            {
                "visualization_id": visualization_id,
                "position": {"row": row, "col": col, "size_x": 3, "size_y": 8},
            }
        )
    return updated


def main() -> int:
    payload = run_dune(
        [
            "dashboard",
            "update",
            DASHBOARD_ID,
            "--name",
            DASHBOARD_NAME,
            "--text-widgets",
            json.dumps(TEXT_WIDGETS, separators=(",", ":")),
            "--visualization-widgets",
            json.dumps(reposition_visualizations(), separators=(",", ":")),
            "--columns-per-row",
            "2",
        ]
    )
    print(json.dumps(payload, indent=2, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
