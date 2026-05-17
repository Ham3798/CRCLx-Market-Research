#!/usr/bin/env python3
"""Publish CRCLx saved queries, visualizations, and a Dune dashboard.

This script uses the local Dune CLI and the API key already configured for it.
It does not read .env files.
"""

from __future__ import annotations

import json
import os
import subprocess
import sys
import time
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]


def run_dune(args: list[str], *, input_text: str | None = None) -> dict:
    env = os.environ.copy()
    env["PATH"] = f"{Path.home() / '.local' / 'bin'}:{env.get('PATH', '')}"
    cmd = ["dune", *args, "-o", "json"]
    for attempt in range(5):
        proc = subprocess.run(
            cmd,
            input=input_text,
            text=True,
            capture_output=True,
            cwd=ROOT,
            env=env,
        )
        if proc.returncode == 0:
            return json.loads(proc.stdout)
        error_text = f"{proc.stdout}\n{proc.stderr}"
        if "429" in error_text or "too many requests" in error_text.lower():
            wait_seconds = 20 * (attempt + 1)
            print(f"Dune rate limited; retrying in {wait_seconds}s: {' '.join(cmd)}", file=sys.stderr)
            time.sleep(wait_seconds)
            continue
        raise RuntimeError(
            f"command failed: {' '.join(cmd)}\nstdout:\n{proc.stdout}\nstderr:\n{proc.stderr}"
        )
    raise RuntimeError(
        f"command failed after retries: {' '.join(cmd)}\nstdout:\n{proc.stdout}\nstderr:\n{proc.stderr}"
    )


def create_query(file_path: str, name: str, description: str) -> int:
    sql = (ROOT / file_path).read_text()
    try:
        payload = run_dune(
            [
                "query",
                "create",
                "--name",
                name,
                "--description",
                description,
                "--sql",
                sql,
            ]
        )
    except RuntimeError as exc:
        message = str(exc)
        if "limit" not in message.lower() and "quota" not in message.lower():
            raise
        raise RuntimeError(
            "Saved query creation hit a Dune limit. Archive unrelated queries in the Dune UI or add "
            "a specific archival list to this script before retrying."
        ) from exc

    query_id = payload.get("query_id") or payload.get("id")
    if not query_id:
        raise RuntimeError(f"query create returned no id: {payload}")
    return int(query_id)


def create_viz(query_id: int, name: str, viz_type: str, options: dict, description: str = "") -> int:
    args = [
        "visualization",
        "create",
        "--query-id",
        str(query_id),
        "--name",
        name,
        "--type",
        viz_type,
        "--options",
        json.dumps(options, separators=(",", ":")),
    ]
    if description:
        args.extend(["--description", description])
    payload = run_dune(args)
    viz_id = payload.get("visualization_id") or payload.get("id")
    if not viz_id:
        raise RuntimeError(f"visualization create returned no id: {payload}")
    return int(viz_id)


def find_visualization(query_id: int, name: str) -> int | None:
    payload = run_dune(["visualization", "list", "--query-id", str(query_id)])
    for item in payload.get("results", []):
        if item.get("name") == name:
            return int(item["id"])
    return None


def load_state(output_path: Path) -> dict:
    if not output_path.exists():
        return {}
    return json.loads(output_path.read_text())


def save_state(output_path: Path, state: dict) -> None:
    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_text(json.dumps(state, indent=2, sort_keys=True))


def table_options(columns: list[str], *, items_per_page: int = 25) -> dict:
    return {
        "itemsPerPage": items_per_page,
        "columns": [
            {
                "name": column,
                "title": column,
                "type": "normal",
                "alignContent": "right" if any(token in column for token in ["usd", "pct", "count", "fills", "volume", "basis", "entries", "share", "rank", "traders", "tx"]) else "left",
                "isHidden": False,
            }
            for column in columns
        ],
    }


def counter_options(row_number: int, label: str, *, prefix: str = "", suffix: str = "", decimals: int = 2) -> dict:
    return {
        "counterColName": "value",
        "rowNumber": row_number,
        "stringDecimal": decimals,
        "stringPrefix": prefix,
        "stringSuffix": suffix,
        "counterLabel": label,
        "coloredPositiveValues": False,
        "coloredNegativeValues": False,
    }


