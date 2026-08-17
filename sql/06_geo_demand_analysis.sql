-- ============================================================
-- FILE: 06_geo_demand_analysis.sql
-- ANALYSIS 6: Geographic Demand & Delivery Performance
-- HYPOTHESIS: Demand is in SE Brazil but delivery underperformance
--             is in the North/Northeast — a seller supply gap drives this.
-- TABLES: orders + customers + order_reviews + order_items
--         + sellers + geolocation
-- ============================================================

PRAGMA foreign_keys = ON;

-- ── QUERY 6A: Delivery performance and review score by state ──────────────────
SELECT
    c.customer_state,
    COUNT(o.order_id)                                       AS total_orders,
    ROUND(AVG(
        JULIANDAY(o.order_delivered_customer_date) -
        JULIANDAY(o.order_purchase_timestamp)
    ), 1)                                                   AS avg_delivery_days,
    ROUND(AVG(r.review_score), 2)                           AS avg_review_score,
    ROUND(100.0 * SUM(CASE WHEN
        o.order_delivered_customer_date > o.order_estimated_delivery_date
        THEN 1 ELSE 0 END) / COUNT(*), 1)                  AS late_delivery_pct,
    ROUND(AVG(oi.freight_value), 0)                         AS avg_freight_cost_brl
FROM olist_orders_dataset o
JOIN olist_customers_dataset c      ON o.customer_id = c.customer_id
JOIN olist_order_reviews_dataset r  ON o.order_id    = r.order_id
JOIN olist_order_items_dataset oi   ON o.order_id    = oi.order_id
WHERE o.order_status = 'delivered'
  AND o.order_delivered_customer_date IS NOT NULL
GROUP BY c.customer_state
ORDER BY total_orders DESC;

-- ── QUERY 6B: Customer demand vs seller supply by state (the key geo insight) ─
SELECT
    'Customer Demand' AS type,
    customer_state    AS state,
    COUNT(*)          AS count
FROM olist_customers_dataset
GROUP BY customer_state

UNION ALL

SELECT
    'Seller Supply',
    seller_state,
    COUNT(*)
FROM olist_sellers_dataset
GROUP BY seller_state

ORDER BY type, count DESC;

-- ── QUERY 6C: Identify "Seller Desert" states ─────────────────────────────────
-- States with high customer demand but low seller count
WITH customer_count AS (
    SELECT customer_state AS state, COUNT(*) AS customers
    FROM olist_customers_dataset
    GROUP BY customer_state
),
seller_count AS (
    SELECT seller_state AS state, COUNT(*) AS sellers
    FROM olist_sellers_dataset
    GROUP BY seller_state
)
SELECT
    c.state,
    c.customers,
    COALESCE(s.sellers, 0)                                  AS sellers,
    ROUND(1.0 * c.customers /
          NULLIF(COALESCE(s.sellers, 0), 0), 1)            AS customers_per_seller,
    CASE
        WHEN COALESCE(s.sellers, 0) = 0         THEN 'No sellers — critical gap'
        WHEN c.customers / s.sellers > 50       THEN 'High demand, low supply'
        WHEN c.customers / s.sellers > 20       THEN 'Moderate gap'
        ELSE                                         'Balanced'
    END                                                     AS supply_demand_status
FROM customer_count c
LEFT JOIN seller_count s ON c.state = s.state
ORDER BY customers_per_seller DESC;

-- ── QUERY 6D: Average coordinates per state (for mapping) ─────────────────────
-- Use this output to plot a map in Google Sheets or Tableau Public
SELECT
    c.customer_state                    AS state,
    COUNT(DISTINCT o.order_id)          AS total_orders,
    ROUND(AVG(g.geolocation_lat), 4)    AS avg_lat,
    ROUND(AVG(g.geolocation_lng), 4)    AS avg_lng,
    ROUND(AVG(r.review_score), 2)       AS avg_review_score
FROM olist_orders_dataset o
JOIN olist_customers_dataset c      ON o.customer_id           = c.customer_id
JOIN olist_order_reviews_dataset r  ON o.order_id              = r.order_id
JOIN olist_geolocation_dataset g    ON c.customer_zip_code_prefix
                                     = g.geolocation_zip_code_prefix
WHERE o.order_status = 'delivered'
GROUP BY c.customer_state
ORDER BY total_orders DESC;

-- ── EXPECTED FINDINGS ────────────────────────────────────────────────────────
-- SP accounts for ~40% of orders but a much smaller % of sellers
-- AM, PA, RR, AP states have delivery times 2–3x longer than SP
-- Freight costs in northern states are 3x higher, suppressing order volume
-- Review scores in the North are 0.5–1 star lower than SP/RJ

-- ── PM RECOMMENDATION (your geo superpower) ───────────────────────────────────
-- Build a "Seller Opportunity Map" dashboard for the growth team
-- Target seller acquisition campaigns in high-demand, seller-sparse states
-- Reducing delivery time in North/NE by acquiring local sellers is the
-- single highest-leverage geo intervention available
-- KPI: avg delivery days in North/NE states (target: -2 days)
