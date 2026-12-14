CREATE TABLE transactions (
    transaction_id INT PRIMARY KEY,
    customer_id INT,
    transaction_date DATE,
    amount NUMERIC(10,2)
);

INSERT INTO transactions VALUES
(1, 101, '2026-01-05', 500),
(2, 102, '2026-01-10', 700),
(3, 101, '2026-02-05', 600),
(4, 103, '2026-02-15', 400),
(5, 102, '2026-02-20', 300),
(6, 104, '2026-02-25', 800),
(7, 101, '2026-03-05', 900),
(8, 103, '2026-03-10', 500),
(9, 105, '2026-03-15', 600);



---- Customer Retention

WITH customer_cohort AS (
    SELECT
        customer_id,
        DATE_TRUNC('month', MIN(transaction_date))::date AS cohort_month
    FROM transactions
    GROUP BY customer_id
),

customer_activity AS (
    SELECT DISTINCT
        customer_id,
        DATE_TRUNC('month', transaction_date)::date AS activity_month
    FROM transactions
),

customer_activity_with_cohort AS (
    SELECT
        a.customer_id,
        c.cohort_month,
        a.activity_month,
        (
            (EXTRACT(YEAR FROM a.activity_month)
             - EXTRACT(YEAR FROM c.cohort_month)) * 12
            + EXTRACT(MONTH FROM a.activity_month)
            - EXTRACT(MONTH FROM c.cohort_month)
        )::int AS cohort_index
    FROM customer_activity a
    JOIN customer_cohort c
        ON a.customer_id = c.customer_id
),

cohort_activity AS (
    SELECT
        cohort_month,
        cohort_index,
        COUNT(DISTINCT customer_id) AS active_customers
    FROM customer_activity_with_cohort
    GROUP BY cohort_month, cohort_index
),

cohort_sizes AS (
    SELECT
        cohort_month,
        COUNT(*) AS cohort_size
    FROM customer_cohort
    GROUP BY cohort_month
),

retention_data AS (
    SELECT
        ca.cohort_month,
        ca.cohort_index,
        ROUND(
            100.0 * ca.active_customers /
            NULLIF(cs.cohort_size, 0),
            2
        ) AS retention_percentage
    FROM cohort_activity ca
    JOIN cohort_sizes cs
        ON ca.cohort_month = cs.cohort_month
)

SELECT
    cohort_month,
    MAX(retention_percentage)
        FILTER (WHERE cohort_index = 0) AS month_0,
    MAX(retention_percentage)
        FILTER (WHERE cohort_index = 1) AS month_1,
    MAX(retention_percentage)
        FILTER (WHERE cohort_index = 2) AS month_2
FROM retention_data
GROUP BY cohort_month
ORDER BY cohort_month;





--- Revenue retention

WITH customer_cohort AS (
    SELECT
        customer_id,
        DATE_TRUNC('month', MIN(transaction_date))::date AS cohort_month
    FROM transactions
    GROUP BY customer_id
),

customer_activity AS (
    SELECT
        customer_id,
        DATE_TRUNC('month', transaction_date)::date AS activity_month,
        SUM(amount) AS monthly_revenue
    FROM transactions
    GROUP BY 1, 2
),

customer_activity_with_cohort AS (
    SELECT
        a.customer_id,
        c.cohort_month,
        a.activity_month,
        (
            (EXTRACT(YEAR FROM a.activity_month)
             - EXTRACT(YEAR FROM c.cohort_month)) * 12
            + EXTRACT(MONTH FROM a.activity_month)
            - EXTRACT(MONTH FROM c.cohort_month)
        )::int AS cohort_index,
        a.monthly_revenue
    FROM customer_activity a
    JOIN customer_cohort c
        ON a.customer_id = c.customer_id
),

cohort_activity AS (
    SELECT
        cohort_month,
        cohort_index,
        COUNT(DISTINCT customer_id) AS active_customers,
        SUM(monthly_revenue) AS total_revenue,
        ROUND(
            SUM(monthly_revenue) /
            NULLIF(COUNT(DISTINCT customer_id), 0),
            2
        ) AS revenue_per_customer
    FROM customer_activity_with_cohort
    GROUP BY cohort_month, cohort_index
)

SELECT *
FROM cohort_activity
ORDER BY cohort_month, cohort_index;
