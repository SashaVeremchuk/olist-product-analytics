WITH cohort_sizes AS (
    SELECT 
        cohort_month,
        COUNT(DISTINCT customer_unique_id) AS cohort_size
    FROM clean.v_user_cohorts
    GROUP BY cohort_month
),
active_users AS (
    SELECT 
        cohort_month,
        cohort_age_months::int AS month_number,
        COUNT(DISTINCT customer_unique_id) AS active_buyers
    FROM clean.v_user_orders_seq
    GROUP BY cohort_month, cohort_age_months
)
SELECT 
    au.cohort_month,
    cs.cohort_size,
    au.month_number,
    au.active_buyers,
    ROUND(au.active_buyers * 100.0 / cs.cohort_size, 2) AS retention_pct
FROM active_users au
JOIN cohort_sizes cs ON au.cohort_month = cs.cohort_month
ORDER BY au.cohort_month, au.month_number;
