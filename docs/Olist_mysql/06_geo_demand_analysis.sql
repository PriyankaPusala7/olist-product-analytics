-- ============================================================
-- FILE: 06_geo_demand_analysis.sql
-- ANALYSIS 6: Geographic demand vs seller supply
-- HYPOTHESIS: Delivery is slow outside the Southeast because sellers
--             are concentrated there: a seller-location (supply) problem.
-- TABLES: orders, customers, order_items, sellers, order_reviews, geolocation
-- Brazil's regions used below:
--   North (N):  AC AM AP PA RO RR TO
--   Northeast (NE): AL BA CE MA PB PE PI RN SE
--   Southeast (SE): ES MG RJ SP   South (S): PR RS SC   Centre-West (CW): DF GO MS MT
-- ============================================================
USE olist;

-- ── 6A: Delivery performance by customer state ────────────────────────
WITH order_freight AS (            -- one row per order: avoids fan-out
    SELECT order_id, SUM(freight_value) AS freight
    FROM order_items GROUP BY order_id
),
order_review AS (
    SELECT order_id, AVG(review_score) AS score
    FROM order_reviews GROUP BY order_id
)
SELECT
    c.customer_state,
    COUNT(*)                                                    AS delivered_orders,
    ROUND(AVG(TIMESTAMPDIFF(SECOND, o.order_purchase_timestamp,
                            o.order_delivered_customer_date)) / 86400, 1) AS avg_delivery_days,
    ROUND(100 * AVG(DATEDIFF(o.order_delivered_customer_date,
                             o.order_estimated_delivery_date) > 0), 1)   AS pct_late,
    ROUND(AVG(r.score), 2)                                      AS avg_stars,
    ROUND(AVG(f.freight), 1)                                    AS avg_freight_per_order_brl
FROM orders o
JOIN customers c          ON c.customer_id = o.customer_id
JOIN order_freight f      ON f.order_id    = o.order_id
LEFT JOIN order_review r  ON r.order_id    = o.order_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
GROUP BY c.customer_state
ORDER BY avg_delivery_days DESC;

-- ── 6B: Demand vs supply by region ────────────────────────────────────
-- Demand = customer rows (one per order); supply = sellers.
WITH state_region AS (
    SELECT 'AC' AS state, 'North' AS region UNION ALL SELECT 'AM','North' UNION ALL SELECT 'AP','North'
    UNION ALL SELECT 'PA','North' UNION ALL SELECT 'RO','North' UNION ALL SELECT 'RR','North'
    UNION ALL SELECT 'TO','North'
    UNION ALL SELECT 'AL','Northeast' UNION ALL SELECT 'BA','Northeast' UNION ALL SELECT 'CE','Northeast'
    UNION ALL SELECT 'MA','Northeast' UNION ALL SELECT 'PB','Northeast' UNION ALL SELECT 'PE','Northeast'
    UNION ALL SELECT 'PI','Northeast' UNION ALL SELECT 'RN','Northeast' UNION ALL SELECT 'SE','Northeast'
    UNION ALL SELECT 'ES','Southeast' UNION ALL SELECT 'MG','Southeast' UNION ALL SELECT 'RJ','Southeast'
    UNION ALL SELECT 'SP','Southeast'
    UNION ALL SELECT 'PR','South' UNION ALL SELECT 'RS','South' UNION ALL SELECT 'SC','South'
    UNION ALL SELECT 'DF','Centre-West' UNION ALL SELECT 'GO','Centre-West'
    UNION ALL SELECT 'MS','Centre-West' UNION ALL SELECT 'MT','Centre-West'
),
demand AS (SELECT customer_state AS state, COUNT(*) AS customers FROM customers GROUP BY customer_state),
supply AS (SELECT seller_state   AS state, COUNT(*) AS sellers   FROM sellers   GROUP BY seller_state)
SELECT
    sr.region,
    SUM(COALESCE(d.customers, 0))                                             AS customers,
    ROUND(100 * SUM(COALESCE(d.customers, 0)) / SUM(SUM(COALESCE(d.customers, 0))) OVER (), 1) AS pct_of_customers,
    SUM(COALESCE(s.sellers, 0))                                               AS sellers,
    ROUND(100 * SUM(COALESCE(s.sellers, 0)) / SUM(SUM(COALESCE(s.sellers, 0))) OVER (), 1)     AS pct_of_sellers,
    ROUND(SUM(COALESCE(d.customers, 0)) / SUM(COALESCE(s.sellers, 0)), 0)     AS customers_per_seller
