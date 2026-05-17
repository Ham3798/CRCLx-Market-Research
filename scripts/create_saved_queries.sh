#!/usr/bin/env bash
set -euo pipefail

# Creates saved Dune queries for the CRCLx dashboard.
# This is intentionally gated because it mutates remote Dune state.
#
# Usage:
#   CONFIRM_PUBLISH=1 scripts/create_saved_queries.sh

if [[ "${CONFIRM_PUBLISH:-}" != "1" ]]; then
  echo "Refusing to create saved Dune queries without CONFIRM_PUBLISH=1" >&2
  exit 2
fi

export PATH="$HOME/.local/bin:$PATH"

create_query() {
  local file="$1"
  local name="$2"
  local description="$3"

  dune query create \
    --name "$name" \
    --description "$description" \
    --sql "$(cat "$file")" \
    -o json
}

create_query "sql/q0_token_metadata_check.sql" "CRCLx Q0 Token Metadata Check" "Metadata verification for CRCLx Solana and EVM assets."
create_query "sql/q1_asset_universe.sql" "CRCLx Q1 Asset Universe" "Verified and pending CRCLx contract/mint universe."
create_query "sql/q2_dex_coverage.sql" "CRCLx Q2 DEX Coverage" "CRCLx DEX coverage by chain, project, and route source."
create_query "sql/q3_session_liquidity.sql" "CRCLx Q3 Session Liquidity" "New York market-session liquidity metrics for CRCLx DEX trading."
create_query "sql/q4_route_concentration.sql" "CRCLx Q4 Route Concentration" "CRCLx route and venue concentration."
create_query "sql/q5_session_vwap.sql" "CRCLx Q5 Session VWAP" "CRCLx VWAP by New York market session and trade side."
create_query "sql/q6_crcl_spot_join.sql" "CRCLx Q6 CRCL Spot Join" "CRCLx minute VWAP joined to uploaded CRCL intraday OHLCV."
create_query "sql/q7_reversion_backtest.sql" "CRCLx Q7 Reversion Backtest" "After-hours CRCLx discount events versus next regular open 30m basis."
create_query "sql/q8_capacity_screen.sql" "CRCLx Q8 Capacity Screen" "Capacity estimate for 1k, 5k, and 10k USD notionals by session."
create_query "sql/q9_jupiter_intent_capacity.sql" "CRCLx Q9 Jupiter Intent Capacity" "Intent-level CRCLx capacity using Jupiter aggregator swaps."
create_query "sql/q10_evm_presence_scan.sql" "CRCLx Q10 EVM Presence Scan" "EVM DEX activity scan for verified CRCLx contracts."
