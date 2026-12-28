WITH cohort_sizes AS (
    SELECT 
        cohort_month,
        COUNT(DISTINCT customer_unique_id) AS cohort_size
    FROM clean.v_user_cohorts
    GROUP BY cohort_month
),
monthly_gmv AS (
    -- Учитываем все доставленные заказы (включая заказы в пределах 24ч), так как это реальный денежный поток
    SELECT 
        cohort_month,
        cohort_age_months::int AS month_number,
        SUM(payment_value) AS period_gmv
    FROM clean.v_user_orders_seq
    GROUP BY cohort_month, cohort_age_months
),
cum_gmv AS (
    SELECT 
        mg.cohort_month,
        cs.cohort_size,
        mg.month_number,
        mg.period_gmv,
        SUM(mg.period_gmv) OVER (PARTITION BY mg.cohort_month ORDER BY mg.month_number) AS cumulative_gmv
    FROM monthly_gmv mg
    JOIN cohort_sizes cs ON mg.cohort_month = cs.cohort_month
)
SELECT 
    cohort_month,
    cohort_size,
    month_number,
    ROUND(period_gmv, 2) AS period_gmv,
    ROUND(cumulative_gmv, 2) AS cumulative_gmv,
    ROUND(cumulative_gmv / cohort_size, 2) AS cumulative_ltv
FROM cum_gmv
ORDER BY cohort_month, month_number;
