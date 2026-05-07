-- ============================================================
--  KIA DEALERSHIP SALES ANALYSIS
--  Author  : Sumit Kumar Mishra
--  GitHub  : sumitmishra10.github.io
--  Tools   : SQL (MySQL / PostgreSQL compatible)
--  Domain  : Automotive Sales | MIS Reporting | Data Analysis
--  Description:
--    End-to-end SQL analysis on dealership sales data covering
--    revenue trends, model performance, sales rep rankings,
--    insurance renewals, and RTO registration patterns.
-- ============================================================


-- ============================================================
-- TABLE STRUCTURE (for reference / setup)
-- ============================================================

CREATE TABLE sales (
    sale_id        INT PRIMARY KEY,
    sale_date      DATE,
    model_name     VARCHAR(50),
    variant        VARCHAR(50),
    sale_type      VARCHAR(20),   -- 'Booking' or 'Retail'
    revenue        DECIMAL(12,2),
    sales_rep      VARCHAR(50),
    region         VARCHAR(30),
    payment_mode   VARCHAR(20)    -- 'Cash', 'Loan', 'Exchange'
);

CREATE TABLE insurance (
    insurance_id   INT PRIMARY KEY,
    sale_id        INT,
    customer_name  VARCHAR(100),
    policy_number  VARCHAR(50),
    issue_date     DATE,
    expiry_date    DATE,
    premium_amount DECIMAL(10,2),
    renewed        BOOLEAN DEFAULT FALSE
);

CREATE TABLE rto_registrations (
    rto_id         INT PRIMARY KEY,
    sale_id        INT,
    reg_date       DATE,
    reg_number     VARCHAR(30),
    region         VARCHAR(30),
    status         VARCHAR(20)    -- 'Completed', 'Pending', 'In-Process'
);


-- ============================================================
-- SECTION 1: REVENUE ANALYSIS
-- ============================================================

-- 1.1 Total Revenue & Units Sold by Financial Year
SELECT
    CASE
        WHEN MONTH(sale_date) >= 4 THEN CONCAT('FY ', YEAR(sale_date), '-', YEAR(sale_date)+1)
        ELSE CONCAT('FY ', YEAR(sale_date)-1, '-', YEAR(sale_date))
    END                          AS financial_year,
    COUNT(*)                     AS total_units_sold,
    SUM(revenue)                 AS total_revenue,
    ROUND(AVG(revenue), 2)       AS avg_revenue_per_unit
FROM sales
WHERE sale_type = 'Retail'
GROUP BY financial_year
ORDER BY financial_year;


-- 1.2 Month-wise Revenue Trend (YoY Comparison)
SELECT
    MONTH(sale_date)             AS month_number,
    MONTHNAME(sale_date)         AS month_name,
    YEAR(sale_date)              AS year,
    COUNT(*)                     AS units_sold,
    SUM(revenue)                 AS monthly_revenue
FROM sales
WHERE sale_type = 'Retail'
GROUP BY YEAR(sale_date), MONTH(sale_date)
ORDER BY YEAR(sale_date), MONTH(sale_date);


-- 1.3 Revenue Growth % — FY 2024-25 vs FY 2023-24
SELECT
    fy.financial_year,
    fy.total_revenue,
    LAG(fy.total_revenue) OVER (ORDER BY fy.financial_year) AS prev_year_revenue,
    ROUND(
        (fy.total_revenue - LAG(fy.total_revenue) OVER (ORDER BY fy.financial_year))
        / LAG(fy.total_revenue) OVER (ORDER BY fy.financial_year) * 100, 2
    )                            AS yoy_growth_pct
FROM (
    SELECT
        CASE
            WHEN MONTH(sale_date) >= 4 THEN CONCAT('FY ', YEAR(sale_date), '-', YEAR(sale_date)+1)
            ELSE CONCAT('FY ', YEAR(sale_date)-1, '-', YEAR(sale_date))
        END  AS financial_year,
        SUM(revenue) AS total_revenue
    FROM sales
    WHERE sale_type = 'Retail'
    GROUP BY financial_year
) fy;


-- ============================================================
-- SECTION 2: MODEL-WISE PERFORMANCE
-- ============================================================

-- 2.1 Model-wise Sales Volume & Revenue Share
SELECT
    model_name,
    COUNT(*)                                             AS units_sold,
    SUM(revenue)                                         AS total_revenue,
    ROUND(SUM(revenue) / SUM(SUM(revenue)) OVER () * 100, 2) AS revenue_share_pct,
    RANK() OVER (ORDER BY SUM(revenue) DESC)             AS revenue_rank
