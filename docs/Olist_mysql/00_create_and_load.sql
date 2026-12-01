-- ============================================================
-- FILE: 00_create_and_load.sql
-- PURPOSE: Build the whole olist database in MySQL 8.0, in one run.
--   Step 1  Create the database and 9 tables (types, PKs, FKs)
--   Step 2  Bulk-load the 9 Kaggle CSVs with LOAD DATA LOCAL INFILE
--   Step 3  Add indexes on the columns the analyses join and filter on
--   Step 4  Check every table's row count against the expected number
--
-- BEFORE RUNNING:
--   1. Put the 9 CSVs in one folder.
--   2. Find-and-replace  C:/olist/data/  with YOUR folder path
--      (forward slashes, keep the final /). Mac example: /Users/priyanka/olist/data/
--   3. Make sure local_infile is enabled (see README / guide).
-- Safe to re-run: it drops and rebuilds everything.
-- ============================================================

DROP DATABASE IF EXISTS olist;
CREATE DATABASE olist CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE olist;

-- ── STEP 1: TABLES (parents first, so foreign keys can point at them) ──

CREATE TABLE customers (
    customer_id              CHAR(32)     NOT NULL,   -- new id for EVERY order
    customer_unique_id       CHAR(32)     NOT NULL,   -- the real person
    customer_zip_code_prefix CHAR(5),                 -- text, keeps leading zeros
    customer_city            VARCHAR(100),
    customer_state           CHAR(2),
    PRIMARY KEY (customer_id)
);

CREATE TABLE sellers (
    seller_id              CHAR(32) NOT NULL,
    seller_zip_code_prefix CHAR(5),
    seller_city            VARCHAR(100),
    seller_state           CHAR(2),
    PRIMARY KEY (seller_id)
);

CREATE TABLE category_translation (
    product_category_name         VARCHAR(100) NOT NULL,
    product_category_name_english VARCHAR(100),
    PRIMARY KEY (product_category_name)
);

-- No FK to category_translation: 2 categories have no English name,
-- so an FK would reject real products. We LEFT JOIN instead.
CREATE TABLE products (
    product_id                 CHAR(32) NOT NULL,
    product_category_name      VARCHAR(100),
    product_name_length        INT,
    product_description_length INT,
    product_photos_qty         INT,
    product_weight_g           INT,
    product_length_cm          INT,
    product_height_cm          INT,
    product_width_cm           INT,
    PRIMARY KEY (product_id)
);

CREATE TABLE orders (
    order_id                      CHAR(32)    NOT NULL,
    customer_id                   CHAR(32)    NOT NULL,
    order_status                  VARCHAR(20) NOT NULL,
    order_purchase_timestamp      DATETIME    NOT NULL,
    order_approved_at             DATETIME,
    order_delivered_carrier_date  DATETIME,
    order_delivered_customer_date DATETIME,
    order_estimated_delivery_date DATETIME,
    PRIMARY KEY (order_id),
    FOREIGN KEY (customer_id) REFERENCES customers (customer_id)
);

CREATE TABLE order_items (
    order_id            CHAR(32)      NOT NULL,
    order_item_id       SMALLINT      NOT NULL,   -- 1, 2, 3... within the order
    product_id          CHAR(32)      NOT NULL,
    seller_id           CHAR(32)      NOT NULL,
    shipping_limit_date DATETIME,
    price               DECIMAL(10,2) NOT NULL,   -- money: DECIMAL, never FLOAT
    freight_value       DECIMAL(10,2) NOT NULL,
    PRIMARY KEY (order_id, order_item_id),
    FOREIGN KEY (order_id)   REFERENCES orders   (order_id),
    FOREIGN KEY (product_id) REFERENCES products (product_id),
    FOREIGN KEY (seller_id)  REFERENCES sellers  (seller_id)
);

CREATE TABLE order_payments (
    order_id             CHAR(32)      NOT NULL,
    payment_sequential   SMALLINT      NOT NULL,  -- an order can be paid in parts
    payment_type         VARCHAR(20)   NOT NULL,
    payment_installments SMALLINT      NOT NULL,
    payment_value        DECIMAL(10,2) NOT NULL,
    PRIMARY KEY (order_id, payment_sequential),
    FOREIGN KEY (order_id) REFERENCES orders (order_id)
);

-- review_id alone repeats across orders, so the key is (review_id, order_id)
CREATE TABLE order_reviews (
    review_id               CHAR(32) NOT NULL,
    order_id                CHAR(32) NOT NULL,
    review_score            TINYINT  NOT NULL,
    review_comment_title    VARCHAR(255),
    review_comment_message  TEXT,
    review_creation_date    DATETIME,
    review_answer_timestamp DATETIME,
    PRIMARY KEY (review_id, order_id),
    FOREIGN KEY (order_id) REFERENCES orders (order_id)
);

-- Many lat/lng points per zip, so no primary key
CREATE TABLE geolocation (
    geolocation_zip_code_prefix CHAR(5),
    geolocation_lat             DOUBLE,
    geolocation_lng             DOUBLE,
    geolocation_city            VARCHAR(100),
    geolocation_state           CHAR(2)
);

-- ── STEP 2: LOAD THE CSVs ───────────────────────────────────────────
-- Same pattern for every file:
--   ENCLOSED BY '"'   values may be in double quotes
--   ESCAPED BY ''     treat backslashes as plain text (some review comments
--                     contain \ ; without this two rows silently merge)
--   IGNORE 1 LINES    skip the header row
--   @variables + NULLIF(x,'')  blank cells become NULL (strict mode rejects
--                     '' in DATETIME / INT columns)
--   REPLACE(@last, '\r', '')   strips Windows line endings, if any

