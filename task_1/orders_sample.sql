SELECT 
    o.order_id,
    o.purchase_ts::date AS purchase_date,
    o.order_status,
    COALESCE(p.total_payment_value, 0) AS payment_value
FROM clean.orders o
LEFT JOIN clean.payments p ON o.order_id = p.order_id;
