-- ============================================================================
-- 1. RAW TABLE INSPECTION & DATASET OVERVIEW
-- ============================================================================

-- Preview all rows from ecommerce_events (useful for quick ad-hoc checks)
SELECT *
FROM ecommerce_events;

-- High-level summary of volume, customer/session counts, purchase window,
-- loyalty tiers, order value metrics, and new vs. returning user counts
WITH summary_dataset AS (
    SELECT
        COUNT(*) AS total_records,
        COUNT(DISTINCT user_id) AS unique_customers,
        COUNT(DISTINCT session_id) AS unique_session_id,
        -- Earliest and latest timestamps specifically for completed purchases
        MIN(CASE WHEN event_type = 'purchase' THEN timestamp END) AS first_order_purchase,
        MAX(CASE WHEN event_type = 'purchase' THEN timestamp END) AS last_order_purchase,
        -- Loyalty tier breakdowns across all event rows
        COUNT(*) FILTER (WHERE loyalty_tier = 'gold') AS count_gold_tier,
        COUNT(*) FILTER (WHERE loyalty_tier = 'silver') AS count_silver_tier,
        COUNT(*) FILTER (WHERE loyalty_tier IN ('UNKNOWN', 'none')) AS none_tiers,
        -- Order revenue metrics (order_value holds actual order amounts on purchases)
        COUNT(*) FILTER (WHERE order_value IS NOT NULL) AS buyers_purchased,
        -- Note: price is rarely populated on purchase events; verify if cart item prices live elsewhere
        SUM(price) FILTER (WHERE event_type != 'purchase' AND event_type = 'add_to_cart') AS price_not_purchased,
        SUM(order_value) FILTER (WHERE order_value IS NOT NULL) AS total_revenue_in_pesos,
        MAX(order_value) FILTER (WHERE order_value IS NOT NULL) AS max_purchase,
        MIN(order_value) FILTER (WHERE order_value IS NOT NULL) AS min_purchase,
        ROUND(AVG(order_value), 2) AS avg_order_value,
        -- User type counts (COUNT(column) ignores NULLs)
        COUNT(user_type) FILTER (WHERE user_type = 'new') AS count_new_user_type,
        COUNT(user_type) FILTER (WHERE user_type = 'returning') AS count_returning_user_type
    FROM ecommerce_events
)
SELECT *
FROM summary_dataset;


-- ============================================================================
-- 2. REVENUE BY CITY (TRAILING 30 DAYS) & ID COMPLETENESS CHECK
-- ============================================================================

-- Total revenue per city within the last 30 days relative to CURRENT_DATE
-- (Tip: if analyzing a static/historical dataset window, anchor to MAX(timestamp) instead)
SELECT
    city,
    SUM(order_value) FILTER (WHERE order_value IS NOT NULL) AS total_revenue_in_pesos
FROM ecommerce_events
WHERE timestamp >= CURRENT_DATE - INTERVAL '30 days'
  AND timestamp <= CURRENT_DATE
GROUP BY city
ORDER BY total_revenue_in_pesos;

-- Check for missing user_id or session_id values that could affect joins or session funnels
WITH missing_ids AS (
    SELECT
        COUNT(*) FILTER (WHERE user_id IS NULL) AS missing_user_id,
        COUNT(*) FILTER (WHERE session_id IS NULL) AS missing_session_id
    FROM ecommerce_events
)
SELECT *
FROM missing_ids;


-- ============================================================================
-- 3. FUNNEL STAGE COUNTS & CONVERSION RATES (OVERALL & MONTHLY)
-- ============================================================================

