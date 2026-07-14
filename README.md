# Stock Market Database

A normalized relational database of stock prices, dividends, earnings, and analyst ratings — with 10 analytical SQL queries covering momentum signals, moving averages, fundamental ratios, earnings surprises, sector performance, and volume anomaly detection.

## Schema (3NF normalized)

```
sectors ──── companies ──── daily_prices
                │
                ├─── dividends
                ├─── earnings
                ├─── analyst_ratings
                └─── index_constituents ──── market_indices
```

### Tables

| Table | Rows | Description |
|-------|------|-------------|
| `sectors` | 10 | GICS sector classification |
| `market_indices` | 3 | SPY, QQQ, DIA index definitions |
| `companies` | 15 | Blue-chip stocks with fundamentals |
| `daily_prices` | 80 | OHLCV price history (Jan–Jun 2024) |
| `dividends` | 16 | Dividend payments with ex/pay dates |
| `earnings` | 12 | Quarterly EPS actual vs. estimate |
| `index_constituents` | 17 | Index membership and weights |
| `analyst_ratings` | 15 | Buy/Hold/Sell ratings with price targets |

## Files

| File | Description |
|------|-------------|
| `01_schema.sql` | DDL — tables, constraints, and indexes |
| `02_seed_data.sql` | Realistic data for 15 stocks (AAPL, MSFT, NVDA, GOOGL, META, JPM…) |
| `03_queries.sql` | 10 analytical queries |
| `04_views.sql` | 3 reusable views for BI tools |

## Analytical queries

1. **Simple & exponential moving averages** — 5-day and 20-day SMA with bullish/bearish signal
2. **Price momentum — 1M/3M/6M returns** — classic momentum factor with window function ranking
3. **52-week high/low analysis** — breakout candidates and range position scoring
4. **Earnings surprise analysis** — EPS beat/miss with surprise percentage and categories
5. **Key financial ratios** — P/E, P/S, debt-to-equity, FCF yield, net margin
6. **Dividend yield ranking** — annualized yield vs. current price with yield rank
7. **Sector performance** — avg return, annualized volatility, and Sharpe ratio estimate
8. **Analyst consensus** — aggregated Buy/Hold/Sell ratings with implied price target upside
9. **Index composition & weighted return** — per-stock contribution to SPY/QQQ returns
10. **Volume surge detector** — flags unusual volume spikes (breakout/breakdown signals)

## SQL features demonstrated

- **Window functions**: `AVG() OVER()`, `LAG()`, `RANK()`, `ROW_NUMBER()`, `PERCENT_RANK()`
- **Moving averages**: Rolling windows with `ROWS BETWEEN N PRECEDING AND CURRENT ROW`
- **CTEs**: Multi-step analytical pipelines
- **Conditional aggregation**: `CASE WHEN` inside `AVG()`, `SUM()`, `MAX()`
- **Self-referencing subqueries**: Latest price/earnings per company
- **DISTINCT ON**: PostgreSQL pattern for "latest record per group"
- **NULL handling**: `NULLIF()` for safe division

## How to run

```bash
# PostgreSQL
psql -U postgres -d stocks -f 01_schema.sql
psql -U postgres -d stocks -f 02_seed_data.sql
psql -U postgres -d stocks -f 03_queries.sql

# SQLite (remove DISTINCT ON, use subquery instead)
sqlite3 stocks.db < 01_schema.sql
sqlite3 stocks.db < 02_seed_data.sql

# DuckDB (recommended — fastest for analytics)
duckdb stocks.ddb < 01_schema.sql
duckdb stocks.ddb < 02_seed_data.sql
duckdb stocks.ddb < 03_queries.sql
```

## Production upgrade path

| Component | Tool |
|-----------|------|
| Live prices | `yfinance` Python library or Alpha Vantage API |
| News sentiment | NewsAPI + FinBERT NLP model |
| Scheduling | Apache Airflow DAG for daily price ingestion |
| Storage | PostgreSQL + TimescaleDB extension for time-series |
| Visualization | Grafana or Metabase connected to the database |

## Resume description

> **Stock Market Database** | [GitHub]
> Normalized relational database (3NF) tracking prices, dividends, earnings, and analyst ratings for 15 blue-chip stocks. Includes 10 analytical SQL queries: moving averages, momentum factor returns, 52-week range analysis, EPS surprise scoring, P/E and FCF yield ratios, analyst consensus aggregation, and volume anomaly detection — demonstrating window functions, CTEs, rolling windows, and multi-table joins.
