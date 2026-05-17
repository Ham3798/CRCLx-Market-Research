#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 1 ]]; then
  echo "usage: $0 sql/query.sql [timeout_seconds]" >&2
  exit 2
fi

SQL_FILE="$1"
TIMEOUT_SECONDS="${2:-120}"

if [[ ! -f "$SQL_FILE" ]]; then
  echo "SQL file not found: $SQL_FILE" >&2
  exit 2
fi

export PATH="$HOME/.local/bin:$PATH"

dune query run-sql \
  --sql "$(cat "$SQL_FILE")" \
  -o json \
  --timeout "$TIMEOUT_SECONDS"