-- Overall distinct session counts across each stage of the e-commerce funnel
WITH funnel_stages_session_via_session AS (
    SELECT
        COUNT(DISTINCT CASE WHEN event_type = 'session_start' THEN session_id END) AS stage_one_session_start,
        COUNT(DISTINCT CASE WHEN event_type = 'page_view' THEN session_id END) AS stage_one_page_view,
        COUNT(DISTINCT CASE WHEN event_type = 'search' THEN session_id END) AS stage_one_search,
        COUNT(DISTINCT CASE WHEN event_type = 'product_view' THEN session_id END) AS stage_two_product_view,
        COUNT(DISTINCT CASE WHEN event_type = 'add_to_cart' THEN session_id END) AS stage_three_add_to_cart,
        COUNT(DISTINCT CASE WHEN event_type = 'begin_checkout' THEN session_id END) AS stage_four_begin_checkout,
        COUNT(DISTINCT CASE WHEN event_type = 'add_shipping_info' THEN session_id END) AS stage_five_add_shipping_info,
        COUNT(DISTINCT CASE WHEN event_type = 'add_payment_info' THEN session_id END) AS stage_six_add_payment_info,
        COUNT(DISTINCT CASE WHEN event_type = 'purchase' THEN session_id END) AS stage_seven_purchase
    FROM ecommerce_events
    WHERE session_id IS NOT NULL
),
formatted_funnel_stages AS (
    SELECT
        stage_one_session_start,
        stage_one_page_view,
        stage_one_search,
        stage_two_product_view,
        stage_three_add_to_cart,
        stage_four_begin_checkout,
        stage_five_add_shipping_info,
        stage_six_add_payment_info,
        stage_seven_purchase
    FROM funnel_stages_session_via_session
)
SELECT *
FROM formatted_funnel_stages;

-- Overall step-to-step and end-to-end conversion rates (%)
-- NULLIF(..., 0) prevents division-by-zero errors
WITH funnel_stages_session_via_session AS (
    SELECT
        COUNT(DISTINCT CASE WHEN event_type = 'session_start' THEN session_id END) AS stage_one_session_start,
        COUNT(DISTINCT CASE WHEN event_type = 'page_view' THEN session_id END) AS stage_one_page_view,
        COUNT(DISTINCT CASE WHEN event_type = 'search' THEN session_id END) AS stage_one_search,
        COUNT(DISTINCT CASE WHEN event_type = 'product_view' THEN session_id END) AS stage_two_product_view,
        COUNT(DISTINCT CASE WHEN event_type = 'add_to_cart' THEN session_id END) AS stage_three_add_to_cart,
        COUNT(DISTINCT CASE WHEN event_type = 'begin_checkout' THEN session_id END) AS stage_four_begin_checkout,
        COUNT(DISTINCT CASE WHEN event_type = 'add_shipping_info' THEN session_id END) AS stage_five_add_shipping_info,
        COUNT(DISTINCT CASE WHEN event_type = 'add_payment_info' THEN session_id END) AS stage_six_add_payment_info,
        COUNT(DISTINCT CASE WHEN event_type = 'purchase' THEN session_id END) AS stage_seven_purchase
    FROM ecommerce_events
    WHERE session_id IS NOT NULL
),
conversion_rate AS (
    SELECT
        ROUND(stage_two_product_view::numeric / NULLIF(stage_one_session_start, 0) * 100, 2) AS stage_one_session_start_to_stage_two,
        ROUND(stage_two_product_view::numeric / NULLIF(stage_one_page_view, 0) * 100, 2) AS stage_one_page_view_to_stage_two,
        ROUND(stage_two_product_view::numeric / NULLIF(stage_one_search, 0) * 100, 2) AS stage_one_search_to_stage_two,
        ROUND(stage_three_add_to_cart::numeric / NULLIF(stage_two_product_view, 0) * 100, 2) AS stage_two_to_stage_three,
        ROUND(stage_four_begin_checkout::numeric / NULLIF(stage_three_add_to_cart, 0) * 100, 2) AS stage_three_to_stage_four,
        -- Values > 100% reflect sessions entering add_shipping_info without a logged begin_checkout
        ROUND(stage_five_add_shipping_info::numeric / NULLIF(stage_four_begin_checkout, 0) * 100, 2) AS stage_four_to_stage_five,
        ROUND(stage_six_add_payment_info::numeric / NULLIF(stage_five_add_shipping_info, 0) * 100, 2) AS stage_five_to_stage_six,
        ROUND(stage_seven_purchase::numeric / NULLIF(stage_six_add_payment_info, 0) * 100, 2) AS stage_six_to_stage_seven,
        ROUND(stage_seven_purchase::numeric / NULLIF(stage_one_session_start, 0) * 100, 2) AS start_to_purchase_pct
    FROM funnel_stages_session_via_session
)
SELECT *
FROM conversion_rate;

