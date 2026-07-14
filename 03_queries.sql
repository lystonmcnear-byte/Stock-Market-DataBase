-- ============================================================
-- STOCK MARKET DATABASE — Analytical Queries
-- ============================================================
-- 10 production-grade queries covering:
-- Moving averages, momentum signals, fundamental ratios,
-- dividend yield, earnings surprises, sector performance,
-- analyst consensus, and window function rankings
-- ============================================================


-- ============================================================
-- QUERY 1: Simple & Exponential Moving Averages (20-day SMA)
-- ── Technical indicator used in momentum trading strategies
-- ============================================================
WITH price_with_sma AS (
    SELECT
        c.ticker,
        c.company_name,
        p.price_date,
        p.close_price,
        -- 20-day simple moving average
        AVG(p.close_price) OVER (
            PARTITION BY p.company_id
            ORDER BY p.price_date
            ROWS BETWEEN 19 PRECEDING AND CURRENT ROW
        )                                           AS sma_20,
        -- 5-day simple moving average (short-term)
        AVG(p.close_price) OVER (
            PARTITION BY p.company_id
            ORDER BY p.price_date
            ROWS BETWEEN 4 PRECEDING AND CURRENT ROW
        )                                           AS sma_5,
        -- Prior day close for daily return
        LAG(p.close_price) OVER (
            PARTITION BY p.company_id
            ORDER BY p.price_date
        )                                           AS prev_close
    FROM daily_prices p
    JOIN companies    c ON p.company_id = c.company_id
)
SELECT
    ticker,
    company_name,
    price_date,
    close_price,
    ROUND(sma_5,  2)                                AS sma_5,
    ROUND(sma_20, 2)                                AS sma_20,
    -- Signal: price above both MAs = bullish
    CASE
        WHEN close_price > sma_20 AND sma_5 > sma_20 THEN 'Bullish'
        WHEN close_price < sma_20 AND sma_5 < sma_20 THEN 'Bearish'
        ELSE 'Neutral'
    END                                             AS ma_signal,
    -- Daily return %
    ROUND((close_price - prev_close) / NULLIF(prev_close,0) * 100, 2)
                                                    AS daily_return_pct
FROM price_with_sma
WHERE price_date >= '2024-03-01'
ORDER BY ticker, price_date;


-- ============================================================
-- QUERY 2: Price Momentum — 1M, 3M, 6M Returns
-- ── Classic momentum factor used in quantitative strategies
-- ============================================================
WITH price_anchors AS (
    SELECT
        company_id,
        MAX(CASE WHEN price_date = (
            SELECT MAX(price_date) FROM daily_prices WHERE company_id = p.company_id
        ) THEN close_price END)                     AS current_price,
        MAX(CASE WHEN price_date <= '2024-05-24' THEN close_price END)
                                                    AS price_1m_ago,
        MAX(CASE WHEN price_date <= '2024-03-24' THEN close_price END)
                                                    AS price_3m_ago,
        MAX(CASE WHEN price_date <= '2024-01-02' THEN close_price END)
                                                    AS price_6m_ago
    FROM daily_prices p
    GROUP BY company_id
)
SELECT
    c.ticker,
    c.company_name,
    s.sector_name,
    ROUND(pa.current_price, 2)                      AS current_price,
    ROUND((pa.current_price - pa.price_1m_ago)
        / NULLIF(pa.price_1m_ago, 0) * 100, 1)     AS return_1m_pct,
    ROUND((pa.current_price - pa.price_3m_ago)
        / NULLIF(pa.price_3m_ago, 0) * 100, 1)     AS return_3m_pct,
    ROUND((pa.current_price - pa.price_6m_ago)
        / NULLIF(pa.price_6m_ago, 0) * 100, 1)     AS return_6m_pct,
    -- Momentum rank (higher = stronger momentum)
    RANK() OVER (
        ORDER BY (pa.current_price - pa.price_6m_ago)
            / NULLIF(pa.price_6m_ago, 0) DESC
    )                                               AS momentum_rank
FROM price_anchors pa
JOIN companies     c ON pa.company_id = c.company_id
JOIN sectors       s ON c.sector_id   = s.sector_id
ORDER BY return_6m_pct DESC;


