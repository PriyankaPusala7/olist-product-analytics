-- ============================================================
-- FILE: 01_delivery_vs_reviews.sql
-- ANALYSIS 1: Delivery experience vs review score
-- HYPOTHESIS: Late delivery (missing the promised date) is the
--             main driver of low review scores.
-- TABLES: orders, order_reviews, customers
-- UNIT: one delivered order with its review
-- ============================================================
USE olist;

-- ── 1A: Lateness buckets vs stars ─────────────────────────────────────
-- days_late = delivered date - promised date, in calendar days.
-- Promised dates are stored at midnight, so DATEDIFF (which compares dates
-- only) is right: delivered any time on the promised day = 0 = on time.
WITH delivered AS (
    SELECT
        o.order_id,
        r.review_score,
        DATEDIFF(o.order_delivered_customer_date,
                 o.order_estimated_delivery_date)              AS days_late,
        TIMESTAMPDIFF(SECOND, o.order_purchase_timestamp,
                      o.order_delivered_customer_date) / 86400 AS delivery_days
    FROM orders o
    JOIN order_reviews r ON r.order_id = o.order_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
      AND o.order_estimated_delivery_date IS NOT NULL
)
SELECT
    CASE
        WHEN days_late <= 0 THEN '1. On time or early'
        WHEN days_late <= 3 THEN '2. 1-3 days late'
        WHEN days_late <= 7 THEN '3. 4-7 days late'
        ELSE                     '4. More than 7 days late'
    END                                        AS delivery_bucket,
    COUNT(*)                                   AS reviewed_orders,
    ROUND(AVG(review_score), 2)                AS avg_stars,
    ROUND(100 * AVG(review_score = 1), 1)      AS pct_1_star,   -- (x = 1) is 1 or 0
    ROUND(100 * AVG(review_score = 5), 1)      AS pct_5_star,
    ROUND(AVG(delivery_days), 1)               AS avg_delivery_days
FROM delivered
GROUP BY delivery_bucket
ORDER BY delivery_bucket;

-- ── 1B: Which states miss the promised date most often? ───────────────
-- Unit here is the order (no review join), so nothing is double counted.
SELECT
    c.customer_state,
    COUNT(*)                                                   AS delivered_orders,
    ROUND(100 * AVG(DATEDIFF(o.order_delivered_customer_date,
                             o.order_estimated_delivery_date) > 0), 1) AS pct_late,
    ROUND(AVG(TIMESTAMPDIFF(SECOND, o.order_purchase_timestamp,
                            o.order_delivered_customer_date)) / 86400, 1) AS avg_delivery_days
FROM orders o
JOIN customers c ON c.customer_id = o.customer_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
GROUP BY c.customer_state
HAVING COUNT(*) >= 100              -- ignore states too small to compare
ORDER BY pct_late DESC
LIMIT 10;

-- ── FINDINGS (verified on the full dataset) ───────────────────────────
-- Stars fall at every step of lateness: 4.28 on time -> 3.28 -> 2.09 -> 1.69.
-- 1-star share rises from about 7% (on time) to about 70% (7+ days late).
-- Late share is highest in AL (~21%) and MA (~17%), vs SP ~4.5%.
-- ── PM RECOMMENDATION ─────────────────────────────────────────────────
-- P0: show a realistic delivery date at checkout in high-delay states.
-- KPI: 1-star review rate in those states (target: -30%).
