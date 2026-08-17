-- ============================================================
-- FILE: 03_rfm_segmentation.sql
-- ANALYSIS 3: RFM Customer Segmentation
-- HYPOTHESIS: A small % of customers drive most revenue.
--             Identifying them enables targeted loyalty programs.
-- TABLES: orders + customers + order_payments
-- ============================================================

PRAGMA foreign_keys = ON;

-- ── QUERY 3A: Calculate RFM scores per customer ───────────────────────────────
WITH customer_orders AS (
    SELECT
        c.customer_unique_id,
        COUNT(DISTINCT o.order_id)                 AS frequency,
        ROUND(SUM(p.payment_value), 2)             AS monetary,
        MAX(DATE(o.order_purchase_timestamp))      AS last_order_date,
        ROUND(JULIANDAY('2018-10-01') -
              JULIANDAY(MAX(o.order_purchase_timestamp)), 0) AS recency_days
    FROM olist_orders_dataset o
    JOIN olist_customers_dataset c       ON o.customer_id = c.customer_id
    JOIN olist_order_payments_dataset p  ON o.order_id    = p.order_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY c.customer_unique_id
),
rfm_scored AS (
    SELECT *,
        -- Recency score: 3 = bought recently, 1 = bought long ago
        CASE
            WHEN recency_days <= 90  THEN 3
            WHEN recency_days <= 180 THEN 2
            ELSE 1
        END AS r_score,
        -- Frequency score: 3 = many orders, 1 = one order
        CASE
            WHEN frequency >= 4 THEN 3
            WHEN frequency >= 2 THEN 2
            ELSE 1
        END AS f_score,
        -- Monetary score: 3 = high spender, 1 = low spender
        CASE
            WHEN monetary >= 500 THEN 3
            WHEN monetary >= 200 THEN 2
            ELSE 1
        END AS m_score
    FROM customer_orders
)
SELECT
    CASE
        WHEN r_score = 3 AND f_score = 3 AND m_score = 3 THEN 'Champion'
        WHEN r_score >= 2 AND f_score >= 2               THEN 'Loyal Customer'
        WHEN r_score = 3 AND f_score = 1                 THEN 'New Customer'
        WHEN r_score = 1 AND f_score >= 2                THEN 'At Risk'
        WHEN r_score = 1 AND f_score = 1                 THEN 'Lost'
        ELSE                                                  'Potential Loyalist'
    END                                     AS customer_segment,
    COUNT(*)                                AS customer_count,
    ROUND(100.0 * COUNT(*) /
        SUM(COUNT(*)) OVER (), 1)           AS pct_of_customers,
    ROUND(AVG(monetary), 0)                 AS avg_spend_brl,
    ROUND(AVG(frequency), 1)               AS avg_orders,
    ROUND(AVG(recency_days), 0)            AS avg_days_since_last_order,
    ROUND(SUM(monetary), 0)                AS total_revenue_brl
FROM rfm_scored
GROUP BY customer_segment
ORDER BY avg_spend_brl DESC;

-- ── EXPECTED FINDINGS ────────────────────────────────────────────────────────
-- 70–80% of customers fall into "Lost" or "New" (single purchase only)
-- Champions are <1% but contribute 5x the average spend
-- "At Risk" segment = quick-win reactivation opportunity

-- ── PM RECOMMENDATION ────────────────────────────────────────────────────────
-- Champions → early access to new categories + exclusive seller deals
-- At Risk   → "we miss you" reactivation email with personalised discount
-- New       → onboarding flow showing top-rated sellers in their category
-- KPI: reactivation rate for At Risk segment (target: 10–15% return)
