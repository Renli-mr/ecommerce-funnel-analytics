# E-Commerce Funnel & Revenue Analytics

End-to-end analysis of a synthetically generated e-commerce event log using **Python** (`pandas`, `numpy`) for data cleaning and **PostgreSQL** for funnel modeling, revenue/customer metrics, traffic-source conversion analysis, and event-instrumentation checks.

> **AI Usage & Data Disclosure:** I used AI to generate the synthetic dataset to mimic realistic e-commerce event logs, as well as to ASSIST in exploring insights, structuring recommendations, and drafting documentation. All SQL queries, data cleaning steps, and reported figures were executed and verified directly against the underlying dataset.

## Repository Contents

* `Clean_commerce_data_final.ipynb` — Python data cleaning, type/timestamp standardization, and category normalization (`15,093` raw rows cleaned down to `11,284` records). *(Note: update the local file path if running outside the original machine.)*
* `Ecommerce.Analytics.sql` — PostgreSQL queries for dataset summary statistics, multi-stage session funnel conversion, traffic-source performance, and event-ordering audits.
* `Key Findings and Recommendations (1).docx` — Executive summary of headline metrics, funnel bottlenecks, channel disparities, and actionable recommendations.
* `ecommerce_funnel_messy.csv` — Raw AI-generated event dataset.
* `cleaned_ecommerce_data_v6.csv` — Cleaned dataset used for SQL analysis.

## Headline Metrics

* **Realized Revenue:** **₱117,453.16** across purchases with a recorded `order_value` (`281` order records across `758` unique customers; average order value **₱4,179.83**, min **₱0.01**, max **₱45,039.00**).
* **Active Purchase Window:** **2026-02-08** to **2026-11-10** (~9 months, averaging ~₱13,050/month, with heavy traffic around August–October).
* **Uncaptured Cart Value:** **₱1,815,530.00** in non-purchased `add_to_cart` value.
* **Overall Session Funnel Conversion:** **13.11%** (**293** unique sessions reaching `purchase` out of **2,235** starting sessions).

*(Metric note: `758` is total unique `user_id`s across all events, `281` is event rows with non-null `order_value` used for revenue metrics, and `293` is distinct sessions with a `purchase` event.)*

## Key Findings

* **High Uncaptured Cart Value:** Unpurchased `add_to_cart` value (`₱1,815,530.00`) is more than 15× realized revenue (`₱117,453.16`). Recovering even 5%–10% (`₱90,777–₱181,553`) would roughly match or exceed current revenue.
* **Funnel Drop-Offs & Tracking Quirks:** The steepest drop-offs occur between `product_view` and `add_to_cart` (**33.50%**, `1,621` to `543`) and `add_to_cart` to `begin_checkout` (**58.75%**, `543` to `319`), while late checkout steps convert strongly (`90.96%` shipping-to-payment; `97.02%` payment-to-purchase). Event counts also show instrumentation quirks—`page_view` (`2,259`) slightly exceeds `session_start` (`2,235`), and `add_shipping_info` (`332`) exceeds `begin_checkout` (`319`, `104.08%`).
* **Channel Efficiency vs. Volume Gap:** Conversion varies by more than 6× across channels—led by `email` (**30.28%**, `66/218` sessions), `direct` (**18.03%**), and `google_organic` (**13.36%**). Meanwhile, organic social (`facebook_organic` at **5.73%**, `instagram` at **4.95%**, and `tiktok` at **4.68%**) drives `620` sessions with low purchase completion.

## Recommendations

* **Recover Abandoned Carts:** Add clearer shipping/pricing details earlier and test cart-to-checkout nudges or reminders to capture part of the `₱1,815,530` unpurchased cart value.
* **Boost Product-to-Cart Conversion:** Improve product-page clarity and visual/value cues where `66.5%` of `product_view` sessions drop off before `add_to_cart`.
* **Double Down on High-Intent Channels & Fix Social Gaps:** Lean into `email` (`30.28%` conversion) and `direct`/`google_organic` while aligning landing pages for organic social (`facebook_organic`, `instagram`, `tiktok`) where traffic is high but conversion is `4.68%–5.73%`.
* **Fix Event Tracking Quirks:** Audit `session_start`, `begin_checkout`, and `add_shipping_info` triggers so checkout/session counts don't fire out of sequence or exceed upstream stages.
```[cite: 1, 2, 3, 4, 5]

You can copy and paste this straight into GitHub's **Add a README** editor once your 5 files are pushed. Let me know if you want to adjust how the AI disclosure is phrased!
