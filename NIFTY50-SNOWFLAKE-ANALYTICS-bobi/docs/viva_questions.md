# Demo notes

**Why does the source contain 65 tickers for 50 companies?** Historical ticker changes. Show MUNDRAPORT in Bronze and its current mapped company ADANIPORTS in lineage.

**What is the fact key?** An ISIN, trading date and series. Historical symbol aliases are normalized before the fact comparison.

**Why not replace blank trades with zero?** A missing count means unavailable information. A zero is an observed measurement.

**Where is CDC?** Gold compares null-safe typed values and merges inserts and updates. Batch IDs suppress replay. They do not implement row-level CDC. No source deletes are inferred.

**Which changes preserve history?** A name correction is Type 1. An industry change is Type 2. Validity follows observation time because no dated company history is available.

**How do we trace errors?** The delivery ID can appear in several run attempts. Each run has start and terminal events. Follow its run ID through step totals, file rows and the changed business keys.

**What remains uncertain?** The source cannot establish point-in-time index membership or corporate-action-adjusted returns. Local results need verification in Snowflake.