FROM state_region sr
LEFT JOIN demand d ON d.state = sr.state
LEFT JOIN supply s ON s.state = sr.state
GROUP BY sr.region
ORDER BY customers DESC;

-- ── 6C: Seller deserts: every state ranked by customers per seller ────
-- LEFT JOIN + COALESCE so states with ZERO sellers still appear (as 0).
WITH demand AS (SELECT customer_state AS state, COUNT(*) AS customers FROM customers GROUP BY customer_state),
supply AS (SELECT seller_state AS state, COUNT(*) AS sellers FROM sellers GROUP BY seller_state)
SELECT
    d.state,
    d.customers,
    COALESCE(s.sellers, 0)                                    AS sellers,
    ROUND(d.customers / NULLIF(COALESCE(s.sellers, 0), 0), 0) AS customers_per_seller,  -- NULL when 0 sellers
    CASE
        WHEN COALESCE(s.sellers, 0) = 0             THEN 'No sellers'
        WHEN d.customers / s.sellers >= 150         THEN 'Severe gap'
        WHEN d.customers / s.sellers >= 50          THEN 'Gap'
        ELSE                                             'Balanced'
    END                                                       AS supply_status
FROM demand d
LEFT JOIN supply s ON s.state = d.state
ORDER BY COALESCE(s.sellers, 0) = 0 DESC,   -- zero-seller states first
         customers_per_seller DESC;

-- ── 6D: One map point per state (for a map in Sheets / Tableau / QGIS) ─
-- geolocation has many points per zip: average to ONE point per zip first,
-- otherwise every customer row multiplies by dozens of geolocation rows.
WITH zip_point AS (
    SELECT geolocation_zip_code_prefix AS zip,
           AVG(geolocation_lat) AS lat,
           AVG(geolocation_lng) AS lng
    FROM geolocation
    GROUP BY geolocation_zip_code_prefix
)
SELECT
    c.customer_state                 AS state,
    COUNT(*)                         AS customers,
    ROUND(AVG(z.lat), 4)             AS avg_lat,
    ROUND(AVG(z.lng), 4)             AS avg_lng
FROM customers c
JOIN zip_point z ON z.zip = c.customer_zip_code_prefix
GROUP BY c.customer_state
ORDER BY customers DESC;

-- ── 6E: The mechanism: local vs out-of-state sellers in the North & Northeast ─
-- UNIT: one item shipped. "Local" = seller in the same state as the customer.
SELECT
    CASE WHEN s.seller_state = c.customer_state
         THEN 'Local seller (same state)'
         ELSE 'Out-of-state seller' END                       AS seller_type,
    COUNT(DISTINCT oi.order_id)                                AS orders,
    COUNT(*)                                                   AS items,
    ROUND(AVG(TIMESTAMPDIFF(SECOND, o.order_purchase_timestamp,
                            o.order_delivered_customer_date)) / 86400, 1) AS avg_delivery_days,
    ROUND(AVG(oi.freight_value), 1)                            AS avg_freight_per_item_brl
FROM order_items oi
JOIN orders o    ON o.order_id    = oi.order_id
JOIN customers c ON c.customer_id = o.customer_id
JOIN sellers s   ON s.seller_id   = oi.seller_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
  AND c.customer_state IN ('AC','AM','AP','PA','RO','RR','TO',            -- North
                           'AL','BA','CE','MA','PB','PE','PI','RN','SE')  -- Northeast
GROUP BY seller_type;

-- ── FINDINGS (verified on the full dataset) ───────────────────────────
-- SP = 42% of customers but 60% of sellers. Northeast = 9.4% of customers,
-- 1.8% of sellers. North = 1.9% of customers, 5 sellers in total.
-- 4 states have ZERO sellers (AL, AP, RR, TO); 5 have exactly one (AC, AM, MA, PA, PI).
-- Biggest real gaps: PA (975 customers, 1 seller) and MA (747, 1).
-- Far North (RR, AP, AM) takes 26-29 days on average vs 8.8 in SP.
-- In N/NE, local sellers deliver in 9.0 days vs 20.5 out-of-state, with
-- freight R$15.8 vs R$33.2 per item. Caveat: only 135 local orders.
-- ── PM RECOMMENDATION ─────────────────────────────────────────────────
-- Structural fix: geo-targeted seller acquisition, piloted in PA and MA.
-- KPI: average delivery days in N/NE (target: -2 days, which needs local
-- fulfilment to rise from ~1% to ~19%: 2 / (20.5 - 9.0) = ~17 points).