def line_options(x_col: str, y_cols: list[str], *, x_title: str, y_title: str) -> dict:
    return {
        "globalSeriesType": "line",
        "sortX": True,
        "legend": {"enabled": True},
        "series": {"stacking": None},
        "xAxis": {"title": {"text": x_title}},
        "yAxis": [{"title": {"text": y_title}}],
        "columnMapping": {x_col: "x", **{col: "y" for col in y_cols}},
        "seriesOptions": {col: {"type": "line", "yAxis": 0, "zIndex": 0} for col in y_cols},
    }


def column_options(x_col: str, y_cols: list[str], *, x_title: str, y_title: str) -> dict:
    return {
        "globalSeriesType": "column",
        "sortX": True,
        "legend": {"enabled": True},
        "series": {"stacking": None},
        "xAxis": {"title": {"text": x_title}},
        "yAxis": [{"title": {"text": y_title}}],
        "columnMapping": {x_col: "x", **{col: "y" for col in y_cols}},
        "seriesOptions": {col: {"type": "column", "yAxis": 0, "zIndex": 0} for col in y_cols},
    }


def pie_options(category_col: str, value_col: str) -> dict:
    return {
        "globalSeriesType": "pie",
        "sortX": True,
        "showDataLabels": True,
        "columnMapping": {category_col: "x", value_col: "y"},
        "seriesOptions": {value_col: {"type": "pie", "yAxis": 0, "zIndex": 0}},
    }


