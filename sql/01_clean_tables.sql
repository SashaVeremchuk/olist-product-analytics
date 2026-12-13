DROP SCHEMA IF EXISTS clean CASCADE;
CREATE SCHEMA clean;

-- 1. Заказы (обрезаем неполные месяцы на границах, приводим даты и пустые строки к NULL)
CREATE TABLE clean.orders AS
SELECT 
    order_id,
    customer_id,
    order_status,
    NULLIF(order_purchase_timestamp::text, '')::timestamp AS purchase_ts,
    NULLIF(order_approved_at::text, '')::timestamp AS approved_ts,
    NULLIF(order_delivered_carrier_date::text, '')::timestamp AS delivered_carrier_ts,
    NULLIF(order_delivered_customer_date::text, '')::timestamp AS delivered_customer_ts,
    NULLIF(order_estimated_delivery_date::text, '')::timestamp AS estimated_delivery_ts
FROM public.orders
WHERE NULLIF(order_purchase_timestamp::text, '')::timestamp >= '2017-01-01'
  AND NULLIF(order_purchase_timestamp::text, '')::timestamp < '2018-09-01';

-- 2. Клиенты (отдельная таблица, как в оригинале)
CREATE TABLE clean.customers AS
SELECT 
    customer_id,
    customer_unique_id,
    customer_zip_code_prefix AS customer_zip,
    NULLIF(customer_city::text, '') AS customer_city,
    NULLIF(customer_state::text, '') AS customer_state
FROM public.customers
WHERE customer_id IN (SELECT customer_id FROM clean.orders);

-- 3. Позиции заказов (убираем нулевые/отрицательные цены, приводим типы)
CREATE TABLE clean.order_items AS
SELECT 
    order_id,
    order_item_id,
    product_id,
    seller_id,
    NULLIF(shipping_limit_date::text, '')::timestamp AS shipping_limit_ts,
    price::numeric(10,2) AS price,
    freight_value::numeric(10,2) AS freight_value
FROM public.order_items
WHERE order_id IN (SELECT order_id FROM clean.orders)
  AND price > 0 
  AND freight_value >= 0;

-- 4. Платежи (агрегируем до 1 строки на заказ, чтобы не было дублей при будущих JOIN)
CREATE TABLE clean.payments AS
SELECT 
    order_id,
    SUM(payment_value)::numeric(10,2) AS total_payment_value,
    MAX(payment_installments::int) AS max_installments,
    COUNT(*) AS payment_parts_count,
    STRING_AGG(DISTINCT payment_type, ', ') AS payment_types
FROM public.order_payments
WHERE order_id IN (SELECT order_id FROM clean.orders)
GROUP BY order_id;

-- 5. Отзывы (убираем дубли на один заказ — оставляем последний по дате)
CREATE TABLE clean.reviews AS
WITH ranked_reviews AS (
    SELECT 
        review_id,
        order_id,
        review_score::int AS review_score,
        NULLIF(review_comment_title::text, '') AS review_comment_title,
        NULLIF(review_comment_message::text, '') AS review_comment_message,
        NULLIF(review_creation_date::text, '')::timestamp AS review_creation_ts,
        NULLIF(review_answer_timestamp::text, '')::timestamp AS review_answer_ts,
        ROW_NUMBER() OVER(PARTITION BY order_id ORDER BY NULLIF(review_creation_date::text, '')::timestamp DESC) AS rn
    FROM public.order_reviews
    WHERE order_id IN (SELECT order_id FROM clean.orders)
)
SELECT 
    review_id, order_id, review_score, 
    review_comment_title, review_comment_message, 
    review_creation_ts, review_answer_ts
FROM ranked_reviews
WHERE rn = 1;

-- 6. Товары (без джойна с переводом, заменяем пустые категории на 'unknown')
CREATE TABLE clean.products AS
SELECT 
    product_id,
    COALESCE(NULLIF(product_category_name::text, ''), 'unknown') AS product_category_name,
    product_name_lenght,
    product_description_lenght,
    product_photos_qty,
    product_weight_g,
    product_length_cm,
    product_height_cm,
    product_width_cm
FROM public.products;

-- 7. Перевод категорий (отдельная таблица, как в оригинале)
CREATE TABLE clean.category_translation AS
SELECT 
    NULLIF(product_category_name::text, '') AS product_category_name,
    NULLIF(product_category_name_english::text, '') AS product_category_name_english
FROM public.category_translation;

-- 8. Продавцы
CREATE TABLE clean.sellers AS
SELECT 
    seller_id,
    seller_zip_code_prefix AS seller_zip,
    NULLIF(seller_city::text, '') AS seller_city,
    NULLIF(seller_state::text, '') AS seller_state
FROM public.sellers_dataset;

-- 9. Геолокация (усредняем дублирующиеся координаты на один почтовый индекс)
CREATE TABLE clean.geolocation AS
SELECT 
    geolocation_zip_code_prefix AS zip_code_prefix,
    AVG(geolocation_lat)::numeric(10,6) AS lat,
    AVG(geolocation_lng)::numeric(10,6) AS lng
FROM public.geolocation
GROUP BY geolocation_zip_code_prefix;
