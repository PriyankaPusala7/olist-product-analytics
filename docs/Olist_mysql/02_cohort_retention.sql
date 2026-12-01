-- ============================================================
-- FILE: 02_cohort_retention.sql
-- ANALYSIS 2: Customer cohort retention
-- HYPOTHESIS: Most customers buy once and never return.
-- TABLES: orders, customers
-- UNIT: a person (customer_unique_id), NOT customer_id, which is new
--       on every order and would make everyone look like a one-time buyer
-- ============================================================
USE olist;

-- ── 2A: Monthly cohort table ──────────────────────────────────────────
-- Cohort = the month of a person's first purchase.
-- For each cohort: how many of those people bought again 1, 2, 3, 6 months later?
WITH valid_orders AS (
    SELECT c.customer_unique_id,
           o.order_purchase_timestamp
    FROM orders o
    JOIN customers c ON c.customer_id = o.customer_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
),
first_purchase AS (                       -- step 1: each person's cohort month
    SELECT customer_unique_id,
           CAST(DATE_FORMAT(MIN(order_purchase_timestamp), '%Y-%m-01') AS DATE) AS cohort_month
    FROM valid_orders
    GROUP BY customer_unique_id
),
activity AS (                             -- step 2: every month each person bought in
    SELECT DISTINCT customer_unique_id,
           CAST(DATE_FORMAT(order_purchase_timestamp, '%Y-%m-01') AS DATE) AS purchase_month
    FROM valid_orders
),
cohort_data AS (                          -- step 3: months since first purchase
    SELECT f.cohort_month,
           f.customer_unique_id,
           TIMESTAMPDIFF(MONTH, f.cohort_month, a.purchase_month) AS months_since_first
    FROM first_purchase f
    JOIN activity a ON a.customer_unique_id = f.customer_unique_id
)
SELECT
    DATE_FORMAT(cohort_month, '%Y-%m')                                              AS cohort,
    COUNT(DISTINCT CASE WHEN months_since_first = 0 THEN customer_unique_id END)    AS month_0,
    COUNT(DISTINCT CASE WHEN months_since_first = 1 THEN customer_unique_id END)    AS month_1,
    COUNT(DISTINCT CASE WHEN months_since_first = 2 THEN customer_unique_id END)    AS month_2,
    COUNT(DISTINCT CASE WHEN months_since_first = 3 THEN customer_unique_id END)    AS month_3,
    COUNT(DISTINCT CASE WHEN months_since_first = 6 THEN customer_unique_id END)    AS month_6,
    ROUND(100 * COUNT(DISTINCT CASE WHEN months_since_first = 1 THEN customer_unique_id END)
              / COUNT(DISTINCT CASE WHEN months_since_first = 0 THEN customer_unique_id END), 2)
                                                                                    AS month1_retention_pct
FROM cohort_data
GROUP BY cohort_month
HAVING month_0 >= 100                     -- drop tiny early cohorts (2016)
ORDER BY cohort_month;

-- ── 2B: How many orders does each person place? ───────────────────────
WITH orders_per_person AS (
    SELECT c.customer_unique_id,
           COUNT(DISTINCT o.order_id) AS total_orders
    FROM orders o
    JOIN customers c ON c.customer_id = o.customer_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY c.customer_unique_id
)
SELECT
    CASE
        WHEN total_orders = 1 THEN '1 order'
        WHEN total_orders = 2 THEN '2 orders'
        WHEN total_orders <= 5 THEN '3-5 orders'
        ELSE                        '6+ orders'
    END                                               AS buyer_type,
    COUNT(*)                                          AS customers,
    ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)  AS pct_of_customers  -- window fn: grand total on every row
FROM orders_per_person
GROUP BY buyer_type
ORDER BY buyer_type;

-- ── FINDINGS (verified on the full dataset) ───────────────────────────
-- 97% of people buy exactly once.
-- Month-1 retention is about 0.5% (roughly 0.2-0.7% across cohorts).
-- Example row: 2017-03 cohort had 2,571 first-time buyers; 13 bought again next month (0.51%).
-- Ignore zeros at the bottom-right: the data ends in Aug-Oct 2018, so late cohorts
-- haven't had time to come back (2018-08 shows 0.02% for that reason, not a real drop).
-- ── PM RECOMMENDATION ─────────────────────────────────────────────────
-- P0: Day-7 post-delivery re-engagement message, A/B tested.
-- KPI: Month-1 repeat rate (realistic target: 0.5% -> 2%).