FROM sales
WHERE sale_type = 'Retail'
GROUP BY model_name
ORDER BY revenue_rank;


-- 2.2 Top 3 Best-Selling Models Each Year
SELECT *
FROM (
    SELECT
        YEAR(s.sale_date)                                   AS year,
        s.model_name,
        COUNT(*)                                            AS units_sold,
        SUM(s.revenue)                                      AS total_revenue,
        RANK() OVER (
            PARTITION BY YEAR(s.sale_date)
            ORDER BY COUNT(*) DESC
        )                                                   AS rank_in_year
    FROM sales s
    WHERE s.sale_type = 'Retail'
    GROUP BY YEAR(s.sale_date), s.model_name
) ranked
WHERE rank_in_year <= 3
ORDER BY year, rank_in_year;


-- 2.3 Booking-to-Retail Conversion Rate by Model
SELECT
    model_name,
    SUM(CASE WHEN sale_type = 'Booking' THEN 1 ELSE 0 END)  AS total_bookings,
    SUM(CASE WHEN sale_type = 'Retail'  THEN 1 ELSE 0 END)  AS total_retails,
    ROUND(
        SUM(CASE WHEN sale_type = 'Retail' THEN 1 ELSE 0 END) * 100.0
        / NULLIF(SUM(CASE WHEN sale_type = 'Booking' THEN 1 ELSE 0 END), 0), 2
    )                                                        AS conversion_rate_pct
FROM sales
GROUP BY model_name
ORDER BY conversion_rate_pct DESC;


-- ============================================================
-- SECTION 3: SALES REP PERFORMANCE (KEC RANKING)
-- ============================================================

-- 3.1 Sales Rep Leaderboard — Units & Revenue
SELECT
    sales_rep,
    COUNT(*)                                              AS units_sold,
    SUM(revenue)                                          AS total_revenue,
    ROUND(AVG(revenue), 2)                                AS avg_deal_value,
    RANK() OVER (ORDER BY COUNT(*) DESC)                  AS rank_by_units,
    RANK() OVER (ORDER BY SUM(revenue) DESC)              AS rank_by_revenue
FROM sales
WHERE sale_type = 'Retail'
GROUP BY sales_rep
ORDER BY rank_by_units;


-- 3.2 Monthly Sales Rep Performance (Running Total)
SELECT
    sales_rep,
    MONTHNAME(sale_date)                                  AS month,
    COUNT(*)                                              AS monthly_units,
    SUM(COUNT(*)) OVER (
        PARTITION BY sales_rep
        ORDER BY MONTH(sale_date)
    )                                                     AS running_total_units
FROM sales
WHERE sale_type = 'Retail'
  AND YEAR(sale_date) = 2025
GROUP BY sales_rep, MONTH(sale_date), MONTHNAME(sale_date)
ORDER BY sales_rep, MONTH(sale_date);


-- 3.3 Identify Underperforming Reps (Below Average Units)
SELECT
    sales_rep,
    COUNT(*)                             AS units_sold,
    ROUND(AVG(COUNT(*)) OVER (), 2)      AS company_avg_units,
    COUNT(*) - AVG(COUNT(*)) OVER ()     AS gap_from_avg
FROM sales
WHERE sale_type = 'Retail'
  AND YEAR(sale_date) = 2025
GROUP BY sales_rep
HAVING COUNT(*) < AVG(COUNT(*)) OVER ()
ORDER BY units_sold;


-- ============================================================
-- SECTION 4: INSURANCE RENEWAL ANALYSIS
-- ============================================================

