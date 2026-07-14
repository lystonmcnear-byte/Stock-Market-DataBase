-- ============================================================
-- STOCK MARKET DATABASE — Normalized Relational Schema
-- ============================================================
-- Architecture: 3NF normalized schema optimized for
-- time-series price queries and fundamental analysis
-- Tables: companies, sectors, daily_prices, dividends,
--         earnings, market_indices, index_constituents,
--         analyst_ratings
-- ============================================================

DROP TABLE IF EXISTS analyst_ratings;
DROP TABLE IF EXISTS index_constituents;
DROP TABLE IF EXISTS earnings;
DROP TABLE IF EXISTS dividends;
DROP TABLE IF EXISTS daily_prices;
DROP TABLE IF EXISTS companies;
DROP TABLE IF EXISTS market_indices;
DROP TABLE IF EXISTS sectors;

-- ============================================================
-- REFERENCE TABLES
-- ============================================================

CREATE TABLE sectors (
    sector_id    INTEGER PRIMARY KEY,
    sector_name  VARCHAR(50)  NOT NULL UNIQUE,
    sector_code  VARCHAR(10)  NOT NULL UNIQUE,
    description  TEXT
);

CREATE TABLE market_indices (
    index_id      INTEGER PRIMARY KEY,
    index_symbol  VARCHAR(10)  NOT NULL UNIQUE,
    index_name    VARCHAR(100) NOT NULL,
    description   TEXT,
    launched_date DATE
);

-- ============================================================
-- CORE TABLES
-- ============================================================

CREATE TABLE companies (
    company_id         INTEGER PRIMARY KEY,
    ticker             VARCHAR(10)  NOT NULL UNIQUE,
    company_name       VARCHAR(100) NOT NULL,
    sector_id          INTEGER REFERENCES sectors(sector_id),
    industry           VARCHAR(100),
    exchange           VARCHAR(10),          -- 'NYSE', 'NASDAQ'
    country            VARCHAR(30) DEFAULT 'USA',
    ipo_date           DATE,
    market_cap         DECIMAL(18,2),        -- USD
    shares_outstanding BIGINT,
    employees          INTEGER,
    is_active          BOOLEAN DEFAULT TRUE
);

CREATE TABLE daily_prices (
    price_id    BIGINT  PRIMARY KEY,
    company_id  INTEGER NOT NULL REFERENCES companies(company_id),
    price_date  DATE    NOT NULL,
    open_price  DECIMAL(12,4) NOT NULL,
    high_price  DECIMAL(12,4) NOT NULL,
    low_price   DECIMAL(12,4) NOT NULL,
    close_price DECIMAL(12,4) NOT NULL,
    adj_close   DECIMAL(12,4) NOT NULL,  -- split/dividend adjusted
    volume      BIGINT,
    UNIQUE(company_id, price_date)
);

CREATE TABLE dividends (
    dividend_id     INTEGER PRIMARY KEY,
    company_id      INTEGER NOT NULL REFERENCES companies(company_id),
    ex_date         DATE    NOT NULL,
    pay_date        DATE,
    dividend_amount DECIMAL(8,4) NOT NULL,
    dividend_type   VARCHAR(20) DEFAULT 'Regular',
    frequency       VARCHAR(20)              -- 'Quarterly', 'Annual', 'Monthly'
);

CREATE TABLE earnings (
    earnings_id      INTEGER PRIMARY KEY,
    company_id       INTEGER NOT NULL REFERENCES companies(company_id),
    report_date      DATE    NOT NULL,
    fiscal_quarter   VARCHAR(6)  NOT NULL,   -- 'Q1','Q2','Q3','Q4'
    fiscal_year      INTEGER     NOT NULL,
    revenue          DECIMAL(18,2),          -- thousands USD
    gross_profit     DECIMAL(18,2),
    operating_income DECIMAL(18,2),
    net_income       DECIMAL(18,2),
    eps_actual       DECIMAL(8,4),
    eps_estimate     DECIMAL(8,4),
    total_assets     DECIMAL(18,2),
    total_debt       DECIMAL(18,2),
    cash             DECIMAL(18,2),
    free_cash_flow   DECIMAL(18,2),
    UNIQUE(company_id, fiscal_quarter, fiscal_year)
);

CREATE TABLE index_constituents (
    constituent_id INTEGER PRIMARY KEY,
    index_id       INTEGER NOT NULL REFERENCES market_indices(index_id),
    company_id     INTEGER NOT NULL REFERENCES companies(company_id),
    weight_pct     DECIMAL(6,4),
    added_date     DATE,
    removed_date   DATE,
    UNIQUE(index_id, company_id)
);

CREATE TABLE analyst_ratings (
    rating_id         INTEGER PRIMARY KEY,
    company_id        INTEGER NOT NULL REFERENCES companies(company_id),
    rating_date       DATE    NOT NULL,
    firm_name         VARCHAR(100),
    analyst_name      VARCHAR(100),
    rating            VARCHAR(20),           -- 'Buy','Hold','Sell','Strong Buy'
    price_target      DECIMAL(10,2),
    prev_rating       VARCHAR(20),
    prev_price_target DECIMAL(10,2),
    action            VARCHAR(20)            -- 'Initiated','Upgraded','Downgraded','Reiterated'
);

-- ============================================================
-- INDEXES
-- ============================================================
CREATE INDEX idx_prices_company_date  ON daily_prices(company_id, price_date DESC);
CREATE INDEX idx_prices_date          ON daily_prices(price_date);
CREATE INDEX idx_dividends_company    ON dividends(company_id, ex_date DESC);
CREATE INDEX idx_earnings_company     ON earnings(company_id, fiscal_year DESC);
CREATE INDEX idx_ratings_company_date ON analyst_ratings(company_id, rating_date DESC);
CREATE INDEX idx_companies_sector     ON companies(sector_id);
