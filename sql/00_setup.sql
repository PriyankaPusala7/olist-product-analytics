-- ============================================================
-- FILE: 00_setup.sql
-- PURPOSE: Enable foreign keys and recreate tables with
--          proper primary keys and foreign key constraints.
-- RUN THIS FIRST before any analysis queries.
-- ============================================================

-- Step 1: Enable foreign key enforcement in SQLite
PRAGMA foreign_keys = ON;

-- Step 2: Verify all 9 imported CSV tables exist and have data
SELECT 'customers'   AS table_name, COUNT(*) AS row_count FROM olist_customers_dataset   UNION ALL
SELECT 'orders',                    COUNT(*) FROM olist_orders_dataset                   UNION ALL
SELECT 'order_items',               COUNT(*) FROM olist_order_items_dataset              UNION ALL
SELECT 'payments',                  COUNT(*) FROM olist_order_payments_dataset           UNION ALL
SELECT 'reviews',                   COUNT(*) FROM olist_order_reviews_dataset            UNION ALL
SELECT 'products',                  COUNT(*) FROM olist_products_dataset                 UNION ALL
SELECT 'sellers',                   COUNT(*) FROM olist_sellers_dataset                  UNION ALL
SELECT 'geolocation',               COUNT(*) FROM olist_geolocation_dataset              UNION ALL
SELECT 'translation',               COUNT(*) FROM product_category_name_translation;

-- ============================================================
-- OPTIONAL: Recreate tables with proper PKs and FKs
-- Only run the section below if you want formal constraints.
-- The analysis queries work fine without this step.
-- ============================================================

-- Customers (PK: customer_id)
CREATE TABLE IF NOT EXISTS customers (
    customer_id              TEXT PRIMARY KEY,
    customer_unique_id       TEXT NOT NULL,
    customer_zip_code_prefix TEXT,
    customer_city            TEXT,
    customer_state           TEXT
);
INSERT OR IGNORE INTO customers SELECT * FROM olist_customers_dataset;

-- Orders (PK: order_id | FK: customer_id → customers)
CREATE TABLE IF NOT EXISTS orders (
    order_id                        TEXT PRIMARY KEY,
    customer_id                     TEXT,
    order_status                    TEXT,
    order_purchase_timestamp        TEXT,
    order_approved_at               TEXT,
    order_delivered_carrier_date    TEXT,
    order_delivered_customer_date   TEXT,
    order_estimated_delivery_date   TEXT,
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
);
INSERT OR IGNORE INTO orders SELECT * FROM olist_orders_dataset;

-- Sellers (PK: seller_id)
CREATE TABLE IF NOT EXISTS sellers (
    seller_id              TEXT PRIMARY KEY,
    seller_zip_code_prefix TEXT,
    seller_city            TEXT,
    seller_state           TEXT
);
INSERT OR IGNORE INTO sellers SELECT * FROM olist_sellers_dataset;

-- Products (PK: product_id)
CREATE TABLE IF NOT EXISTS products (
    product_id                 TEXT PRIMARY KEY,
    product_category_name      TEXT,
    product_name_length        INTEGER,
    product_description_length INTEGER,
    product_photos_qty         INTEGER,
    product_weight_g           INTEGER,
    product_length_cm          INTEGER,
    product_height_cm          INTEGER,
    product_width_cm           INTEGER
);
INSERT OR IGNORE INTO products SELECT * FROM olist_products_dataset;

-- Order Items (Composite PK: order_id + order_item_id | FKs: orders, products, sellers)
CREATE TABLE IF NOT EXISTS order_items (
    order_id            TEXT,
    order_item_id       INTEGER,
    product_id          TEXT,
    seller_id           TEXT,
    shipping_limit_date TEXT,
    price               REAL,
    freight_value       REAL,
    PRIMARY KEY (order_id, order_item_id),
    FOREIGN KEY (order_id)   REFERENCES orders(order_id),
    FOREIGN KEY (product_id) REFERENCES products(product_id),
    FOREIGN KEY (seller_id)  REFERENCES sellers(seller_id)
);
INSERT OR IGNORE INTO order_items SELECT * FROM olist_order_items_dataset;

-- Order Payments (Composite PK: order_id + payment_sequential | FK: orders)
CREATE TABLE IF NOT EXISTS order_payments (
    order_id             TEXT,
    payment_sequential   INTEGER,
    payment_type         TEXT,
    payment_installments INTEGER,
    payment_value        REAL,
    PRIMARY KEY (order_id, payment_sequential),
    FOREIGN KEY (order_id) REFERENCES orders(order_id)
);
INSERT OR IGNORE INTO order_payments SELECT * FROM olist_order_payments_dataset;

-- Order Reviews (PK: review_id | FK: order_id → orders)
CREATE TABLE IF NOT EXISTS order_reviews (
    review_id               TEXT PRIMARY KEY,
    order_id                TEXT,
    review_score            INTEGER,
    review_comment_title    TEXT,
    review_comment_message  TEXT,
    review_creation_date    TEXT,
    review_answer_timestamp TEXT,
    FOREIGN KEY (order_id) REFERENCES orders(order_id)
);
INSERT OR IGNORE INTO order_reviews SELECT * FROM olist_order_reviews_dataset;

-- Geolocation (no strict PK — multiple lat/lng per zip prefix is expected)
CREATE TABLE IF NOT EXISTS geolocation (
    geolocation_zip_code_prefix TEXT,
    geolocation_lat             REAL,
    geolocation_lng             REAL,
    geolocation_city            TEXT,
    geolocation_state           TEXT
);
INSERT OR IGNORE INTO geolocation SELECT * FROM olist_geolocation_dataset;

-- Translation lookup (PK: product_category_name)
CREATE TABLE IF NOT EXISTS product_category_name_translation (
    product_category_name         TEXT PRIMARY KEY,
    product_category_name_english TEXT
);
INSERT OR IGNORE INTO product_category_name_translation
SELECT * FROM product_category_name_translation;

-- Final verification
SELECT 'Setup complete. Tables created:' AS status;
SELECT 'customers',     COUNT(*) FROM customers     UNION ALL
SELECT 'orders',        COUNT(*) FROM orders        UNION ALL
SELECT 'order_items',   COUNT(*) FROM order_items   UNION ALL
SELECT 'order_payments',COUNT(*) FROM order_payments UNION ALL
SELECT 'order_reviews', COUNT(*) FROM order_reviews UNION ALL
SELECT 'products',      COUNT(*) FROM products      UNION ALL
SELECT 'sellers',       COUNT(*) FROM sellers       UNION ALL
SELECT 'geolocation',   COUNT(*) FROM geolocation;