LOAD DATA LOCAL INFILE 'C:/olist/data/olist_customers_dataset.csv'
INTO TABLE customers
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' ESCAPED BY ''
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(customer_id, customer_unique_id, customer_zip_code_prefix, customer_city, @state)
SET customer_state = NULLIF(REPLACE(@state, '\r', ''), '');

LOAD DATA LOCAL INFILE 'C:/olist/data/olist_sellers_dataset.csv'
INTO TABLE sellers
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' ESCAPED BY ''
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(seller_id, seller_zip_code_prefix, seller_city, @state)
SET seller_state = NULLIF(REPLACE(@state, '\r', ''), '');

LOAD DATA LOCAL INFILE 'C:/olist/data/product_category_name_translation.csv'
INTO TABLE category_translation
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' ESCAPED BY ''
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(product_category_name, @eng)
SET product_category_name_english = NULLIF(REPLACE(@eng, '\r', ''), '');

LOAD DATA LOCAL INFILE 'C:/olist/data/olist_products_dataset.csv'
INTO TABLE products
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' ESCAPED BY ''
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(product_id, @cat, @name_len, @desc_len, @photos, @weight, @len, @height, @width)
SET product_category_name      = NULLIF(@cat, ''),
    product_name_length        = NULLIF(@name_len, ''),
    product_description_length = NULLIF(@desc_len, ''),
    product_photos_qty         = NULLIF(@photos, ''),
    product_weight_g           = NULLIF(@weight, ''),
    product_length_cm          = NULLIF(@len, ''),
    product_height_cm          = NULLIF(@height, ''),
    product_width_cm           = NULLIF(REPLACE(@width, '\r', ''), '');

LOAD DATA LOCAL INFILE 'C:/olist/data/olist_orders_dataset.csv'
INTO TABLE orders
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' ESCAPED BY ''
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(order_id, customer_id, order_status, order_purchase_timestamp,
 @approved, @carrier, @delivered, @estimated)
SET order_approved_at             = NULLIF(@approved, ''),
    order_delivered_carrier_date  = NULLIF(@carrier, ''),
    order_delivered_customer_date = NULLIF(@delivered, ''),
    order_estimated_delivery_date = NULLIF(REPLACE(@estimated, '\r', ''), '');

LOAD DATA LOCAL INFILE 'C:/olist/data/olist_order_items_dataset.csv'
INTO TABLE order_items
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' ESCAPED BY ''
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(order_id, order_item_id, product_id, seller_id, shipping_limit_date, price, @freight)
SET freight_value = REPLACE(@freight, '\r', '');

LOAD DATA LOCAL INFILE 'C:/olist/data/olist_order_payments_dataset.csv'
INTO TABLE order_payments
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' ESCAPED BY ''
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(order_id, payment_sequential, payment_type, payment_installments, @value)
SET payment_value = REPLACE(@value, '\r', '');

LOAD DATA LOCAL INFILE 'C:/olist/data/olist_order_reviews_dataset.csv'
INTO TABLE order_reviews
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' ESCAPED BY ''
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(review_id, order_id, review_score, @title, @message, @created, @answered)
SET review_comment_title    = NULLIF(@title, ''),
    review_comment_message  = NULLIF(@message, ''),
    review_creation_date    = NULLIF(@created, ''),
    review_answer_timestamp = NULLIF(REPLACE(@answered, '\r', ''), '');

LOAD DATA LOCAL INFILE 'C:/olist/data/olist_geolocation_dataset.csv'
INTO TABLE geolocation
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' ESCAPED BY ''
LINES TERMINATED BY '\n'
IGNORE 1 LINES
(geolocation_zip_code_prefix, geolocation_lat, geolocation_lng, geolocation_city, @state)
SET geolocation_state = NULLIF(REPLACE(@state, '\r', ''), '');

-- ── STEP 3: INDEXES (PKs and FKs are indexed automatically) ───────────

CREATE INDEX idx_customers_unique ON customers (customer_unique_id);
CREATE INDEX idx_customers_state  ON customers (customer_state);
CREATE INDEX idx_customers_zip    ON customers (customer_zip_code_prefix);
CREATE INDEX idx_sellers_state    ON sellers (seller_state);
CREATE INDEX idx_sellers_zip      ON sellers (seller_zip_code_prefix);
CREATE INDEX idx_orders_status    ON orders (order_status);
CREATE INDEX idx_orders_purchase  ON orders (order_purchase_timestamp);
CREATE INDEX idx_products_cat     ON products (product_category_name);
CREATE INDEX idx_geo_zip          ON geolocation (geolocation_zip_code_prefix);

-- ── STEP 4: ROW-COUNT CHECK (every row should say OK) ────────────────
-- order_reviews: 100,000 in the original Kaggle file. Kaggle's newer
-- version has 99,224 (duplicates removed). Either is a correct load.

SELECT 'customers' AS table_name, COUNT(*) AS row_count, 99441 AS expected FROM customers
UNION ALL SELECT 'orders',               COUNT(*),   99441 FROM orders
UNION ALL SELECT 'order_items',          COUNT(*),  112650 FROM order_items
UNION ALL SELECT 'order_payments',       COUNT(*),  103886 FROM order_payments
UNION ALL SELECT 'order_reviews',        COUNT(*),  100000 FROM order_reviews
UNION ALL SELECT 'products',             COUNT(*),   32951 FROM products
UNION ALL SELECT 'sellers',              COUNT(*),    3095 FROM sellers
UNION ALL SELECT 'geolocation',          COUNT(*), 1000163 FROM geolocation
UNION ALL SELECT 'category_translation', COUNT(*),      71 FROM category_translation;
