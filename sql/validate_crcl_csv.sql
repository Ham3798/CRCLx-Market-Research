-- Validate uploaded CRCL intraday CSV before running basis/backtest queries.
-- Expected uploaded table: dune.ham37988.dataset_crcl_intraday_ohlcv

WITH rows AS (
  SELECT
    coalesce(
      try_cast(ts_utc AS timestamp),
      try(date_parse(ts_utc, '%Y-%m-%dT%H:%i')),
      try(date_parse(ts_utc, '%Y-%m-%d %H:%i:%s'))
    ) AS ts_utc,
    try_cast(open AS double) AS open,
    try_cast(high AS double) AS high,
    try_cast(low AS double) AS low,
    try_cast(close AS double) AS close,
    try_cast(volume AS double) AS volume,
    source
  FROM dune.ham37988.dataset_crcl_intraday_ohlcv
)
SELECT
  count(*) AS row_count,
  min(ts_utc) AS min_ts_utc,
  max(ts_utc) AS max_ts_utc,
  count(*) - count(DISTINCT ts_utc) AS duplicate_ts_count,
  count_if(ts_utc IS NULL) AS null_ts_count,
  count_if(open IS NULL OR high IS NULL OR low IS NULL OR close IS NULL OR volume IS NULL) AS null_ohlcv_count,
  count(DISTINCT source) AS source_count
FROM rows;
