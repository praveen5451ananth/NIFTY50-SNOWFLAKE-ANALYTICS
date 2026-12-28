# Source contract and reconciliation

One company snapshot and one price file per batch. Fields are positional. Preserve the source spelling and order. For all deliveries verify headers and number of fields externally before staging. A transformed COPY does not enforce this contract fully.

| Source position and field | Bronze → Silver |
|---|---|
| 1 Date | d → trade_date, ISO date |
| 2 Symbol | sym → symbol, uppercased, trimmed and mapped |
| 3 Series | series → series, EQ |
| 4 Prev Close | prev → prev_close |
| 5–9 Open, High, Low, Last, Close | op, hi, lo, last_px, cl → corresponding price fields |
| 10 VWAP | vwap → vwap |
| 11 Volume | vol → volume, required nonnegative integer |
| 12 Turnover | turnover → turnover in source units |
| 13 Trades | trades → trades, nullable |
| 14 Deliverable Volume | delivery → deliverable_volume, nullable |
| 15 %Deliverble | pct → delivery_ratio in [0,1] |

Company file order: Company Name, Industry, Symbol, Series, ISIN Code. Target columns company, industry, symbol, series and isin. Required labels, EQ series, 12-character ISIN, unique ISIN and symbol. Master failures block the delivery. Numeric prices and VWAP use NUMBER(24,6), turnover NUMBER(38,6), delivery ratio NUMBER(18,10). Bronze preserves text after CSV parsing. Empty fields stay empty. Reserved NULL sentinel __N50_RESERVED_NULL_7C21__ must not appear. Keep staged originals for byte-identical replay.

Reject unmapped symbols, malformed numbers and dates, inconsistent or nonpositive OHLC, invalid quantities and out-of-range delivery ratios. Quarantine all conflicting duplicated keys. A row gets its first failing reason. Missing optional metrics stay NULL. Do not impute missing trades as zero. Check proceeds when some or all price rows are quarantined. A successful run still requires quality review.

## Audit storage

PIPELINE_RUN stores an event UUID, run UUID, pipeline, batch, status, timestamp, executor context, error summary and step comment. Owner-rights role context may reflect the procedure owner. For caller attribution use Snowflake query history as well. N50_EVENTS stores file counts, acceptance/rejection totals, Gold changes, portfolio totals and the durable success marker. N50_CHANGES stores raw and normalized row images or old and incoming business values. Record keys identify file/row or ISIN/date/series. DATA_LINEAGE links by run, entity and source row for changed records. Before/after Gold payloads have different technical fields. The new payload is the incoming change, not a complete temporal dimension row.

STEP_AUDIT, FILE_AUDIT, LAYER_AUDIT, DQ_RULE_LOG, DQ_REJECTED_ROWS, CHANGE_LOG, ERROR_LOG and DATA_LINEAGE are views, avoiding duplicate audit storage. Only operations through the supplied procedure are tracked. Row-level snapshots consume storage. Establish retention and source-file policies before operational use.
