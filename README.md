# Olist E-commerce: Product Analytics Deep Dive
### Diagnosing Growth Leaks in an E-commerce Marketplace

---

## 📌 Project Summary

Analysed **100K+ real orders** from Olist's Brazilian e-commerce marketplace using SQL to identify delivery failures, retention gaps, customer segments, and geographic demand patterns — producing **6 actionable product recommendations**, each tied to a measurable KPI.

> **Problem Statement:** GMV grew 40% but customer satisfaction scores are dropping and repeat purchase rates are low. Find what is broken in the product experience and prioritise what to fix first.

---

## 🛠️ Tools & Technologies

| Tool | Purpose |
|---|---|
| DB Browser for SQLite | Load and query the dataset |
| SQL (SQLite dialect) | All data analysis |
| Google Sheets / Excel | Visualise query outputs |
| Kaggle | Dataset source |

---

## 📂 Repository Structure

```
olist-product-analytics/
│
├── README.md                        ← You are here
│
├── sql/
│   ├── 00_setup.sql                 ← Database setup + table creation with PKs & FKs
│   ├── 01_delivery_vs_reviews.sql   ← Analysis 1: Delivery experience vs review scores
│   ├── 02_cohort_retention.sql      ← Analysis 2: Customer cohort retention
│   ├── 03_rfm_segmentation.sql      ← Analysis 3: RFM customer segmentation
│   ├── 04_category_performance.sql  ← Analysis 4: Category & product quality
│   ├── 05_payment_behaviour.sql     ← Analysis 5: Payment method & checkout friction
│   └── 06_geo_demand_analysis.sql   ← Analysis 6: Geographic demand & seller gaps
│
├── docs/
│   ├── schema.md                    ← Full data schema explanation (all 9 tables)
│   ├── findings.md                  ← Key findings from each analysis
│   └── recommendations.md          ← 6 product recommendations with KPIs
│
└── screenshots/                     ← Add your query output screenshots here
    └── .gitkeep
```

---

## 📊 The 6 Analyses

| # | Analysis | Business Question | Key Finding |
|---|---|---|---|
| 1 | Delivery Experience | Are late deliveries killing review scores? | Very late orders get avg 2.1 stars vs 4.3 for on-time — a 51% drop |
| 2 | Cohort Retention | How many customers return after first order? | Month-1 retention < 5% — critical loyalty gap |
| 3 | RFM Segmentation | Who are our most/least valuable customers? | 70–80% customers are one-time buyers; Champions spend 5x average |
| 4 | Category Performance | Which categories have the worst reviews? | Electronics & security categories drive highest bad review % |
| 5 | Payment Behaviour | Which payment method causes most cancellations? | Boleto cancellation rate 3–5x higher than credit card |
| 6 | Geographic Demand | Which regions are underserved? | Northern states have 2–3x longer delivery, 3x higher freight costs |

---

## 💡 Product Recommendations

| # | Recommendation | Metric | Expected Impact |
|---|---|---|---|
| 1 | Show worst-case delivery date at checkout for high-delay states | 1-star review rate | −30% 1-star reviews in target states |
| 2 | Post-delivery re-engagement flow — Day 7 notification + coupon | Month-1 retention | +5–8% repeat purchase rate |
| 3 | At-Risk customer reactivation campaign (dormant 90+ days) | Reactivation rate | 10–15% of at-risk users return |
| 4 | Flag categories with >20% bad reviews for seller quality audit | Category avg review | +0.3 avg score in flagged categories |
| 5 | "Pay Now, Get Delivered Faster" nudge for boleto users | Boleto cancellation rate | −20% boleto cancellations |
| 6 | Seller Opportunity Map — acquire sellers in high-demand, seller-sparse zones | Avg delivery days (North/NE) | −2 days avg delivery time |

---

## 🗂️ Dataset

**Source:** [Olist Brazilian E-commerce Dataset — Kaggle](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce)

| Table | Rows (approx) | Description |
|---|---|---|
| olist_customers_dataset | 99,441 | Customer info and location |
| olist_orders_dataset | 99,441 | Order lifecycle and timestamps |
| olist_order_items_dataset | 112,650 | Line items per order |
| olist_order_payments_dataset | 103,886 | Payment method and value |
| olist_order_reviews_dataset | 100,000 | Customer star ratings and comments |
| olist_products_dataset | 32,951 | Product attributes and category |
| olist_sellers_dataset | 3,095 | Seller location and info |
| olist_geolocation_dataset | 1,000,163 | Zip code to lat/lng mapping |
| product_category_name_translation | 71 | Portuguese to English category names |

> ⚠️ The CSV files are not included in this repo due to size. Download them directly from Kaggle using the link above.

---

## 🚀 How to Run This Project

1. Download the dataset from Kaggle (free account required)
2. Install [DB Browser for SQLite](https://sqlitebrowser.org/dl/) — free
3. Open DB Browser → New Database → name it `olist.db`
4. Import each CSV: File → Import → Table from CSV file (check "Column names in first row")
5. Open the Execute SQL tab
6. Run `sql/00_setup.sql` first to enable foreign keys
7. Run each analysis file in order (01 through 06)
8. Copy results to Google Sheets / Excel to visualise

---

## 👤 Author

**Priyanka**
M.Tech Geoinformatics | Aspiring Product Manager
[LinkedIn](#) · [GitHub](#)

---

## 📄 License

This project is for educational and portfolio purposes.
Dataset credit: [Olist](https://olist.com/) via Kaggle (CC BY-NC-SA 4.0)