def main() -> int:
    if os.environ.get("CONFIRM_PUBLISH") != "1":
        print("Refusing to publish without CONFIRM_PUBLISH=1", file=sys.stderr)
        return 2

    query_specs = [
        ("asset", "sql/q1_asset_universe.sql", "CRCLx Asset Universe", "Verified and excluded CRCLx contract/mint universe."),
        ("session", "sql/q3_session_liquidity.sql", "CRCLx Session Liquidity", "CRCLx Solana DEX liquidity by New York market session."),
        ("capacity", "sql/q8_capacity_screen.sql", "CRCLx Capacity Screen", "Capacity estimate for 1k, 5k, and 10k USD notionals by session."),
        ("jupiter", "sql/q9_jupiter_intent_capacity.sql", "CRCLx Jupiter Intent Capacity", "Intent-level CRCLx capacity using Jupiter aggregator swaps."),
        ("evm", "sql/q10_evm_presence_scan.sql", "CRCLx EVM Presence Scan", "Verified EVM CRCLx activity scan."),
        ("kpi", "sql/q11_dashboard_kpis.sql", "CRCLx Dashboard KPIs", "Compact CRCLx/CRCL basis KPIs."),
        ("basis", "sql/q12_basis_hourly_timeseries.sql", "CRCLx Hourly Basis Timeseries", "Hourly CRCLx/CRCL basis and matched volume."),
        ("reversion", "sql/q13_reversion_summary.sql", "CRCLx Reversion Summary", "Aggregated discount entry reversion by session."),
        ("routes", "sql/q14_top_routes.sql", "CRCLx Top Routes", "Top Solana route and venue concentration."),
    ]

    output_path = ROOT / "config" / "published_dashboard.json"
    state = load_state(output_path)
    query_ids: dict[str, int] = {key: int(value) for key, value in state.get("query_ids", {}).items()}
    for key, file_path, name, description in query_specs:
        if key in query_ids:
            print(f"reusing query {key}: {query_ids[key]}")
            continue
        query_ids[key] = create_query(file_path, name, description)
        state["query_ids"] = query_ids
        save_state(output_path, state)
        print(f"created query {key}: {query_ids[key]}")

    viz_specs = [
        ("kpi_summary", "kpi", "KPI Summary", "table", table_options(["metric", "value", "unit"], items_per_page=25)),
        (
            "basis_line",
            "basis",
            "Hourly Basis Band",
            "chart",
            line_options("hour_et", ["p10_basis_pct", "median_basis_pct", "p90_basis_pct"], x_title="Hour ET", y_title="Basis %"),
        ),
        (
            "session_volume",
            "session",
            "Session Volume",
            "chart",
            column_options("market_session", ["total_volume_usd"], x_title="Market Session", y_title="Volume USD"),
        ),
        (
            "top_routes",
            "routes",
            "Top Routes By Volume",
            "chart",
            column_options("route_label", ["volume_usd"], x_title="Route", y_title="Volume USD"),
        ),
        ("route_share", "routes", "Route Volume Share", "chart", pie_options("route_label", "volume_usd")),
        ("reversion_table", "reversion", "Reversion Summary", "table", table_options(["entry_session", "discount_entries", "matched_exits", "entry_volume_usd", "median_entry_basis_pct", "min_entry_basis_pct", "median_reversion_pct_points", "avg_reversion_pct_points", "positive_reversion_entries"])),
        ("capacity_table", "capacity", "Capacity Screen", "table", table_options(["market_session", "target_notional_usd", "avg_daily_volume_usd", "median_fill_usd", "p90_fill_usd", "target_vs_avg_daily_session_volume", "target_vs_p90_fill", "capacity_bucket"], items_per_page=50)),
        ("jupiter_table", "jupiter", "Jupiter Intent Capacity", "table", table_options(["market_session", "crclx_side", "jupiter_swaps", "intent_volume_usd", "median_intent_usd", "p90_intent_usd", "intents_gte_1k", "intents_gte_5k", "intents_gte_10k"], items_per_page=50)),
        ("asset_table", "asset", "Asset Universe", "table", table_options(["chain", "token_standard", "contract_or_mint_address", "symbol_representation", "source_note", "confidence", "include_in_queries"], items_per_page=25)),
        ("evm_table", "evm", "EVM Presence Scan", "table", table_options(["source_table", "blockchain", "project", "fills", "tx_count", "unique_takers", "volume_usd", "first_seen", "last_seen"], items_per_page=25)),
    ]

    viz_ids_by_key: dict[str, int] = {key: int(value) for key, value in state.get("visualization_ids_by_key", {}).items()}
    for spec in viz_specs:
        viz_key, query_key, name, viz_type, options = spec
        if viz_key in viz_ids_by_key:
            print(f"reusing visualization {viz_key}: {viz_ids_by_key[viz_key]}")
            continue
        existing = find_visualization(query_ids[query_key], name)
        if existing:
            viz_ids_by_key[viz_key] = existing
            print(f"found visualization {viz_key}: {existing}")
        else:
            viz_ids_by_key[viz_key] = create_viz(query_ids[query_key], name, viz_type, options)
            print(f"created visualization {viz_key}: {viz_ids_by_key[viz_key]}")
        state["visualization_ids_by_key"] = viz_ids_by_key
        state["visualization_ids"] = list(viz_ids_by_key.values())
        save_state(output_path, state)

    text_widgets = [
        {
            "text": "# CRCLx Prop-AMM Market Research\n\nSolana-first dashboard for testing CRCLx liquidity, CRCL stock basis, and next-open reversion. CRCL stock minute OHLCV is uploaded as a public Dune dataset. Sessions use `America/New_York`; v1 handles weekends but not holiday/early-close calendars."
        },
        {
            "text": "## Method\n\n1. Verify CRCLx mint/contract universe. 2. Measure Solana DEX liquidity by US equity session. 3. Join CRCLx minute VWAP to uploaded CRCL minute OHLCV. 4. Screen discount events and next `open_30m` reversion. 5. Use Jupiter intent data as an on-chain routing proxy, not as RFQ or private liquidity."
        },
    ]

    dashboard = run_dune(
        [
            "dashboard",
            "create",
            "--name",
            "CRCLx Prop-AMM Market Research",
            "--text-widgets",
            json.dumps(text_widgets, separators=(",", ":")),
            "--visualization-ids",
            ",".join(str(viz_id) for viz_id in viz_ids_by_key.values()),
            "--columns-per-row",
            "2",
        ]
    )

    output = {
        "dashboard": dashboard,
        "query_ids": query_ids,
        "visualization_ids": list(viz_ids_by_key.values()),
        "visualization_ids_by_key": viz_ids_by_key,
    }
    save_state(output_path, output)
    print(json.dumps(output, indent=2, sort_keys=True))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
