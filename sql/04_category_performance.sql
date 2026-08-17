-- ============================================================
-- FILE: 04_category_performance.sql
-- ANALYSIS 4: Category & Product Quality
-- HYPOTHESIS: Certain categories have consistently bad reviews.
--             Fixing them will raise overall platform NPS.
-- TABLES: order_items + products + orders + order_reviews
--         + order_payments + product_category_name_translation
-- ============================================================

PRAGMA foreign_keys = ON;

-- ── QUERY 4A: Category performance ranked by bad review % ─────────────────────
WITH category_stats AS (
    SELECT
        COALESCE(t.product_category_name_english,
                 p.product_category_name,
                 'Unknown')                     AS category,
        COUNT(DISTINCT oi.order_id)             AS total_orders,
        ROUND(AVG(r.review_score), 2)           AS avg_review_score,
        ROUND(AVG(op.payment_value), 0)         AS avg_order_value_brl,
        ROUND(100.0 * SUM(CASE WHEN r.review_score <= 2
              THEN 1 ELSE 0 END) / COUNT(*), 1) AS pct_bad_reviews,
        ROUND(100.0 * SUM(CASE WHEN r.review_score = 5
              THEN 1 ELSE 0 END) / COUNT(*), 1) AS pct_5star_reviews,
        ROUND(100.0 * SUM(CASE WHEN o.order_status = 'canceled'
              THEN 1 ELSE 0 END) / COUNT(*), 1) AS cancellation_rate_pct
    FROM olist_order_items_dataset oi
    JOIN olist_products_dataset p         ON oi.product_id  = p.product_id
    JOIN olist_orders_dataset o           ON oi.order_id    = o.order_id
    JOIN olist_order_reviews_dataset r    ON o.order_id     = r.order_id
    JOIN olist_order_payments_dataset op  ON o.order_id     = op.order_id
    LEFT JOIN product_category_name_translation t
                                          ON p.product_category_name
                                           = t.product_category_name
    GROUP BY category
    HAVING COUNT(DISTINCT oi.order_id) > 50   -- filter out low-volume categories
)
SELECT *
FROM category_stats
ORDER BY pct_bad_reviews DESC
LIMIT 15;

-- ── QUERY 4B: Top performing categories (for contrast) ────────────────────────
WITH category_stats AS (
    SELECT
        COALESCE(t.product_category_name_english,
                 p.product_category_name, 'Unknown') AS category,
        COUNT(DISTINCT oi.order_id)                  AS total_orders,
        ROUND(AVG(r.review_score), 2)                AS avg_review_score
    FROM olist_order_items_dataset oi
    JOIN olist_products_dataset p       ON oi.product_id = p.product_id
    JOIN olist_orders_dataset o         ON oi.order_id   = o.order_id
    JOIN olist_order_reviews_dataset r  ON o.order_id    = r.order_id
    LEFT JOIN product_category_name_translation t
                                        ON p.product_category_name
                                         = t.product_category_name
    GROUP BY category
    HAVING COUNT(DISTINCT oi.order_id) > 50
)
SELECT *
FROM category_stats
ORDER BY avg_review_score DESC
LIMIT 10;

-- ── EXPECTED FINDINGS ────────────────────────────────────────────────────────
-- Security/services and office furniture have highest cancellation rates
-- Electronics have the highest bad review % due to fragile shipping
-- Books, small accessories, and fashion accessories perform best

-- ── PM RECOMMENDATION ────────────────────────────────────────────────────────
-- Flag categories with >20% bad reviews for seller quality audit
-- Implement category-specific packaging standards for fragile items
-- Show delivery time estimates per category based on historical averages
-- KPI: category avg review score (target: +0.3 in flagged categories)
