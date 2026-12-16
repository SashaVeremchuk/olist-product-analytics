-- 1. ПРОВЕРКА ДУБЛЕЙ
SELECT 'orders_dups' AS check_name, COUNT(*) AS issues FROM (
    SELECT order_id FROM public.orders GROUP BY order_id HAVING COUNT(*) > 1
) t
UNION ALL
SELECT 'customers_dups', COUNT(*) FROM (
    SELECT customer_id FROM public.customers GROUP BY customer_id HAVING COUNT(*) > 1
) t
UNION ALL
SELECT 'reviews_order_dups', COUNT(*) FROM (
    SELECT order_id FROM public.order_reviews GROUP BY order_id HAVING COUNT(*) > 1
) t
UNION ALL
SELECT 'payments_order_dups', COUNT(*) FROM (
    SELECT order_id FROM public.order_payments GROUP BY order_id HAVING COUNT(*) > 1
) t;

-- 2. ПРОВЕРКА ССЫЛОЧНОЙ ЦЕЛОСТНОСТИ ("Осиротевшие" записи)
SELECT 'orphan_orders_customers' AS check_name, COUNT(*) AS issues
FROM public.orders o LEFT JOIN public.customers c ON o.customer_id = c.customer_id WHERE c.customer_id IS NULL
UNION ALL
SELECT 'orphan_items_orders', COUNT(*)
FROM public.order_items oi LEFT JOIN public.orders o ON oi.order_id = o.order_id WHERE o.order_id IS NULL
UNION ALL
SELECT 'orphan_items_products', COUNT(*)
FROM public.order_items oi LEFT JOIN public.products p ON oi.product_id = p.product_id WHERE p.product_id IS NULL;

-- 3. ПРОВЕРКА ХРОНОЛОГИИ ДАТ В ЗАКАЗАХ
SELECT 
    COUNT(*) AS bad_dates_count
FROM public.orders
WHERE (NULLIF(order_approved_at::text, '') IS NOT NULL AND NULLIF(order_approved_at::text, '')::timestamp < NULLIF(order_purchase_timestamp::text, '')::timestamp)
   OR (NULLIF(order_delivered_carrier_date::text, '') IS NOT NULL AND NULLIF(order_approved_at::text, '') IS NOT NULL AND NULLIF(order_delivered_carrier_date::text, '')::timestamp < NULLIF(order_approved_at::text, '')::timestamp)
   OR (NULLIF(order_delivered_customer_date::text, '') IS NOT NULL AND NULLIF(order_delivered_carrier_date::text, '') IS NOT NULL AND NULLIF(order_delivered_customer_date::text, '')::timestamp < NULLIF(order_delivered_carrier_date::text, '')::timestamp);

-- 4. ПРОВЕРКА ОТРИЦАТЕЛЬНЫХ И НУЛЕВЫХ ЦЕН / ДОСТАВКИ (колонки уже числовые)
SELECT 
    COUNT(*) FILTER (WHERE price <= 0) AS zero_or_neg_price,
    COUNT(*) FILTER (WHERE freight_value < 0) AS neg_freight
FROM public.order_items;

-- 5. ГРАНИЦЫ ПЕРИОДА (ЗАКАЗЫ ПО МЕСЯЦАМ)
SELECT 
    DATE_TRUNC('month', NULLIF(order_purchase_timestamp::text, '')::timestamp)::date AS order_month,
    COUNT(*) AS orders_cnt
FROM public.orders
GROUP BY 1
ORDER BY 1;
