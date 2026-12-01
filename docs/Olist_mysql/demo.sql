-- ============================================================
-- FILE: demo.sql   (the 5-minute live interview walkthrough)
-- Click inside a query and press Ctrl+Enter (Mac: Cmd+Enter) to run
-- just that one. Run them in order: each answers the question the
-- previous one raises. Read the "Say:" line, point at the cell named.
-- ============================================================
USE olist;

-- ── DEMO 1: What data is this? ────────────────────────────────────────
-- Say: "Real marketplace data: ~100K orders over two years, 9 linked tables."
SELECT
    COUNT(*)                                  AS orders,
    COUNT(DISTINCT c.customer_unique_id)      AS unique_customers,
    (SELECT COUNT(*) FROM sellers)            AS sellers,
    DATE(MIN(o.order_purchase_timestamp))     AS first_order,
    DATE(MAX(o.order_purchase_timestamp))     AS last_order
FROM orders o
JOIN customers c ON c.customer_id = o.customer_id;

-- ── DEMO 2: Does late delivery hurt ratings? ──────────────────────────
-- Point at: 4.28 stars on time -> 1.69 when 7+ days late; 1-star 7% -> 70%.
-- Say: "Ratings collapse once we miss the promised date."
WITH d AS (
    SELECT r.review_score,
           DATEDIFF(o.order_delivered_customer_date, o.order_estimated_delivery_date) AS days_late
    FROM orders o
    JOIN order_reviews r ON r.order_id = o.order_id
    WHERE o.order_status = 'delivered'
      AND o.order_delivered_customer_date IS NOT NULL
)
SELECT CASE WHEN days_late <= 0 THEN '1. On time or early'
            WHEN days_late <= 3 THEN '2. 1-3 days late'
            WHEN days_late <= 7 THEN '3. 4-7 days late'
            ELSE                     '4. More than 7 days late' END AS delivery_bucket,
       COUNT(*)                              AS reviewed_orders,
       ROUND(AVG(review_score), 2)           AS avg_stars,
       ROUND(100 * AVG(review_score = 1), 1) AS pct_1_star
FROM d
GROUP BY delivery_bucket
ORDER BY delivery_bucket;

-- ── DEMO 3: Do customers come back? ───────────────────────────────────
-- Point at: 97.0% bought once.
-- Say: "And almost nobody returns. Month-1 retention is about half a percent."
WITH per_person AS (
    SELECT c.customer_unique_id, COUNT(DISTINCT o.order_id) AS n
    FROM orders o
    JOIN customers c ON c.customer_id = o.customer_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY c.customer_unique_id
)
SELECT CASE WHEN n = 1 THEN 'Bought once' ELSE 'Came back' END AS buyer_type,
       COUNT(*)                                          AS customers,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)  AS pct
FROM per_person
GROUP BY buyer_type;

-- ── DEMO 4: Who is worth targeting? (RFM) ─────────────────────────────
-- Point at: At Risk = 1,841 people, ~R$550K; Lost = 65%.
-- Say: "Too few loyal customers for a loyalty programme. The quick win is
--       the 1,841 At-Risk people who already bought twice."
WITH v AS (SELECT order_id, SUM(payment_value) AS val FROM order_payments GROUP BY order_id),
rfm AS (
    SELECT c.customer_unique_id,
           ROUND(TIMESTAMPDIFF(SECOND, MAX(o.order_purchase_timestamp), '2018-10-01') / 86400) AS r,
           COUNT(DISTINCT o.order_id) AS f,
           SUM(v.val)                 AS m
    FROM orders o
    JOIN customers c ON c.customer_id = o.customer_id
    JOIN v           ON v.order_id    = o.order_id
    WHERE o.order_status NOT IN ('canceled', 'unavailable')
    GROUP BY c.customer_unique_id
),
seg AS (
    SELECT m,
           CASE WHEN r <= 90 AND f >= 4 AND m >= 500 THEN 'Champion'
                WHEN r <= 180 AND f >= 2             THEN 'Loyal'
                WHEN r <= 90 AND f = 1               THEN 'New'
                WHEN r > 180 AND f >= 2              THEN 'At Risk'
                WHEN r > 180 AND f = 1               THEN 'Lost'
                ELSE                                      'Potential Loyalist' END AS segment
    FROM rfm
)
SELECT segment,
       COUNT(*)                                          AS customers,
       ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)  AS pct,
       ROUND(SUM(m), 0)                                  AS total_spend_brl
FROM seg
GROUP BY segment
ORDER BY customers DESC;

-- ── DEMO 5: Where are the sellers? ────────────────────────────────────
-- Point at: AL, TO, RR, AP = 0 sellers; PA = 975 customers, 1 seller.
-- Say: "Why is delivery slow outside the Southeast? The sellers aren't there."
WITH demand AS (SELECT customer_state AS state, COUNT(*) AS customers FROM customers GROUP BY customer_state),
supply AS (SELECT seller_state AS state, COUNT(*) AS sellers FROM sellers GROUP BY seller_state)
SELECT d.state,
       d.customers,
       COALESCE(s.sellers, 0)                                    AS sellers,
       ROUND(d.customers / NULLIF(COALESCE(s.sellers, 0), 0), 0) AS customers_per_seller
FROM demand d
LEFT JOIN supply s ON s.state = d.state
ORDER BY COALESCE(s.sellers, 0) = 0 DESC, customers_per_seller DESC
LIMIT 10;

-- ── DEMO 6: Does a local seller fix it? ───────────────────────────────
-- Point at: 9.0 vs 20.5 days; freight R$15.8 vs R$33.2.
-- Say: "In the North and Northeast, a local seller delivers twice as fast at
--       half the freight. That's the case for geo-targeted seller acquisition."
SELECT CASE WHEN s.seller_state = c.customer_state
            THEN 'Local seller' ELSE 'Out-of-state seller' END AS seller_type,
       COUNT(DISTINCT oi.order_id)                              AS orders,
       ROUND(AVG(TIMESTAMPDIFF(SECOND, o.order_purchase_timestamp,
                               o.order_delivered_customer_date)) / 86400, 1) AS avg_delivery_days,
       ROUND(AVG(oi.freight_value), 1)                          AS avg_freight_brl
FROM order_items oi
JOIN orders o    ON o.order_id    = oi.order_id
JOIN customers c ON c.customer_id = o.customer_id
JOIN sellers s   ON s.seller_id   = oi.seller_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
  AND c.customer_state IN ('AC','AM','AP','PA','RO','RR','TO',
                           'AL','BA','CE','MA','PB','PE','PI','RN','SE')
GROUP BY seller_type;

-- Close: "So P0 is cheap and fast: realistic delivery dates at checkout and a
-- Day-7 re-engagement message. The seller map is the structural fix: pilot it
-- in Para and Maranhao and measure average delivery days."
