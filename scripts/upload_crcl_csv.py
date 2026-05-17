#!/usr/bin/env python3
"""Upload CRCL intraday OHLCV CSV to Dune as crcl_intraday_ohlcv.

This script reads the Dune API key from ~/.config/dune/config.yaml.
It does not read .env.

CSV columns expected:
  ts_utc, ts_et, open, high, low, close, volume, source
"""

from __future__ import annotations

import json
import ssl
import sys
import urllib.error
import urllib.request
from pathlib import Path


CONFIG_PATH = Path.home() / ".config" / "dune" / "config.yaml"
UPLOAD_URL = "https://api.dune.com/api/v1/uploads/csv"


def read_api_key() -> str:
    if not CONFIG_PATH.exists():
        raise SystemExit(f"Dune config not found: {CONFIG_PATH}")

    for line in CONFIG_PATH.read_text().splitlines():
        stripped = line.strip()
        if stripped.startswith("api_key:"):
            return stripped.split(":", 1)[1].strip().strip('"').strip("'")

    raise SystemExit(f"api_key not found in {CONFIG_PATH}")


def ssl_context() -> ssl.SSLContext:
    try:
        import certifi

        return ssl.create_default_context(cafile=certifi.where())
    except ImportError:
        return ssl.create_default_context()


def main() -> int:
    if len(sys.argv) != 2:
        print("usage: upload_crcl_csv.py path/to/crcl_intraday_ohlcv.csv", file=sys.stderr)
        return 2

    csv_path = Path(sys.argv[1])
    if not csv_path.exists():
        print(f"CSV file not found: {csv_path}", file=sys.stderr)
        return 2

    payload = {
        "table_name": "crcl_intraday_ohlcv",
        "data": csv_path.read_text(),
        "description": "CRCL intraday OHLCV for CRCLx basis analysis.",
        "is_private": False,
    }

    request = urllib.request.Request(
        UPLOAD_URL,
        data=json.dumps(payload).encode("utf-8"),
        headers={
            "Content-Type": "application/json",
            "X-DUNE-API-KEY": read_api_key(),
        },
        method="POST",
    )

    try:
        with urllib.request.urlopen(request, timeout=120, context=ssl_context()) as response:
            print(response.read().decode("utf-8"))
    except urllib.error.HTTPError as exc:
        print(exc.read().decode("utf-8"), file=sys.stderr)
        return 1

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
