-- What a closing or reversing trade closed, which the table could not say before.
--
--   closed_volume         the volume the trade closed, in lots like volume. In (opening, or adding to a
--                         position): 0. Out (closing, in full or in part): equal to volume. InOut (reversal): the
--                         closed position's volume, less than volume, which is the full fill.
--   closed_position_id    the position the trade closed, in full or in part. In: 0. Out: the same as position_id.
--                         InOut: the closed position, while position_id is the new one.
--                         Non-zero exactly when closed_volume is above 0.
--
-- Both are 0 on every non-trading record. A trade server that exports them never writes NULL into either.
--
-- Nullable and without a DEFAULT, unlike every other column of the table, on purpose:
--   - the rows already there are not backfilled, and NULL is what says "written without the column" - a 0
--     would pass an old closing trade off as an opening one and an old closing trade off as one that closed nothing, and a NaN
--     would turn sum() over closed_volume into NaN;
--   - the trade server inserts with an explicit column list, so a version that does not know the columns keeps
--     inserting unchanged and its rows get NULL too;
--   - with no default PostgreSQL only records the columns in the catalogue: the table is not rewritten, and the
--     ACCESS EXCLUSIVE lock ADD COLUMN takes is held for that moment only. It still has to queue behind the
--     transactions already using the table, and the inserts behind it.
--
-- One statement, so the two columns arrive together or not at all. ADD COLUMN can only append, so they are the
-- last two columns, in this order. views/trades_history.sql exposes them.

ALTER TABLE ##trades_table##
    ADD COLUMN IF NOT EXISTS closed_volume        NUMERIC NULL,
    ADD COLUMN IF NOT EXISTS closed_position_id   BIGINT  NULL;
