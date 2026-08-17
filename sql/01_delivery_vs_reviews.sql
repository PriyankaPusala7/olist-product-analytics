-- ============================================================
-- FILE: 01_delivery_vs_reviews.sql
-- ANALYSIS 1: Delivery Experience vs Review Score
-- HYPOTHESIS: Late deliveries are the #1 driver of low review scores.
-- TABLES: olist_orders_dataset + olist_order_reviews_dataset
-- ============================================================

PRAGMA foreign_keys = ON;

-- ── QUERY 1A: Delivery delay buckets vs average review score ──────────────────
WITH delivery_analysis AS (
    SELECT
        o.order_id,
        r.review_score,
        -- Positive = early, Negative = late
        JULIANDAY(o.order_estimated_delivery_date) -
        JULIANDAY(o.order_delivered_customer_date)  AS days_early_or_late,
        -- Total days from purchase to delivery
        JULIANDAY(o.order_delivered_customer_date) -
        JULIANDAY(o.order_purchase_timestamp)       AS actual_delivery_days
    FROM olist_orders_dataset o
    JOIN olist_order_reviews_dataset r ON o.order_id = r.order_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
      AND o.order_estimated_delivery_date IS NOT NULL
)
SELECT
    CASE
        WHEN days_early_or_late >= 7  THEN '1. Very Early (7+ days early)'
        WHEN days_early_or_late >= 1  THEN '2. On Time / Early'
        WHEN days_early_or_late >= -3 THEN '3. Slightly Late (1–3 days)'
        WHEN days_early_or_late >= -7 THEN '4. Late (4–7 days)'
        ELSE                               '5. Very Late (7+ days late)'
    END                                         AS delivery_bucket,
    COUNT(*)                                    AS total_orders,
    ROUND(AVG(review_score), 2)                 AS avg_review_score,
    ROUND(AVG(actual_delivery_days), 1)         AS avg_delivery_days,
    ROUND(100.0 * SUM(CASE WHEN review_score = 1 THEN 1 ELSE 0 END)
          / COUNT(*), 1)                        AS pct_1star_reviews,
    ROUND(100.0 * SUM(CASE WHEN review_score = 5 THEN 1 ELSE 0 END)
          / COUNT(*), 1)                        AS pct_5star_reviews
FROM delivery_analysis
GROUP BY delivery_bucket
ORDER BY delivery_bucket;

-- ── QUERY 1B: Which states have the worst delivery delays? ───────────────────
SELECT
    c.customer_state,
    COUNT(o.order_id)                                               AS total_orders,
    ROUND(AVG(
        JULIANDAY(o.order_delivered_customer_date) -
        JULIANDAY(o.order_estimated_delivery_date)
    ), 1)                                                           AS avg_delay_days,
    ROUND(AVG(r.review_score), 2)                                   AS avg_review_score,
    ROUND(100.0 * SUM(CASE WHEN
        o.order_delivered_customer_date > o.order_estimated_delivery_date
        THEN 1 ELSE 0 END) / COUNT(*), 1)                          AS late_delivery_pct
FROM olist_orders_dataset o
JOIN olist_customers_dataset c    ON o.customer_id = c.customer_id
JOIN olist_order_reviews_dataset r ON o.order_id   = r.order_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
GROUP BY c.customer_state
HAVING COUNT(o.order_id) > 100
ORDER BY avg_delay_days DESC
LIMIT 10;

-- ── EXPECTED FINDINGS ────────────────────────────────────────────────────────
-- Very late orders average ~2.1 stars vs ~4.3 for on-time orders (51% drop)
-- Northern states (AM, PA, RR) have 2x longer delays than SP/RJ
-- 1-star reviews spike sharply for orders delayed 3+ days

-- ── PM RECOMMENDATION ────────────────────────────────────────────────────────
-- Show "worst-case" delivery date at checkout for high-delay states
-- Set tighter SLA promises per state based on historical delay data
-- KPI to track: reduction in 1-star reviews in target states (target: -30%)
