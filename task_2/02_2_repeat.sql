-- 1. Создаём представление с последовательностью заказов каждого покупателя
CREATE OR REPLACE VIEW clean.v_user_orders_seq AS
WITH user_orders AS (
    SELECT 
        c.customer_unique_id,
        o.order_id,
        o.purchase_ts,
        DATE_TRUNC('month', o.purchase_ts)::date AS order_month,
        COALESCE(p.total_payment_value, 0) AS payment_value
    FROM clean.orders o
    JOIN clean.customers c ON o.customer_id = c.customer_id
    LEFT JOIN clean.payments p ON o.order_id = p.order_id
    WHERE o.order_status = 'delivered'
)
SELECT 
    uo.*,
    uc.cohort_month,
    -- Разница в календарных месяцах от первой покупки (месяц жизни когорты: 0, 1, 2...)
    (EXTRACT(YEAR FROM uo.order_month) - EXTRACT(YEAR FROM uc.cohort_month)) * 12 +
    (EXTRACT(MONTH FROM uo.order_month) - EXTRACT(MONTH FROM uc.cohort_month)) AS cohort_age_months,
    -- Порядковый номер заказа и время от предыдущего заказа
    ROW_NUMBER() OVER (PARTITION BY uo.customer_unique_id ORDER BY uo.purchase_ts) AS order_num,
    EXTRACT(EPOCH FROM (uo.purchase_ts - LAG(uo.purchase_ts) OVER (PARTITION BY uo.customer_unique_id ORDER BY uo.purchase_ts))) / 3600.0 AS hours_since_prev
FROM user_orders uo
JOIN clean.v_user_cohorts uc ON uo.customer_unique_id = uc.customer_unique_id;

-- 2. Сводка: повторные покупки с заказами в течение 24 часов и без них
WITH user_summary AS (
    SELECT 
        customer_unique_id,
        COUNT(order_id) AS total_orders,
        -- Считаем заказы, сделанные позже чем через 24 часа после предыдущего
        COUNT(order_id) FILTER (WHERE order_num = 1 OR hours_since_prev > 24) AS clean_orders_cnt,
        MIN(hours_since_prev / 24.0) FILTER (WHERE order_num = 2) AS days_to_second_all,
        MIN(hours_since_prev / 24.0) FILTER (WHERE order_num > 1 AND hours_since_prev > 24) AS days_to_second_clean
    FROM clean.v_user_orders_seq
    GROUP BY customer_unique_id
)
SELECT 
    COUNT(*) AS total_buyers,
    COUNT(*) FILTER (WHERE total_orders > 1) AS repeat_buyers_all,
    ROUND(COUNT(*) FILTER (WHERE total_orders > 1) * 100.0 / COUNT(*), 2) AS repeat_rate_all_pct,
    ROUND(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY days_to_second_all)::numeric, 1) AS median_days_all,
    COUNT(*) FILTER (WHERE clean_orders_cnt > 1) AS repeat_buyers_clean,
    ROUND(COUNT(*) FILTER (WHERE clean_orders_cnt > 1) * 100.0 / COUNT(*), 2) AS repeat_rate_clean_pct,
    ROUND(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY days_to_second_clean)::numeric, 1) AS median_days_clean
FROM user_summary;
