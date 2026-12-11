<div align="center">

# cash_transfers

**The cash movements on an account, over the columns a transfer actually populates — a view over `trades`**

PostgreSQL · view · [Schema Reference](../SCHEMA_REFERENCE.md)

[Overview](#overview) · [Final SQL](#final-sql) · [Columns](#columns) · [Collateral transfers](#collateral-transfers) · [Scripts](#scripts)

</div>

---

## Overview

| | |
|---|---|
| Engine | PostgreSQL |
| Kind | View over [`trades`](trades.md) |
| Default name | `cash_transfers` — renamed with `--variables cash_transfers_view=…` |
| Rows | Every `trade_type` except `0`, `1`, `14`, `15` — today `2`–`13` and `16`–`21` |
| Columns | The 22 a cash movement carries, plus `time_inserted` and `is_collateral` |
| Grants | `ro`: `SELECT` · `exporter`: none |

Everything in `trades` that is not a trade — the non-trading records; what each `trade_type` means is under
[`trades` → `trade_type`](trades.md#trade_type).

The filter is the **complement** of [`trades_history`](trades_history.md)'s rather than a list of the transfer
types, so the two views partition the table: a trade type the trade server gains later shows up here instead of
disappearing from both.

A cash movement carries a fixed subset of the `trades` columns, and this view is that subset. The rest hold
a default — `0`, or `NaN` for some numeric columns — and are not exposed, so nothing invites a reader to draw a
conclusion from them.

---

## Final SQL

The view as the migrator creates it, under the default names.

```sql
CREATE VIEW cash_transfers AS
SELECT
       -- always populated
       sender_id,
       group_name,
       symbol_name,                         -- the currency the transfer was made in
       trade_id,
       time_created,
       time_modified,
       trading_account_id,
       group_id,
       trade_type,                          -- which kind of transfer this is
       notional_value_in_original_currency, -- the amount, in the transfer currency
       notional_value_in_account_currency,  -- the amount, converted to the account currency
       entry_type,                          -- In or Out; for collateral, by the sign of the amount
       reason,                              -- always Admin
       account_currency_decimal_places,
       comment,

       -- collateral transfers only: 0 on a plain transfer
       volume,
       contract_size,
       market_bid,
       market_ask,
       symbol_id,
       side,                                -- Buy or Sell, by the sign of the amount
       price_decimal_places,

       -- added by the view, not by the export
       time_inserted,
       symbol_id <> 0 AS is_collateral
FROM trades
WHERE trade_type NOT IN (
    0,  -- kBuy
    1,  -- kSell
    14, -- kBuyCancelled
    15  -- kSellCancelled
);
```

---

## Columns

Columns 1–22 are those of [`trades`](trades.md#columns), with the same types and meanings:

| # | Column | Populated |
|---|--------|-----------|
| 1 | `sender_id` | always |
| 2 | `group_name` | always |
| 3 | `symbol_name` | always |
| 4 | `trade_id` | always |
| 5 | `time_created` | always |
| 6 | `time_modified` | always |
| 7 | `trading_account_id` | always |
| 8 | `group_id` | always |
| 9 | `trade_type` | always |
| 10 | `notional_value_in_original_currency` | always |
| 11 | `notional_value_in_account_currency` | always |
| 12 | `entry_type` | always |
| 13 | `reason` | always |
| 14 | `account_currency_decimal_places` | always |
| 15 | `comment` | always |
| 16 | `volume` | collateral only |
| 17 | `contract_size` | collateral only |
| 18 | `market_bid` | collateral only |
| 19 | `market_ask` | collateral only |
| 20 | `symbol_id` | collateral only |
| 21 | `side` | collateral only |
| 22 | `price_decimal_places` | collateral only |
| 23 | `time_inserted` | *added by the view*: when the row landed in the database |
| 24 | `is_collateral` | *added by the view*: `symbol_id <> 0` |

`is_collateral` is a `BOOLEAN`.

---

## Collateral transfers

A **collateral transfer** is one whose currency differs from the account currency: its amount is in another
currency or an asset. The trade server resolves a symbol for it and fills columns 16–22
from that symbol and the top of its book; a plain transfer leaves them at `0`. `is_collateral` is what tells the two apart — `symbol_id` is the one of the seven that cannot legitimately be
`0` on a collateral transfer.

An account's transfer history is served by `idx_transfers_account_time_trades`, a partial index whose predicate is
written exactly as this view's `WHERE` clause, so it holds only the cash movements.

```sql
-- one account's deposits, withdrawals and other cash movements over a month
SELECT time_created, trade_type, entry_type, notional_value_in_account_currency, is_collateral, comment
FROM cash_transfers
WHERE sender_id = 1
  AND trading_account_id = 100042
  AND time_created >= '2026-09-01' AND time_created < '2026-10-01'
ORDER BY time_created;
```

---

## Scripts

| Script | Phase | Contributes |
|--------|-------|-------------|
| [`psql/views/cash_transfers.sql`](../../psql/views/cash_transfers.sql) | views | The view, as `CREATE OR REPLACE VIEW` |
| [`psql/20260828_01_add_reporting_indexes.sql`](../../psql/20260828_01_add_reporting_indexes.sql) | incremental | `idx_transfers_account_time_trades` on `trades`, matching the view's filter |
| [`psql/users/ro.sql`](../../psql/users/ro.sql) | users | `SELECT` for `ro` |

`CREATE OR REPLACE VIEW` keeps the grants the users phase applied, and can append a column at the end. It cannot
rename, reorder or drop one: a change like that needs an incremental script that drops the view first, and the run
that carries it has to pass `--users` so the grants come back.

---

## See also

[Schema Reference](../SCHEMA_REFERENCE.md) · [`trades`](trades.md) · [`trades_history`](trades_history.md)