-- Monthly funnel conversion rates grouped by truncated month
WITH funnel_stages_session_via_session AS (
    SELECT
        DATE_TRUNC('month', timestamp) AS month,
        COUNT(DISTINCT CASE WHEN event_type = 'session_start' THEN session_id END) AS stage_one_session_start,
        COUNT(DISTINCT CASE WHEN event_type = 'page_view' THEN session_id END) AS stage_one_page_view,
        COUNT(DISTINCT CASE WHEN event_type = 'search' THEN session_id END) AS stage_one_search,
        COUNT(DISTINCT CASE WHEN event_type = 'product_view' THEN session_id END) AS stage_two_product_view,
        COUNT(DISTINCT CASE WHEN event_type = 'add_to_cart' THEN session_id END) AS stage_three_add_to_cart,
        COUNT(DISTINCT CASE WHEN event_type = 'begin_checkout' THEN session_id END) AS stage_four_begin_checkout,
        COUNT(DISTINCT CASE WHEN event_type = 'add_shipping_info' THEN session_id END) AS stage_five_add_shipping_info,
        COUNT(DISTINCT CASE WHEN event_type = 'add_payment_info' THEN session_id END) AS stage_six_add_payment_info,
        COUNT(DISTINCT CASE WHEN event_type = 'purchase' THEN session_id END) AS stage_seven_purchase
    FROM ecommerce_events
    WHERE session_id IS NOT NULL
    GROUP BY month
),
conversion_rate AS (
    SELECT
        month,
        ROUND(stage_two_product_view::numeric / NULLIF(stage_one_session_start, 0) * 100, 2) AS stage_one_session_start_to_stage_two,
        ROUND(stage_two_product_view::numeric / NULLIF(stage_one_page_view, 0) * 100, 2) AS stage_one_page_view_to_stage_two,
        ROUND(stage_two_product_view::numeric / NULLIF(stage_one_search, 0) * 100, 2) AS stage_one_search_to_stage_two,
        ROUND(stage_three_add_to_cart::numeric / NULLIF(stage_two_product_view, 0) * 100, 2) AS stage_two_to_stage_three,
        ROUND(stage_four_begin_checkout::numeric / NULLIF(stage_three_add_to_cart, 0) * 100, 2) AS stage_three_to_stage_four,
        ROUND(stage_five_add_shipping_info::numeric / NULLIF(stage_four_begin_checkout, 0) * 100, 2) AS stage_four_to_stage_five,
        ROUND(stage_six_add_payment_info::numeric / NULLIF(stage_five_add_shipping_info, 0) * 100, 2) AS stage_five_to_stage_six,
        ROUND(stage_seven_purchase::numeric / NULLIF(stage_six_add_payment_info, 0) * 100, 2) AS stage_six_to_stage_seven,
        ROUND(stage_seven_purchase::numeric / NULLIF(stage_one_session_start, 0) * 100, 2) AS start_to_purchase_pct
    FROM funnel_stages_session_via_session
)
SELECT *
FROM conversion_rate
ORDER BY month;


-- ============================================================================
-- 4. TRAFFIC SOURCE FUNNEL & CONVERSION PERFORMANCE
-- ============================================================================

