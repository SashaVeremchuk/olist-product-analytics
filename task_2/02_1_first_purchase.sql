CREATE OR REPLACE VIEW clean.v_user_cohorts AS
SELECT 
    c.customer_unique_id,
    MIN(o.purchase_ts) AS first_purchase_ts,
    DATE_TRUNC('month', MIN(o.purchase_ts))::date AS cohort_month
FROM clean.orders o
JOIN clean.customers c ON o.customer_id = c.customer_id
WHERE o.order_status = 'delivered'
GROUP BY c.customer_unique_id;