-- ============================================================
-- QUERY 3: 52-Week High / Low & Distance from Peak
-- ── Used to identify breakout candidates and oversold stocks
-- ============================================================
WITH price_ranges AS (
    SELECT
        company_id,
        MAX(high_price)   AS high_52w,
        MIN(low_price)    AS low_52w,
        MAX(CASE WHEN price_date = (
            SELECT MAX(price_date) FROM daily_prices WHERE company_id = p.company_id
        ) THEN close_price END) AS current_price
    FROM daily_prices p
    WHERE price_date >= '2024-01-01'
    GROUP BY company_id
)
SELECT
    c.ticker,
    c.company_name,
    s.sector_name,
    ROUND(pr.current_price, 2)                      AS current_price,
    ROUND(pr.high_52w, 2)                           AS high_52w,
    ROUND(pr.low_52w,  2)                           AS low_52w,
    -- % below 52w high (0% = at all-time high, negative = below)
    ROUND((pr.current_price - pr.high_52w)
        / NULLIF(pr.high_52w, 0) * 100, 1)         AS pct_from_52w_high,
    -- % above 52w low
    ROUND((pr.current_price - pr.low_52w)
        / NULLIF(pr.low_52w, 0) * 100, 1)          AS pct_above_52w_low,
    -- Position in 52w range (100% = at high, 0% = at low)
    ROUND((pr.current_price - pr.low_52w)
        / NULLIF(pr.high_52w - pr.low_52w, 0) * 100, 1)
                                                    AS range_position_pct
FROM price_ranges pr
JOIN companies    c ON pr.company_id = c.company_id
JOIN sectors      s ON c.sector_id   = s.sector_id
ORDER BY pct_from_52w_high DESC;


-- ============================================================
-- QUERY 4: Earnings Surprise Analysis (EPS Beat/Miss)
-- ── Quantifies how much companies beat or missed estimates
-- ============================================================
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
    CASE
        WHEN e.eps_actual > e.eps_estimate * 1.05 THEN 'Strong Beat (>5%)'
        WHEN e.eps_actual > e.eps_estimate         THEN 'Beat'
        WHEN e.eps_actual = e.eps_estimate         THEN 'In-line'
        WHEN e.eps_actual > e.eps_estimate * 0.95  THEN 'Miss'
        ELSE                                            'Strong Miss (>5%)'
    END                                             AS surprise_category,
    ROUND(e.revenue / 1000, 1)                      AS revenue_billions,
    ROUND(e.net_income / 1000, 1)                   AS net_income_billions
FROM earnings  e
JOIN companies c ON e.company_id = c.company_id
ORDER BY report_date DESC, surprise_pct DESC;


-- ============================================================
-- QUERY 5: Key Financial Ratios (P/E, P/S, Debt/Equity, FCF Yield)
-- ── Fundamental valuation metrics used by analysts
-- ============================================================
WITH latest_earnings AS (
    SELECT DISTINCT ON (company_id)
        company_id,
        eps_actual,
        revenue,
        net_income,
        total_assets,
        total_debt,
        cash,
        free_cash_flow
    FROM earnings
    ORDER BY company_id, fiscal_year DESC, fiscal_quarter DESC
),
latest_price AS (
    SELECT DISTINCT ON (company_id)
        company_id,
        close_price
    FROM daily_prices
    ORDER BY company_id, price_date DESC
)
SELECT
    c.ticker,
    c.company_name,
    s.sector_name,
    ROUND(lp.close_price, 2)                        AS stock_price,
    -- P/E ratio (annualized EPS = quarterly * 4)
    ROUND(lp.close_price / NULLIF(le.eps_actual * 4, 0), 1)
                                                    AS pe_ratio,
    -- Price-to-Sales (annualized revenue)
    ROUND(c.market_cap / NULLIF(le.revenue * 4 * 1000000, 0), 2)
                                                    AS ps_ratio,
    -- Net margin
    ROUND(le.net_income / NULLIF(le.revenue, 0) * 100, 1)
                                                    AS net_margin_pct,
    -- Debt-to-equity proxy (debt / (assets - debt))
    ROUND(le.total_debt / NULLIF(le.total_assets - le.total_debt, 0), 2)
                                                    AS debt_equity_ratio,
    -- FCF yield (annualized FCF / market cap)
    ROUND(le.free_cash_flow * 4 * 1000000
        / NULLIF(c.market_cap, 0) * 100, 2)        AS fcf_yield_pct,
    ROUND(c.market_cap / 1000000000, 1)             AS market_cap_billions
FROM companies      c
JOIN sectors        s  ON c.sector_id   = s.sector_id
JOIN latest_earnings le ON c.company_id = le.company_id
JOIN latest_price    lp ON c.company_id = lp.company_id
ORDER BY c.market_cap DESC;


