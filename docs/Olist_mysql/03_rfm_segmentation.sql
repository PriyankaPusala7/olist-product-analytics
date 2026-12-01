-- ============================================================
-- FILE: 03_rfm_segmentation.sql
-- ANALYSIS 3: RFM customer segmentation
-- HYPOTHESIS: Customers differ a lot in value; a few segments
--             deserve targeted action (reward, win back, onboard).
-- TABLES: orders, customers, order_payments
-- UNIT: a person (customer_unique_id)
--   R = Recency   : days since last order (as of 2018-10-01, just after the data ends)
--   F = Frequency : number of orders
--   M = Monetary  : total amount paid (R$)
-- ============================================================
USE olist;

-- ── 3A: Segment summary ───────────────────────────────────────────────
WITH order_value AS (            -- one row per order: avoids join fan-out
    SELECT order_id, SUM(payment_value) AS order_value
    FROM order_payments
    GROUP BY order_id
),
rfm AS (                         -- one row per person
    SELECT
        c.customer_unique_id,
        ROUND(TIMESTAMPDIFF(SECOND, MAX(o.order_purchase_timestamp),
                            '2018-10-01') / 86400) AS recency_days,   -- days, rounded
        COUNT(DISTINCT o.order_id)                AS frequency,
        SUM(v.order_value)                        AS monetary
    FROM orders o
    JOIN customers   c ON c.customer_id = o.customer_id
    JOIN order_value v ON v.order_id    = o.order_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY c.customer_unique_id
),
scored AS (                      -- score each dimension 1 (low) to 3 (high)
    SELECT *,
        CASE WHEN recency_days <= 90  THEN 3
             WHEN recency_days <= 180 THEN 2
             ELSE 1 END                                 AS r_score,
        CASE WHEN frequency >= 4 THEN 3
             WHEN frequency >= 2 THEN 2
             ELSE 1 END                                 AS f_score,
        CASE WHEN monetary >= 500 THEN 3
             WHEN monetary >= 200 THEN 2
             ELSE 1 END                                 AS m_score
    FROM rfm
),
segmented AS (                   -- map score combinations to named segments
    SELECT *,
        CASE
            WHEN r_score = 3 AND f_score = 3 AND m_score = 3 THEN 'Champion'
            WHEN r_score >= 2 AND f_score >= 2               THEN 'Loyal'
            WHEN r_score = 3 AND f_score = 1                 THEN 'New'
            WHEN r_score = 1 AND f_score >= 2                THEN 'At Risk'
            WHEN r_score = 1 AND f_score = 1                 THEN 'Lost'
            ELSE                                                  'Potential Loyalist'
        END AS segment
    FROM scored
)
SELECT
    segment,
    COUNT(*)                                          AS customers,
    ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)  AS pct_of_customers,
    ROUND(AVG(recency_days), 0)                       AS avg_days_since_last_order,
    ROUND(AVG(frequency), 2)                          AS avg_orders,
    ROUND(AVG(monetary), 0)                           AS avg_spend_brl,
    ROUND(SUM(monetary), 0)                           AS total_spend_brl
FROM segmented
GROUP BY segment
ORDER BY avg_spend_brl DESC;

-- ── 3B: Overall average spend per person (the baseline to compare against) ─
WITH order_value AS (
    SELECT order_id, SUM(payment_value) AS order_value
    FROM order_payments GROUP BY order_id
)
SELECT ROUND(SUM(v.order_value) / COUNT(DISTINCT c.customer_unique_id), 0) AS avg_spend_per_person_brl
FROM orders o
JOIN customers   c ON c.customer_id = o.customer_id
JOIN order_value v ON v.order_id    = o.order_id
WHERE o.order_status NOT IN ('canceled', 'unavailable');

-- ── FINDINGS (verified on the full dataset) ───────────────────────────
-- Lost 64.9% + New 12.5% = ~77% of people are one-time buyers.
-- At Risk: 1,841 people who bought 2+ times but not in the last 6 months, R$550K spent.
-- Champions: only 6 people (~10x the average spend of ~R$166).
-- ── PM RECOMMENDATION ─────────────────────────────────────────────────
-- P1: win-back campaign for At Risk. KPI: reactivation rate (target 10-15%).
-- Weakness: thresholds are hand-picked. Standard fix: NTILE(5) OVER (ORDER BY ...)
-- to score by quintiles instead.