-- Raw funnel stage counts broken down by traffic_source
WITH funnel_sources AS (
    SELECT
        traffic_source,
        COUNT(DISTINCT CASE WHEN event_type = 'session_start' THEN session_id END) AS stage_one_session_start,
        COUNT(DISTINCT CASE WHEN event_type = 'page_view' THEN session_id END) AS stage_one_page_view,
        COUNT(DISTINCT CASE WHEN event_type = 'search' THEN session_id END) AS stage_one_search,
        COUNT(DISTINCT CASE WHEN event_type = 'product_view' THEN session_id END) AS stage_two_product_view,
        COUNT(DISTINCT CASE WHEN event_type = 'add_to_cart' THEN session_id END) AS stage_three_add_to_cart,
        COUNT(DISTINCT CASE WHEN event_type = 'begin_checkout' THEN session_id END) AS stage_four_begin_checkout,
        COUNT(DISTINCT CASE WHEN event_type = 'add_shipping_info' THEN session_id END) AS stage_five_add_shipping_info,
        COUNT(DISTINCT CASE WHEN event_type = 'add_payment_info' THEN session_id END) AS stage_six_add_payment_info,
        COUNT(DISTINCT CASE WHEN event_type = 'purchase' THEN session_id END) AS stage_seven_purchase
    FROM ecommerce_events
    GROUP BY traffic_source
)
SELECT *
FROM funnel_sources;

-- Step-by-step and overall conversion rates by traffic_source, ranked by overall conversion
WITH funnel_sources_via_pct AS (
    SELECT
        traffic_source,
        COUNT(DISTINCT session_id) FILTER (WHERE event_type = 'session_start') AS stage_one_session_start,
        COUNT(DISTINCT session_id) FILTER (WHERE event_type = 'page_view') AS stage_one_page_view,
        COUNT(DISTINCT session_id) FILTER (WHERE event_type = 'search') AS stage_one_search,
        COUNT(DISTINCT session_id) FILTER (WHERE event_type = 'product_view') AS stage_two_product_view,
        COUNT(DISTINCT session_id) FILTER (WHERE event_type = 'add_to_cart') AS stage_three_add_to_cart,
        COUNT(DISTINCT session_id) FILTER (WHERE event_type = 'begin_checkout') AS stage_four_begin_checkout,
        COUNT(DISTINCT session_id) FILTER (WHERE event_type = 'add_shipping_info') AS stage_five_add_shipping_info,
        COUNT(DISTINCT session_id) FILTER (WHERE event_type = 'add_payment_info') AS stage_six_add_payment_info,
        COUNT(DISTINCT session_id) FILTER (WHERE event_type = 'purchase') AS stage_seven_purchase
    FROM ecommerce_events
    GROUP BY traffic_source
),
conversion_rate AS (
    SELECT
        traffic_source,
        stage_one_session_start,
        stage_two_product_view,
        stage_three_add_to_cart,
        stage_four_begin_checkout,
        stage_five_add_shipping_info,
        stage_six_add_payment_info,
        stage_seven_purchase,
        ROUND(stage_two_product_view::numeric / NULLIF(stage_one_session_start, 0) * 100, 2) AS start_to_product_view_pct,
        ROUND(stage_three_add_to_cart::numeric / NULLIF(stage_two_product_view, 0) * 100, 2) AS product_view_to_cart_pct,
        ROUND(stage_four_begin_checkout::numeric / NULLIF(stage_three_add_to_cart, 0) * 100, 2) AS cart_to_checkout_pct,
        ROUND(stage_five_add_shipping_info::numeric / NULLIF(stage_four_begin_checkout, 0) * 100, 2) AS checkout_to_shipping_pct,
        ROUND(stage_six_add_payment_info::numeric / NULLIF(stage_five_add_shipping_info, 0) * 100, 2) AS shipping_to_payment_pct,
        ROUND(stage_seven_purchase::numeric / NULLIF(stage_six_add_payment_info, 0) * 100, 2) AS payment_to_purchase_pct,
        ROUND(stage_seven_purchase::numeric / NULLIF(stage_one_session_start, 0) * 100, 2) AS overall_conversion_pct
    FROM funnel_sources_via_pct
)
SELECT
    traffic_source,
    stage_one_session_start,
    stage_seven_purchase,
    overall_conversion_pct
FROM conversion_rate
ORDER BY overall_conversion_pct DESC;


-- ============================================================================
-- 5. MONTHLY FUNNEL VOLUME, LOYALTY REVENUE & TOP-3 CATEGORY RANKINGS
-- ============================================================================