-- ============================================================
-- QUERY 6: Dividend Yield & Dividend Growth Analysis
-- ── Income investing metrics — annualized yield vs price
-- ============================================================
WITH annual_dividends AS (
    SELECT
        company_id,
        SUM(dividend_amount) AS annual_dividend_per_share,
        COUNT(*)             AS payments_per_year,
        MAX(ex_date)         AS latest_ex_date
    FROM dividends
    WHERE ex_date >= '2024-01-01'
    GROUP BY company_id
),
latest_price AS (
    SELECT DISTINCT ON (company_id)
        company_id, close_price
    FROM daily_prices
    ORDER BY company_id, price_date DESC
)
SELECT
    c.ticker,
    c.company_name,
    s.sector_name,
    ROUND(lp.close_price, 2)                        AS stock_price,
    ROUND(ad.annual_dividend_per_share, 4)          AS annual_dividend,
    ad.payments_per_year,
    -- Dividend yield
    ROUND(ad.annual_dividend_per_share
        / NULLIF(lp.close_price, 0) * 100, 2)      AS dividend_yield_pct,
    ad.latest_ex_date,
    -- Yield rank among dividend payers
    RANK() OVER (
        ORDER BY ad.annual_dividend_per_share
            / NULLIF(lp.close_price, 0) DESC
    )                                               AS yield_rank
FROM annual_dividends ad
JOIN companies        c  ON ad.company_id = c.company_id
JOIN sectors          s  ON c.sector_id   = s.sector_id
JOIN latest_price     lp ON ad.company_id = lp.company_id
ORDER BY dividend_yield_pct DESC;


-- ============================================================
-- QUERY 7: Sector Performance — Average Returns & Volatility
-- ── Compares sectors on momentum and risk-adjusted returns
-- ============================================================
WITH stock_returns AS (
    SELECT
        p.company_id,
        p.price_date,
        p.close_price,
        LAG(p.close_price) OVER (
            PARTITION BY p.company_id ORDER BY p.price_date
        )                                           AS prev_close
    FROM daily_prices p
),
daily_returns AS (
    SELECT
        company_id,
        price_date,
        (close_price - prev_close) / NULLIF(prev_close, 0) AS daily_return
    FROM stock_returns
    WHERE prev_close IS NOT NULL
)
SELECT
    s.sector_name,
    COUNT(DISTINCT c.company_id)                    AS stocks_in_sector,
    ROUND(AVG(dr.daily_return) * 100, 4)            AS avg_daily_return_pct,
    -- Annualized return estimate (252 trading days)
    ROUND(AVG(dr.daily_return) * 252 * 100, 2)     AS annualized_return_pct,
    -- Volatility = standard deviation of daily returns (annualized)
    ROUND(
        -- SQLite-compatible stddev approximation
        SQRT(AVG(dr.daily_return * dr.daily_return)
            - AVG(dr.daily_return) * AVG(dr.daily_return))
        * SQRT(252) * 100
    , 2)                                            AS annualized_volatility_pct,
    -- Sharpe-like ratio (return / volatility, assuming 0% risk-free)
    ROUND(
        (AVG(dr.daily_return) * 252)
        / NULLIF(
            SQRT(AVG(dr.daily_return * dr.daily_return)
                - AVG(dr.daily_return) * AVG(dr.daily_return))
            * SQRT(252), 0)
    , 2)                                            AS sharpe_ratio_est
FROM daily_returns dr
JOIN companies     c ON dr.company_id = c.company_id
JOIN sectors       s ON c.sector_id   = s.sector_id
GROUP BY s.sector_name
ORDER BY annualized_return_pct DESC;


-- ============================================================
-- QUERY 8: Analyst Consensus & Price Target Upside
-- ── Aggregates Wall Street ratings into a consensus signal
-- ============================================================
WITH rating_scores AS (
    SELECT
        company_id,
        rating_date,
        firm_name,
        rating,
        price_target,
        -- Numeric score for consensus calculation
        CASE rating
            WHEN 'Strong Buy'    THEN 5
            WHEN 'Buy'           THEN 4
            WHEN 'Overweight'    THEN 4
            WHEN 'Outperform'    THEN 4
            WHEN 'Sector Perform' THEN 3
            WHEN 'Hold'          THEN 3
            WHEN 'Neutral'       THEN 3
            WHEN 'Underweight'   THEN 2
            WHEN 'Sell'          THEN 1
            ELSE 3
        END                                         AS rating_score,
        -- Keep only most recent rating per firm
        ROW_NUMBER() OVER (
            PARTITION BY company_id, firm_name
            ORDER BY rating_date DESC
        )                                           AS rn
    FROM analyst_ratings
),
latest_price AS (
    SELECT DISTINCT ON (company_id) company_id, close_price
    FROM daily_prices ORDER BY company_id, price_date DESC
)
SELECT
    c.ticker,
    c.company_name,
    COUNT(*)                                        AS analyst_count,
    ROUND(AVG(rs.rating_score), 2)                 AS consensus_score,
    CASE
        WHEN AVG(rs.rating_score) >= 4.0 THEN 'Strong Buy'
        WHEN AVG(rs.rating_score) >= 3.5 THEN 'Buy'
        WHEN AVG(rs.rating_score) >= 2.5 THEN 'Hold'
        ELSE                                   'Sell'
    END                                             AS consensus_rating,
    ROUND(lp.close_price, 2)                        AS current_price,
    ROUND(AVG(rs.price_target), 2)                  AS avg_price_target,
    ROUND(MAX(rs.price_target), 2)                  AS high_price_target,
    ROUND(MIN(rs.price_target), 2)                  AS low_price_target,
    -- Implied upside from consensus target
    ROUND((AVG(rs.price_target) - lp.close_price)
        / NULLIF(lp.close_price, 0) * 100, 1)      AS implied_upside_pct
