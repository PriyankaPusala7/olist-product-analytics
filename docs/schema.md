# Data Schema — Olist E-commerce Dataset

## Overview

9 tables · 100K+ rows · Data period: 2016–2018 · Source: Kaggle

---

## Table Relationships (Primary Key → Foreign Key)

| Relationship | Join Condition |
|---|---|
| customers → orders | customers.customer_id = orders.customer_id |
| orders → order_items | orders.order_id = order_items.order_id |
| orders → order_payments | orders.order_id = order_payments.order_id |
| orders → order_reviews | orders.order_id = order_reviews.order_id |
| products → order_items | products.product_id = order_items.product_id |
| sellers → order_items | sellers.seller_id = order_items.seller_id |
| products → translation | products.product_category_name = translation.product_category_name |
| customers → geolocation | customers.customer_zip_code_prefix = geolocation.geolocation_zip_code_prefix |
| sellers → geolocation | sellers.seller_zip_code_prefix = geolocation.geolocation_zip_code_prefix |

---

## Key Notes for Analysis

- Use `customer_unique_id` (not `customer_id`) for retention and repeat purchase analysis
- The `geolocation` table has multiple lat/lng rows per zip — always use `AVG(lat), AVG(lng)`
- Filter `order_status = 'delivered'` for most delivery analyses
- Exclude `order_status IN ('canceled', 'unavailable')` for retention/RFM
- LEFT JOIN the translation table so products without translations aren't dropped
