-- ============================================================
-- STOCK MARKET DATABASE — Reusable Views
-- ============================================================

-- ── View 1: Full stock snapshot (latest price + fundamentals) ─
CREATE VIEW v_stock_snapshot AS
WITH latest_price AS (
    SELECT DISTINCT ON (company_id)
        company_id, close_price, price_date, volume
    FROM daily_prices ORDER BY company_id, price_date DESC
),
latest_earnings AS (
    SELECT DISTINCT ON (company_id)
        company_id, eps_actual, revenue, net_income, free_cash_flow
    FROM earnings ORDER BY company_id, fiscal_year DESC, fiscal_quarter DESC
)
SELECT
    c.ticker,
    c.company_name,
    s.sector_name,
    c.industry,
    c.exchange,
    ROUND(lp.close_price, 2)                        AS latest_price,
    lp.price_date                                   AS last_trade_date,
    lp.volume                                       AS latest_volume,
    ROUND(c.market_cap / 1e9, 2)                    AS market_cap_billions,
    c.shares_outstanding,
    ROUND(lp.close_price / NULLIF(le.eps_actual * 4, 0), 1)
                                                    AS pe_ratio,
    ROUND(le.net_income / NULLIF(le.revenue, 0) * 100, 1)
                                                    AS net_margin_pct
FROM companies      c
JOIN sectors        s  ON c.sector_id   = s.sector_id
JOIN latest_price   lp ON c.company_id  = lp.company_id
LEFT JOIN latest_earnings le ON c.company_id = le.company_id
WHERE c.is_active = TRUE;

-- ── View 2: Dividend calendar (next 90 days) ─────────────────
CREATE VIEW v_dividend_calendar AS
SELECT
    c.ticker,
    c.company_name,
    s.sector_name,
    d.ex_date,
    d.pay_date,
    d.dividend_amount,
    d.frequency,
    d.dividend_type
FROM dividends d
JOIN companies c ON d.company_id = c.company_id
JOIN sectors   s ON c.sector_id  = s.sector_id
ORDER BY d.ex_date;

-- ── View 3: Earnings calendar & beat/miss history ────────────
CREATE VIEW v_earnings_history AS
SELECT
    c.ticker,
    c.company_name,
    e.fiscal_quarter,
    e.fiscal_year,
    e.report_date,
    ROUND(e.eps_estimate, 4)                        AS eps_estimate,
    ROUND(e.eps_actual,   4)                        AS eps_actual,
    ROUND(e.eps_actual - e.eps_estimate, 4)         AS eps_surprise,
    ROUND((e.eps_actual - e.eps_estimate)
        / NULLIF(ABS(e.eps_estimate), 0) * 100, 1) AS surprise_pct,
    CASE WHEN e.eps_actual >= e.eps_estimate THEN 'Beat' ELSE 'Miss' END
                                                    AS beat_or_miss,
    ROUND(e.revenue   / 1000, 2)                    AS revenue_billions,
    ROUND(e.net_income/ 1000, 2)                    AS net_income_billions
FROM earnings  e
JOIN companies c ON e.company_id = c.company_id
ORDER BY e.report_date DESC;