FROM rating_scores   rs
JOIN companies       c  ON rs.company_id = c.company_id
JOIN latest_price    lp ON rs.company_id = lp.company_id
WHERE rs.rn = 1
GROUP BY c.ticker, c.company_name, lp.close_price
ORDER BY implied_upside_pct DESC;


-- ============================================================
-- QUERY 9: Index Composition & Weighted Return
-- ── Calculates index-weighted return contribution per stock
-- ============================================================
WITH stock_6m_returns AS (
    SELECT
        company_id,
        MAX(CASE WHEN price_date >= '2024-06-20' THEN close_price END)
                                                    AS end_price,
        MAX(CASE WHEN price_date <= '2024-01-05' THEN close_price END)
                                                    AS start_price
    FROM daily_prices
    GROUP BY company_id
)
SELECT
    mi.index_name,
    mi.index_symbol,
    c.ticker,
    c.company_name,
    s.sector_name,
    ROUND(ic.weight_pct, 2)                         AS index_weight_pct,
    ROUND(sr.start_price, 2)                        AS start_price,
    ROUND(sr.end_price,   2)                        AS end_price,
    ROUND((sr.end_price - sr.start_price)
        / NULLIF(sr.start_price, 0) * 100, 1)      AS return_ytd_pct,
    -- Weighted contribution to index return
    ROUND(
        ic.weight_pct / 100
        * (sr.end_price - sr.start_price)
        / NULLIF(sr.start_price, 0) * 100
    , 3)                                            AS weighted_contribution_pct
FROM index_constituents ic
JOIN market_indices     mi ON ic.index_id   = mi.index_id
JOIN companies          c  ON ic.company_id = c.company_id
JOIN sectors            s  ON c.sector_id   = s.sector_id
JOIN stock_6m_returns   sr ON ic.company_id = sr.company_id
WHERE ic.removed_date IS NULL
ORDER BY mi.index_symbol, weighted_contribution_pct DESC;


-- ============================================================
-- QUERY 10: Top Movers — Daily Volume Surge & Price Action
-- ── Identifies stocks with unusual volume (volume spike signal)
-- ============================================================
WITH volume_stats AS (
    SELECT
        company_id,
        price_date,
        close_price,
        volume,
        AVG(volume) OVER (
            PARTITION BY company_id
            ORDER BY price_date
            ROWS BETWEEN 20 PRECEDING AND 1 PRECEDING
        )                                           AS avg_volume_20d,
        LAG(close_price) OVER (
            PARTITION BY company_id ORDER BY price_date
        )                                           AS prev_close
    FROM daily_prices
)
SELECT
    c.ticker,
    c.company_name,
    s.sector_name,
    vs.price_date,
    ROUND(vs.close_price, 2)                        AS close_price,
    ROUND((vs.close_price - vs.prev_close)
        / NULLIF(vs.prev_close, 0) * 100, 2)       AS price_change_pct,
    vs.volume,
    ROUND(vs.avg_volume_20d, 0)                     AS avg_volume_20d,
    -- Volume ratio (>2.0 = unusual activity)
    ROUND(vs.volume / NULLIF(vs.avg_volume_20d, 0), 2)
                                                    AS volume_ratio,
    CASE
        WHEN vs.volume > vs.avg_volume_20d * 3
            AND vs.close_price > vs.prev_close      THEN 'High Vol Breakout'
        WHEN vs.volume > vs.avg_volume_20d * 3
            AND vs.close_price < vs.prev_close      THEN 'High Vol Breakdown'
        WHEN vs.volume > vs.avg_volume_20d * 2     THEN 'Elevated Volume'
        ELSE                                            'Normal'
    END                                             AS volume_signal
FROM volume_stats vs
JOIN companies    c ON vs.company_id = c.company_id
JOIN sectors      s ON c.sector_id   = s.sector_id
WHERE vs.avg_volume_20d IS NOT NULL
ORDER BY volume_ratio DESC
LIMIT 20;
