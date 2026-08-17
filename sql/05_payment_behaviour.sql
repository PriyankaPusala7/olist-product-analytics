-- ============================================================
-- FILE: 05_payment_behaviour.sql
-- ANALYSIS 5: Payment Behaviour & Checkout Friction
-- HYPOTHESIS: Boleto users cancel 3–5x more because they choose
--             it but don't pay the slip — a checkout friction problem.
-- TABLES: order_payments + orders + order_reviews
-- ============================================================

PRAGMA foreign_keys = ON;

-- ── QUERY 5A: Payment method vs cancellation rate and review score ─────────────
SELECT
    p.payment_type,
    COUNT(DISTINCT o.order_id)                          AS total_orders,
    ROUND(AVG(p.payment_value), 0)                      AS avg_order_value_brl,
    ROUND(AVG(p.payment_installments), 1)               AS avg_installments,
    ROUND(AVG(r.review_score), 2)                       AS avg_review_score,
    ROUND(100.0 * SUM(CASE WHEN o.order_status = 'canceled'
          THEN 1 ELSE 0 END) / COUNT(*), 1)             AS cancellation_rate_pct
FROM olist_order_payments_dataset p
JOIN olist_orders_dataset o         ON p.order_id = o.order_id
JOIN olist_order_reviews_dataset r  ON o.order_id = r.order_id
GROUP BY p.payment_type
ORDER BY total_orders DESC;

-- ── QUERY 5B: Does number of installments affect review score? ────────────────
SELECT
    CASE
        WHEN p.payment_installments = 1  THEN '1 — Pay in full'
        WHEN p.payment_installments <= 3 THEN '2–3 installments'
        WHEN p.payment_installments <= 6 THEN '4–6 installments'
        ELSE                                  '7+ installments'
    END                                 AS installment_bucket,
    COUNT(*)                            AS total_orders,
    ROUND(AVG(r.review_score), 2)       AS avg_review_score,
    ROUND(AVG(p.payment_value), 0)      AS avg_order_value_brl
FROM olist_order_payments_dataset p
JOIN olist_orders_dataset o         ON p.order_id = o.order_id
JOIN olist_order_reviews_dataset r  ON o.order_id = r.order_id
WHERE p.payment_type = 'credit_card'
GROUP BY installment_bucket
ORDER BY avg_order_value_brl DESC;

-- ── QUERY 5C: Boleto vs credit card head-to-head ──────────────────────────────
SELECT
    p.payment_type,
    COUNT(DISTINCT o.order_id)                           AS total_orders,
    ROUND(100.0 * SUM(CASE WHEN o.order_status = 'canceled'
          THEN 1 ELSE 0 END) / COUNT(*), 2)             AS cancellation_pct,
    ROUND(AVG(r.review_score), 2)                        AS avg_review_score,
    ROUND(AVG(p.payment_value), 0)                       AS avg_order_value_brl
FROM olist_order_payments_dataset p
JOIN olist_orders_dataset o         ON p.order_id = o.order_id
JOIN olist_order_reviews_dataset r  ON o.order_id = r.order_id
WHERE p.payment_type IN ('boleto', 'credit_card')
GROUP BY p.payment_type;

-- ── EXPECTED FINDINGS ────────────────────────────────────────────────────────
-- Boleto cancellation rate is 3–5x higher than credit card
-- High installment orders (7+) have higher value but slightly lower satisfaction
-- Credit card is dominant (~74% of orders) with best review scores

-- ── PM RECOMMENDATION ────────────────────────────────────────────────────────
-- Show "Pay Now, Get Delivered Faster" nudge for boleto users at checkout
-- Show installment cost breakdown clearly (total cost with interest)
-- KPI: boleto cancellation rate (target: -20%)
