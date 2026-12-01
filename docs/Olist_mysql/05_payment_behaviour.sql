-- ============================================================
-- FILE: 05_payment_behaviour.sql
-- ANALYSIS 5: Payment friction
-- HYPOTHESIS: Boleto (a bank slip the customer pays later) causes more
--             cancellations than card: a checkout friction problem.
-- TABLES: order_payments, orders, order_reviews
-- UNIT: one order. An order can have several payment rows (e.g. a voucher
--       plus a card), so payments are summarised per order first.
-- ============================================================
USE olist;

-- ── 5A: Payment type vs cancellation, value and stars ─────────────────
-- An order is counted once under each payment type it used.
WITH order_value AS (
    SELECT order_id, SUM(payment_value) AS order_value
    FROM order_payments GROUP BY order_id
),
order_type AS (                    -- one row per (order, payment type)
    SELECT DISTINCT order_id, payment_type
    FROM order_payments
),
order_review AS (
    SELECT order_id, AVG(review_score) AS score
    FROM order_reviews GROUP BY order_id
)
SELECT
    t.payment_type,
    COUNT(*)                                                AS orders,
    ROUND(100 * COUNT(*) / (SELECT COUNT(*) FROM order_value), 1) AS pct_of_orders,
    ROUND(AVG(v.order_value), 0)                            AS avg_order_value_brl,
    ROUND(AVG(r.score), 2)                                  AS avg_stars,
    ROUND(100 * AVG(o.order_status = 'canceled'), 2)        AS pct_canceled
FROM order_type t
JOIN orders o           ON o.order_id = t.order_id
JOIN order_value v      ON v.order_id = t.order_id
LEFT JOIN order_review r ON r.order_id = t.order_id
GROUP BY t.payment_type
ORDER BY orders DESC;

-- ── 5B: Card instalments vs stars ─────────────────────────────────────
-- payment_installments is an INT column, so 10 sorts after 3 (it didn't in SQLite's text).
WITH card_orders AS (
    SELECT order_id,
           MAX(payment_installments) AS installments,
           SUM(payment_value)        AS card_value
    FROM order_payments
    WHERE payment_type = 'credit_card'
    GROUP BY order_id
),
order_review AS (
    SELECT order_id, AVG(review_score) AS score
    FROM order_reviews GROUP BY order_id
)
SELECT
    CASE
        WHEN c.installments <= 1 THEN '1. Pay in full'
        WHEN c.installments <= 3 THEN '2. 2-3 instalments'
        WHEN c.installments <= 6 THEN '3. 4-6 instalments'
        ELSE                          '4. 7+ instalments'
    END                               AS installment_bucket,
    COUNT(*)                          AS orders,
    ROUND(AVG(c.card_value), 0)       AS avg_order_value_brl,
    ROUND(AVG(r.score), 2)            AS avg_stars
FROM card_orders c
JOIN order_review r ON r.order_id = c.order_id
GROUP BY installment_bucket
ORDER BY installment_bucket;

-- ── 5C: Voucher orders: paid only by voucher vs voucher + another method ─
WITH voucher_flag AS (
    SELECT order_id,
           MIN(payment_type = 'voucher') AS only_voucher,   -- 1 if every payment row is a voucher
           MAX(payment_type = 'voucher') AS any_voucher     -- 1 if at least one is
    FROM order_payments
    GROUP BY order_id
)
SELECT
    CASE WHEN f.only_voucher = 1 THEN '1. Paid only by voucher'
         WHEN f.any_voucher  = 1 THEN '2. Voucher + another method'
         ELSE                         '3. No voucher' END        AS voucher_use,
    COUNT(*)                                          AS orders,
    ROUND(100 * AVG(o.order_status = 'canceled'), 2)  AS pct_canceled
FROM voucher_flag f
JOIN orders o ON o.order_id = f.order_id
GROUP BY voucher_use
ORDER BY voucher_use;

-- ── FINDINGS (verified on the full dataset) ───────────────────────────
-- HYPOTHESIS REJECTED: boleto cancels at ~0.48% vs ~0.58% for card.
-- Credit card is used on ~77% of orders.
-- Orders paid ONLY by voucher cancel at ~4.7% (vs ~0.6% with no voucher): the real outlier.
-- Pay in full ~4.14 stars vs 7+ instalments ~3.98, but those orders are far
-- bigger (~R$96 vs ~R$336), so order size is a confounder, not instalments.
-- Likely reason boleto looks fine: unpaid boletos never become orders here.
-- ── PM RECOMMENDATION ─────────────────────────────────────────────────
-- Drop the boleto idea; investigate why voucher-only orders cancel (P2).
