-- ============================================================
-- FILE: 04_category_performance.sql
-- ANALYSIS 4: Category quality
-- HYPOTHESIS: A few product categories drag down overall ratings.
-- TABLES: order_items, products, category_translation, orders, order_reviews
-- UNIT: one item sold (a row of order_items), each carrying its order's
--       review score. Reviews are first collapsed to ONE score per order,
--       so joining them to items cannot multiply review rows (no fan-out).
-- ============================================================
USE olist;

-- ── 4A: Worst categories by % bad reviews (1-2 stars) ─────────────────
WITH order_review AS (             -- one score per order (a few orders have 2 reviews)
    SELECT order_id, AVG(review_score) AS score
    FROM order_reviews
    GROUP BY order_id
),
item_category AS (                 -- one row per item sold, labelled with its category
    SELECT
        oi.order_id,
        COALESCE(t.product_category_name_english,   -- English name if we have it
                 p.product_category_name,           -- else the Portuguese name
                 'unknown')                          AS category   -- else 'unknown'
    FROM order_items oi
    JOIN products p ON p.product_id = oi.product_id
    LEFT JOIN category_translation t                -- LEFT: keep untranslated categories
           ON t.product_category_name = p.product_category_name
),
category_stats AS (
    SELECT
        ic.category,
        COUNT(*)                                         AS items_sold,
        COUNT(DISTINCT ic.order_id)                      AS orders,
        ROUND(AVG(r.score), 2)                           AS avg_stars,
        ROUND(100 * AVG(r.score <= 2), 1)                AS pct_bad_reviews,
        ROUND(100 * AVG(r.score = 5), 1)                 AS pct_5_star,
        ROUND(100 * AVG(o.order_status = 'canceled'), 2) AS pct_canceled
    FROM item_category ic
    JOIN orders o       ON o.order_id = ic.order_id
    JOIN order_review r ON r.order_id = ic.order_id
    GROUP BY ic.category
    HAVING COUNT(DISTINCT ic.order_id) >= 500   -- "at volume": ignore small, noisy categories
)
SELECT *
FROM category_stats
ORDER BY pct_bad_reviews DESC
LIMIT 15;

-- ── 4B: Best categories by average stars (for contrast) ───────────────
WITH order_review AS (
    SELECT order_id, AVG(review_score) AS score
    FROM order_reviews GROUP BY order_id
),
item_category AS (
    SELECT oi.order_id,
           COALESCE(t.product_category_name_english, p.product_category_name, 'unknown') AS category
    FROM order_items oi
    JOIN products p ON p.product_id = oi.product_id
    LEFT JOIN category_translation t ON t.product_category_name = p.product_category_name
)
SELECT
    ic.category,
    COUNT(DISTINCT ic.order_id)       AS orders,
    ROUND(AVG(r.score), 2)            AS avg_stars,
    ROUND(100 * AVG(r.score <= 2), 1) AS pct_bad_reviews
FROM item_category ic
JOIN order_review r ON r.order_id = ic.order_id
GROUP BY ic.category
HAVING COUNT(DISTINCT ic.order_id) >= 200
ORDER BY avg_stars DESC
LIMIT 10;

-- ── FINDINGS (verified on the full dataset) ───────────────────────────
-- Worst at volume: office_furniture, 26.3% of items sold got a 1-2 star review (3.48 stars).
-- Best: books_general_interest, 4.44 stars.
-- If you count ORDERS instead of items, office_furniture is 22.9% bad / 3.61 stars:
-- big multi-chair orders that went wrong pull the item-level figure down.
-- Rule: compare RATES, not counts. Big categories always have the most
-- bad reviews simply because they have the most orders.
-- ── PM RECOMMENDATION ─────────────────────────────────────────────────
-- P1: seller quality audit for categories with >20% bad reviews,
--     plus packaging standards for bulky/fragile items.
-- KPI: category average stars (target: +0.3 in flagged categories).