-- 4.1 Insurance Renewal Rate by Month
SELECT
    MONTHNAME(expiry_date)               AS expiry_month,
    COUNT(*)                             AS total_policies,
    SUM(CASE WHEN renewed = TRUE THEN 1 ELSE 0 END)  AS renewed_count,
    ROUND(
        SUM(CASE WHEN renewed = TRUE THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2
    )                                    AS renewal_rate_pct
FROM insurance
GROUP BY MONTH(expiry_date), MONTHNAME(expiry_date)
ORDER BY MONTH(expiry_date);


-- 4.2 Policies Expiring in Next 30 Days (Renewal Alert)
SELECT
    i.customer_name,
    i.policy_number,
    i.expiry_date,
    DATEDIFF(i.expiry_date, CURDATE())   AS days_to_expiry,
    i.premium_amount,
    s.model_name,
    s.sales_rep
FROM insurance i
JOIN sales s ON i.sale_id = s.sale_id
WHERE i.renewed = FALSE
  AND i.expiry_date BETWEEN CURDATE() AND DATE_ADD(CURDATE(), INTERVAL 30 DAY)
ORDER BY i.expiry_date ASC;


-- 4.3 Total Premium Revenue from Renewals
SELECT
    YEAR(expiry_date)                    AS year,
    SUM(CASE WHEN renewed = TRUE  THEN premium_amount ELSE 0 END) AS renewed_premium,
    SUM(CASE WHEN renewed = FALSE THEN premium_amount ELSE 0 END) AS lapsed_premium,
    ROUND(
        SUM(CASE WHEN renewed = TRUE THEN premium_amount ELSE 0 END) * 100.0
        / SUM(premium_amount), 2
    )                                    AS renewal_premium_rate_pct
FROM insurance
GROUP BY YEAR(expiry_date)
ORDER BY year;


-- ============================================================
-- SECTION 5: RTO & REGION-WISE ANALYSIS
-- ============================================================

-- 5.1 Region-wise Sales Distribution
SELECT
    region,
    COUNT(*)                             AS units_sold,
    SUM(revenue)                         AS total_revenue,
    ROUND(AVG(revenue), 2)               AS avg_revenue,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS sales_share_pct
FROM sales
WHERE sale_type = 'Retail'
GROUP BY region
ORDER BY units_sold DESC;


-- 5.2 RTO Pending Registrations (Compliance Tracker)
SELECT
    r.region,
    COUNT(*)                             AS total_registrations,
    SUM(CASE WHEN r.status = 'Completed'  THEN 1 ELSE 0 END) AS completed,
    SUM(CASE WHEN r.status = 'Pending'    THEN 1 ELSE 0 END) AS pending,
    SUM(CASE WHEN r.status = 'In-Process' THEN 1 ELSE 0 END) AS in_process,
    ROUND(
        SUM(CASE WHEN r.status = 'Completed' THEN 1 ELSE 0 END) * 100.0 / COUNT(*), 2
    )                                    AS completion_rate_pct
FROM rto_registrations r
GROUP BY r.region
ORDER BY pending DESC;


-- 5.3 Average RTO Processing Time (Days)
SELECT
    region,
    ROUND(AVG(DATEDIFF(reg_date,
        (SELECT sale_date FROM sales s WHERE s.sale_id = r.sale_id)
    )), 1)                               AS avg_processing_days,
    MIN(DATEDIFF(reg_date,
        (SELECT sale_date FROM sales s WHERE s.sale_id = r.sale_id)
    ))                                   AS fastest_days,
    MAX(DATEDIFF(reg_date,
        (SELECT sale_date FROM sales s WHERE s.sale_id = r.sale_id)
    ))                                   AS slowest_days
FROM rto_registrations r
WHERE status = 'Completed'
GROUP BY region
ORDER BY avg_processing_days;


-- ============================================================
-- SECTION 6: SEASONAL & TREND ANALYSIS
-- ============================================================

-- 6.1 Quarter-wise Sales Trend
SELECT
    YEAR(sale_date)                      AS year,
    QUARTER(sale_date)                   AS quarter,
    CONCAT('Q', QUARTER(sale_date), ' FY', YEAR(sale_date)) AS quarter_label,
    COUNT(*)                             AS units_sold,
    SUM(revenue)                         AS quarterly_revenue
FROM sales
WHERE sale_type = 'Retail'
GROUP BY YEAR(sale_date), QUARTER(sale_date)
ORDER BY YEAR(sale_date), QUARTER(sale_date);


-- 6.2 Peak Sales Month Identification
SELECT
    MONTHNAME(sale_date)                 AS month,
    COUNT(*)                             AS units_sold,
    SUM(revenue)                         AS revenue,
    RANK() OVER (ORDER BY COUNT(*) DESC) AS peak_rank
FROM sales
WHERE sale_type = 'Retail'
GROUP BY MONTH(sale_date), MONTHNAME(sale_date)
ORDER BY peak_rank;


-- 6.3 Payment Mode Analysis — Cash vs Loan vs Exchange
SELECT
    payment_mode,
    COUNT(*)                             AS transactions,
    SUM(revenue)                         AS total_revenue,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS share_pct
FROM sales
WHERE sale_type = 'Retail'
GROUP BY payment_mode
ORDER BY transactions DESC;


-- ============================================================
-- END OF ANALYSIS
-- Contact : sumitmishra1360@gmail.com
-- Portfolio: sumitmishra10.github.io
-- ============================================================