-- Monthly session counts per funnel stage
SELECT
    DATE_TRUNC('month', timestamp) AS month,
    COUNT(DISTINCT CASE WHEN event_type = 'session_start' THEN session_id END) AS stage_one_session_start,
    COUNT(DISTINCT CASE WHEN event_type = 'page_view' THEN session_id END) AS stage_one_page_view,
    COUNT(DISTINCT CASE WHEN event_type = 'search' THEN session_id END) AS stage_one_search,
    COUNT(DISTINCT CASE WHEN event_type = 'product_view' THEN session_id END) AS stage_two_product_view,
    COUNT(DISTINCT CASE WHEN event_type = 'add_to_cart' THEN session_id END) AS stage_three_add_to_cart,
    COUNT(DISTINCT CASE WHEN event_type = 'begin_checkout' THEN session_id END) AS stage_four_begin_checkout,
    COUNT(DISTINCT CASE WHEN event_type = 'add_shipping_info' THEN session_id END) AS stage_five_add_shipping_info,
    COUNT(DISTINCT CASE WHEN event_type = 'add_payment_info' THEN session_id END) AS stage_six_add_payment_info,
    COUNT(DISTINCT CASE WHEN event_type = 'purchase' THEN session_id END) AS stage_seven_purchase
FROM ecommerce_events
GROUP BY month
ORDER BY month;

-- Monthly order_value revenue split across gold and silver loyalty tiers
SELECT
    DATE_TRUNC('month', timestamp) AS month,
    SUM(order_value) FILTER (WHERE loyalty_tier = 'gold') AS revenue_gold_tier,
    SUM(order_value) FILTER (WHERE loyalty_tier = 'silver') AS revenue_silver_tier
FROM ecommerce_events
GROUP BY month
ORDER BY month DESC;

-- Top 3 categories per month ranked by total order_value revenue (with purchase count tie-breaker)
WITH monthly_category_perf AS (
    SELECT
        DATE_TRUNC('month', timestamp) AS month,
        category,
        COUNT(*) AS total_purchases,
        SUM(COALESCE(order_value, 0)) AS total_revenue
    FROM ecommerce_events
    WHERE event_type = 'purchase'
      AND category IS NOT NULL
    GROUP BY 1, 2
),
ranked AS (
    SELECT
        month,
        category,
        total_purchases,
        total_revenue,
        DENSE_RANK() OVER (
            PARTITION BY month
            ORDER BY total_revenue DESC, total_purchases DESC
        ) AS rank_category
    FROM monthly_category_perf
)
SELECT
    month,
    category,
    total_purchases,
    total_revenue,
    rank_category
FROM ranked
WHERE rank_category <= 3
ORDER BY month DESC, rank_category;


-- ============================================================================
-- 6. SESSION DURATION & STEP-SKIPPING DIAGNOSTICS (BEGIN_CHECKOUT BYPASS)
-- ============================================================================

-- Identify sessions whose first-to-last event span exceeds 1 hour (ordered longest first)
SELECT
    session_id,
    MIN(timestamp) AS first_event_at,
    MAX(timestamp) AS last_event_at,
    MAX(timestamp) - MIN(timestamp) AS session_span
FROM ecommerce_events
GROUP BY session_id
HAVING MAX(timestamp) - MIN(timestamp) > INTERVAL '1 hour'
ORDER BY session_span DESC
LIMIT 15;

-- Inspect full chronological event logs for sessions that logged add_shipping_info
-- without any begin_checkout event (helps verify express/direct checkout flows)
WITH shipping_sessions AS (
    SELECT DISTINCT session_id
    FROM ecommerce_events
    WHERE event_type = 'add_shipping_info'
),
checkout_sessions AS (
    SELECT DISTINCT session_id
    FROM ecommerce_events
    WHERE event_type = 'begin_checkout'
)
SELECT
    e.session_id,
    e.event_type,
    e.timestamp
FROM ecommerce_events e
JOIN shipping_sessions s
    ON e.session_id = s.session_id
LEFT JOIN checkout_sessions c
    ON e.session_id = c.session_id
WHERE c.session_id IS NULL
ORDER BY e.session_id, e.timestamp;