WITH order_items_agg AS (
    -- Агрегируем стоимость товаров и доставки до уровня заказа
    SELECT 
        order_id,
        SUM(price) AS items_price,
        SUM(freight_value) AS freight_price,
        COUNT(order_item_id) AS items_cnt
    FROM clean.order_items
    GROUP BY order_id
),
orders_enriched AS (
    -- Собираем полную информацию по каждому заказу
    SELECT 
        o.order_id,
        DATE_TRUNC('month', o.purchase_ts)::date AS order_month,
        o.order_status,
        COALESCE(p.total_payment_value, 0) AS payment_value,
        COALESCE(oi.items_price, 0) AS items_price,
        COALESCE(oi.freight_price, 0) AS freight_price,
        COALESCE(oi.items_cnt, 0) AS items_cnt
    FROM clean.orders o
    LEFT JOIN clean.payments p ON o.order_id = p.order_id
    LEFT JOIN order_items_agg oi ON o.order_id = oi.order_id
),
monthly_metrics AS (
    -- Считаем помесячные агрегаты
    SELECT 
        order_month,
        -- Доставленные заказы
        COUNT(order_id) FILTER (WHERE order_status = 'delivered') AS delivered_orders,
        SUM(payment_value) FILTER (WHERE order_status = 'delivered') AS delivered_gmv,
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY payment_value) 
            FILTER (WHERE order_status = 'delivered') AS median_check_delivered,
        AVG(items_price) FILTER (WHERE order_status = 'delivered') AS avg_items_price,
        AVG(freight_price) FILTER (WHERE order_status = 'delivered') AS avg_freight_price,
        AVG(items_cnt) FILTER (WHERE order_status = 'delivered') AS avg_upt,
        -- Недоставленные / отмененные заказы
        COUNT(order_id) FILTER (WHERE order_status != 'delivered') AS undelivered_orders,
        SUM(payment_value) FILTER (WHERE order_status != 'delivered') AS undelivered_gmv
    FROM orders_enriched
    GROUP BY order_month
)
SELECT 
    order_month,
    delivered_orders,
    delivered_gmv,
    ROUND(delivered_gmv / NULLIF(delivered_orders, 0), 2) AS aov_delivered,
    ROUND(median_check_delivered::numeric, 2) AS median_check_delivered,
    ROUND(avg_items_price::numeric, 2) AS avg_items_price,
    ROUND(avg_freight_price::numeric, 2) AS avg_freight_price,
    ROUND(avg_upt::numeric, 2) AS avg_upt,
    -- Прирост заказов к предыдущему месяцу (MoM %)
    ROUND((delivered_orders - LAG(delivered_orders) OVER (ORDER BY order_month)) * 100.0 / 
          NULLIF(LAG(delivered_orders) OVER (ORDER BY order_month), 0), 1) AS orders_mom_pct,
    undelivered_orders,
    ROUND(undelivered_gmv / NULLIF(undelivered_orders, 0), 2) AS aov_undelivered,
    ROUND(undelivered_orders * 100.0 / NULLIF(delivered_orders + undelivered_orders, 0), 1) AS undelivered_share_pct
FROM monthly_metrics
ORDER BY order_month;
