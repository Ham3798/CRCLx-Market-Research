#!/usr/bin/env python3
"""Fetch CRCL 1-minute OHLCV from Massive REST Custom Bars and write Dune CSV.

The output schema matches the Dune upload table expected by the dashboard:
  ts_utc, ts_et, open, high, low, close, volume, source

This script does not read .env files. Provide the Massive API key with
--api-key, --api-key-file, MASSIVE_API_KEY, or ~/.config/massive/config.yaml.
"""

from __future__ import annotations

import argparse
import csv
import json
import os
import ssl
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from datetime import UTC, datetime, timedelta
from pathlib import Path
from zoneinfo import ZoneInfo


BASE_URL = "https://api.massive.com"
DEFAULT_CONFIG_PATH = Path.home() / ".config" / "massive" / "config.yaml"
ET = ZoneInfo("America/New_York")


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Fetch CRCL minute OHLCV from Massive and write Dune upload CSV."
    )
    parser.add_argument("--ticker", default="CRCL", help="Stock ticker. Default: CRCL")
    parser.add_argument("--from-date", required=True, help="Start date, YYYY-MM-DD")
    parser.add_argument("--to-date", required=True, help="End date, YYYY-MM-DD")
    parser.add_argument(
        "--output",
        default="data/crcl_intraday_ohlcv.csv",
        help="Output CSV path. Default: data/crcl_intraday_ohlcv.csv",
    )
    parser.add_argument(
        "--api-key",
        help="Massive API key. Prefer --api-key-file or MASSIVE_API_KEY for shell history safety.",
    )
    parser.add_argument("--api-key-file", help="File containing the Massive API key.")
    parser.add_argument(
        "--config",
        default=str(DEFAULT_CONFIG_PATH),
        help="YAML-like config containing api_key:. Default: ~/.config/massive/config.yaml",
    )
    parser.add_argument(
        "--adjusted",
        choices=["true", "false"],
        default="false",
        help="Whether to use split-adjusted prices. Default: false.",
    )
    parser.add_argument("--limit", type=int, default=50000, help="API page limit. Default: 50000")
    parser.add_argument(
        "--sleep",
        type=float,
        default=0.25,
        help="Seconds to sleep between paginated requests. Default: 0.25",
    )
    return parser.parse_args()


def read_api_key(args: argparse.Namespace) -> str:
    if args.api_key:
        return args.api_key.strip()

    if args.api_key_file:
        api_key_path = Path(args.api_key_file).expanduser()
        if not api_key_path.exists():
            raise SystemExit(f"Massive API key file not found: {api_key_path}")
        return api_key_path.read_text().strip()

    env_key = os.environ.get("MASSIVE_API_KEY", "").strip()
    if env_key:
        return env_key

    config_path = Path(args.config).expanduser()
    if config_path.exists():
        for line in config_path.read_text().splitlines():
            stripped = line.strip()
            if stripped.startswith("api_key:"):
                return stripped.split(":", 1)[1].strip().strip('"').strip("'")

    raise SystemExit(
        "Massive API key not found. Use --api-key-file, MASSIVE_API_KEY, "
        f"or {config_path} with api_key: <key>."
    )


def add_api_key(url: str, api_key: str) -> str:
    parsed = urllib.parse.urlparse(url)
    query = urllib.parse.parse_qsl(parsed.query, keep_blank_values=True)
    if not any(key == "apiKey" for key, _ in query):
        query.append(("apiKey", api_key))
    return urllib.parse.urlunparse(parsed._replace(query=urllib.parse.urlencode(query)))


def fetch_json(url: str) -> dict:
    request = urllib.request.Request(url, headers={"Accept": "application/json"})
    context = None
    try:
        import certifi

        context = ssl.create_default_context(cafile=certifi.where())
    except ImportError:
        context = ssl.create_default_context()

    try:
        with urllib.request.urlopen(request, timeout=120, context=context) as response:
            return json.loads(response.read().decode("utf-8"))
    except urllib.error.HTTPError as exc:
        body = exc.read().decode("utf-8", errors="replace")
        raise SystemExit(f"Massive API HTTP {exc.code}: {body}") from exc


def build_first_url(args: argparse.Namespace, api_key: str) -> str:
    path = (
        f"/v2/aggs/ticker/{urllib.parse.quote(args.ticker)}/range/"
        f"1/minute/{args.from_date}/{args.to_date}"
    )
    query = urllib.parse.urlencode(
        {
            "adjusted": args.adjusted,
            "sort": "asc",
            "limit": str(args.limit),
            "apiKey": api_key,
        }
    )
    return f"{BASE_URL}{path}?{query}"


def normalize_row(item: dict, source: str) -> dict:
    ts_utc = datetime.fromtimestamp(item["t"] / 1000, tz=UTC)
    ts_et = ts_utc.astimezone(ET)
    return {
        "ts_utc": ts_utc.strftime("%Y-%m-%d %H:%M:%S"),
        "ts_et": ts_et.strftime("%Y-%m-%d %H:%M:%S"),
        "open": item.get("o"),
        "high": item.get("h"),
        "low": item.get("l"),
        "close": item.get("c"),
        "volume": item.get("v"),
        "source": source,
    }


def validate_date(value: str) -> None:
    try:
        datetime.strptime(value, "%Y-%m-%d")
    except ValueError as exc:
        raise SystemExit(f"Invalid date {value!r}; expected YYYY-MM-DD") from exc


def main() -> int:
    args = parse_args()
    validate_date(args.from_date)
    validate_date(args.to_date)

    if datetime.strptime(args.to_date, "%Y-%m-%d") < datetime.strptime(args.from_date, "%Y-%m-%d"):
        raise SystemExit("--to-date must be on or after --from-date")

    api_key = read_api_key(args)
    url = build_first_url(args, api_key)
    rows: list[dict] = []
    page = 0

    while url:
        page += 1
        payload = fetch_json(url)
        status = payload.get("status")
        if status not in {"OK", "DELAYED"}:
            raise SystemExit(f"Unexpected Massive API status on page {page}: {status}; {payload}")

        for item in payload.get("results", []):
            rows.append(normalize_row(item, f"massive_rest_custom_bars_adjusted_{args.adjusted}"))

        next_url = payload.get("next_url")
        url = add_api_key(next_url, api_key) if next_url else ""
        if url:
            time.sleep(args.sleep)

    output_path = Path(args.output)
    output_path.parent.mkdir(parents=True, exist_ok=True)
    with output_path.open("w", newline="") as output_file:
        writer = csv.DictWriter(
            output_file,
            fieldnames=["ts_utc", "ts_et", "open", "high", "low", "close", "volume", "source"],
        )
        writer.writeheader()
        writer.writerows(rows)

    if rows:
        print(
            f"wrote {len(rows)} rows to {output_path} "
            f"({rows[0]['ts_utc']} UTC -> {rows[-1]['ts_utc']} UTC)"
        )
    else:
        print(f"wrote 0 rows to {output_path}")
        return 1

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
