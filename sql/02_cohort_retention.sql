-- ============================================================
-- FILE: 02_cohort_retention.sql
-- ANALYSIS 2: Customer Cohort Retention
-- HYPOTHESIS: Most customers are one-time buyers — Olist has a loyalty problem.
-- TABLES: olist_orders_dataset + olist_customers_dataset
-- ============================================================

PRAGMA foreign_keys = ON;

-- ── QUERY 2A: Monthly cohort retention table ──────────────────────────────────
WITH first_purchase AS (
    -- Assign each customer to their first-purchase month (cohort)
    SELECT
        c.customer_unique_id,
        STRFTIME('%Y-%m', MIN(o.order_purchase_timestamp)) AS cohort_month
    FROM olist_orders_dataset o
    JOIN olist_customers_dataset c ON o.customer_id = c.customer_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY c.customer_unique_id
),
all_purchases AS (
    -- All purchase months per customer
    SELECT
        c.customer_unique_id,
        STRFTIME('%Y-%m', o.order_purchase_timestamp) AS purchase_month
    FROM olist_orders_dataset o
    JOIN olist_customers_dataset c ON o.customer_id = c.customer_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
),
cohort_data AS (
    -- Calculate months since first purchase for each activity
    SELECT
        fp.cohort_month,
        fp.customer_unique_id,
        CAST(
            (STRFTIME('%Y', ap.purchase_month) - STRFTIME('%Y', fp.cohort_month)) * 12 +
            (STRFTIME('%m', ap.purchase_month) - STRFTIME('%m', fp.cohort_month))
        AS INTEGER) AS months_since_first
    FROM first_purchase fp
    JOIN all_purchases ap ON fp.customer_unique_id = ap.customer_unique_id
)
SELECT
    cohort_month,
    COUNT(DISTINCT CASE WHEN months_since_first = 0 THEN customer_unique_id END) AS month_0,
    COUNT(DISTINCT CASE WHEN months_since_first = 1 THEN customer_unique_id END) AS month_1,
    COUNT(DISTINCT CASE WHEN months_since_first = 2 THEN customer_unique_id END) AS month_2,
    COUNT(DISTINCT CASE WHEN months_since_first = 3 THEN customer_unique_id END) AS month_3,
    COUNT(DISTINCT CASE WHEN months_since_first = 6 THEN customer_unique_id END) AS month_6,
    ROUND(100.0 *
        COUNT(DISTINCT CASE WHEN months_since_first = 1 THEN customer_unique_id END) /
        NULLIF(COUNT(DISTINCT CASE WHEN months_since_first = 0 THEN customer_unique_id END), 0)
    , 1)                                                                          AS month1_retention_pct
FROM cohort_data
GROUP BY cohort_month
ORDER BY cohort_month;

-- ── QUERY 2B: Overall repeat purchase rate ────────────────────────────────────
WITH customer_order_counts AS (
    SELECT
        c.customer_unique_id,
        COUNT(DISTINCT o.order_id) AS total_orders
    FROM olist_orders_dataset o
    JOIN olist_customers_dataset c ON o.customer_id = c.customer_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY c.customer_unique_id
)
SELECT
    CASE
        WHEN total_orders = 1 THEN 'One-time buyer'
        WHEN total_orders = 2 THEN '2 orders'
        WHEN total_orders <= 5 THEN '3–5 orders'
        ELSE                        '6+ orders'
    END                                     AS buyer_type,
    COUNT(*)                                AS customer_count,
    ROUND(100.0 * COUNT(*) /
        SUM(COUNT(*)) OVER (), 1)           AS pct_of_total
FROM customer_order_counts
GROUP BY buyer_type
ORDER BY customer_count DESC;

-- ── EXPECTED FINDINGS ────────────────────────────────────────────────────────
-- Month-1 retention likely < 5% across all cohorts
-- 90%+ customers are one-time buyers
-- Retention doesn't improve beyond month 2 — no re-engagement mechanism exists

-- ── PM RECOMMENDATION ────────────────────────────────────────────────────────
-- Trigger personalised re-engagement email Day 7 post-delivery
-- Include "customers like you also bought..." + 10% returning-customer coupon
-- KPI to track: Month-1 retention rate (target: +5–8 percentage points)
