-- PesaPap growth analytics (SQLite). Sections are split by the "==== id ====" markers,
-- which the notebook uses to run each query through pd.read_sql.
-- Data note: transactions dated BEFORE the user's signup_date are invalid (see V).
-- All business queries read from the view valid_txns, which excludes them.

-- ==== setup ====
-- Business question: how do we analyse only transactions that make logical sense?
-- Answer: a view that keeps transactions on or after the user's signup date.
DROP VIEW IF EXISTS valid_txns;
CREATE VIEW valid_txns AS
SELECT t.txn_id, t.user_id, t.txn_date, t.product, t.amount,
       u.signup_date, u.county, u.acquisition_channel
FROM transactions AS t
JOIN users AS u ON u.user_id = t.user_id
WHERE t.txn_date >= u.signup_date;

-- ==== V ====
-- Business question (validation): how many transactions are dated before the user signed up,
-- how many users and how much value do they affect?
SELECT COUNT(*)                                                    AS total_txns,
       SUM(CASE WHEN t.txn_date < u.signup_date THEN 1 ELSE 0 END) AS txns_before_signup,
       ROUND(100.0 * SUM(CASE WHEN t.txn_date < u.signup_date THEN 1 ELSE 0 END) / COUNT(*), 1)
                                                                   AS pct_txns_before_signup,
       COUNT(DISTINCT CASE WHEN t.txn_date < u.signup_date THEN t.user_id END) AS users_affected,
       SUM(CASE WHEN t.txn_date < u.signup_date THEN t.amount ELSE 0 END)      AS kes_before_signup,
       ROUND(100.0 * SUM(CASE WHEN t.txn_date < u.signup_date THEN t.amount ELSE 0 END)
             / SUM(t.amount), 1)                                   AS pct_value_before_signup
FROM transactions AS t
JOIN users AS u ON u.user_id = t.user_id;

-- ==== a ====
-- Business question (a): how many users did we sign up each month, and through which channel?
SELECT SUBSTR(u.signup_date, 1, 7) AS signup_month,
       u.acquisition_channel       AS channel,
       COUNT(*)                    AS new_users
FROM users AS u
GROUP BY signup_month, channel
ORDER BY signup_month, channel;

-- ==== b ====
-- Business question (b): how many users are active each month, and how often do they transact?
SELECT SUBSTR(v.txn_date, 1, 7)                      AS txn_month,
       COUNT(DISTINCT v.user_id)                     AS active_users,
       COUNT(*)                                      AS txns,
       ROUND(1.0 * COUNT(*) / COUNT(DISTINCT v.user_id), 2) AS txns_per_active_user
FROM valid_txns AS v
GROUP BY txn_month
ORDER BY txn_month;

-- ==== c ====
-- Business question (c): which products drive volume and value (GMV, average ticket, share)?
SELECT v.product,
       COUNT(*)                                            AS txns,
       SUM(v.amount)                                       AS gmv_kes,
       ROUND(AVG(v.amount), 0)                             AS avg_ticket_kes,
       ROUND(100.0 * SUM(v.amount) / SUM(SUM(v.amount)) OVER (), 1) AS pct_of_gmv
FROM valid_txns AS v
GROUP BY v.product
ORDER BY gmv_kes DESC;

-- ==== d ====
-- Business question (d): which counties generate the most GMV, and how much per signed-up user?
SELECT u.county,
       COUNT(DISTINCT u.user_id)                               AS users,
       COALESCE(SUM(v.amount), 0)                              AS gmv_kes,
       ROUND(1.0 * COALESCE(SUM(v.amount), 0) / COUNT(DISTINCT u.user_id), 0) AS gmv_per_user_kes
FROM users AS u
LEFT JOIN valid_txns AS v ON v.user_id = u.user_id
GROUP BY u.county
ORDER BY gmv_kes DESC;

-- ==== e ====
-- Business question (e): which acquisition channels activate best, i.e. what share of users
-- make at least one transaction within 30 days of signing up?
WITH first_txn AS (
    SELECT user_id, MIN(txn_date) AS first_txn_date
    FROM valid_txns
    GROUP BY user_id
)
SELECT u.acquisition_channel                                    AS channel,
       COUNT(*)                                                 AS users,
       SUM(CASE WHEN f.first_txn_date IS NOT NULL THEN 1 ELSE 0 END) AS ever_activated,
       SUM(CASE WHEN JULIANDAY(f.first_txn_date) - JULIANDAY(u.signup_date) <= 30
                THEN 1 ELSE 0 END)                              AS activated_30d,
       ROUND(100.0 * SUM(CASE WHEN JULIANDAY(f.first_txn_date) - JULIANDAY(u.signup_date) <= 30
                              THEN 1 ELSE 0 END) / COUNT(*), 1) AS activation_30d_pct
FROM users AS u
LEFT JOIN first_txn AS f ON f.user_id = u.user_id
GROUP BY u.acquisition_channel
ORDER BY activation_30d_pct DESC;

-- ==== f ====
-- Business question (f): RFM - how recent, frequent and valuable is each user, and which
-- segment do they fall in? (as-of date 2026-06-13 = last transaction date; scores 1-3, 3 = best)
WITH rfm_raw AS (
    SELECT user_id,
           CAST(JULIANDAY('2026-06-13') - JULIANDAY(MAX(txn_date)) AS INTEGER) AS recency_days,
           COUNT(*)      AS frequency,
           SUM(amount)   AS monetary
    FROM valid_txns
    GROUP BY user_id
),
rfm_scored AS (
    SELECT *,
           NTILE(3) OVER (ORDER BY recency_days DESC) AS r_score,
           NTILE(3) OVER (ORDER BY frequency ASC)     AS f_score,
           NTILE(3) OVER (ORDER BY monetary ASC)      AS m_score
    FROM rfm_raw
)
SELECT user_id, recency_days, frequency, monetary, r_score, f_score, m_score,
       CASE WHEN r_score = 3 AND f_score = 3 THEN 'Champions'
            WHEN r_score >= 2 AND f_score >= 2 THEN 'Loyal'
            WHEN r_score = 3 AND f_score = 1   THEN 'New / Promising'
            WHEN r_score = 1 AND f_score >= 2  THEN 'At Risk'
            ELSE 'Hibernating' END AS segment
FROM rfm_scored
ORDER BY user_id;

-- ==== g ====
-- Business question (g): what share of each monthly signup cohort is still transacting in
-- month 0, 1, 2 ... after signup, and how does retention change from one month to the next?
-- (CTE + CASE WHEN + LAG). Calendar months Jan-2026 and Jun-2026 are partial in the data.
WITH cohorts AS (
    SELECT user_id, SUBSTR(signup_date, 1, 7) AS cohort_month
    FROM users
),
cohort_size AS (
    SELECT cohort_month, COUNT(*) AS users_in_cohort FROM cohorts GROUP BY cohort_month
),
activity AS (
    SELECT c.cohort_month,
           (CAST(SUBSTR(v.txn_date, 1, 4) AS INTEGER) * 12 + CAST(SUBSTR(v.txn_date, 6, 2) AS INTEGER))
         - (CAST(SUBSTR(c.cohort_month, 1, 4) AS INTEGER) * 12 + CAST(SUBSTR(c.cohort_month, 6, 2) AS INTEGER))
               AS month_offset,
           SUBSTR(v.txn_date, 1, 7) AS activity_month,
           COUNT(DISTINCT v.user_id) AS active_users
    FROM valid_txns AS v
    JOIN cohorts AS c ON c.user_id = v.user_id
    GROUP BY c.cohort_month, month_offset, activity_month
),
retention AS (
    SELECT a.cohort_month, a.month_offset, a.activity_month, a.active_users, s.users_in_cohort,
           ROUND(100.0 * a.active_users / s.users_in_cohort, 1) AS retention_pct
    FROM activity AS a
    JOIN cohort_size AS s ON s.cohort_month = a.cohort_month
)
SELECT cohort_month, month_offset, activity_month, users_in_cohort, active_users, retention_pct,
       LAG(retention_pct) OVER (PARTITION BY cohort_month ORDER BY month_offset) AS prev_month_retention_pct,
       ROUND(retention_pct - LAG(retention_pct) OVER (PARTITION BY cohort_month ORDER BY month_offset), 1)
           AS change_pts,
       CASE WHEN activity_month IN ('2026-01', '2026-06') THEN 'incomplete' ELSE 'complete' END AS cell_status
FROM retention
ORDER BY cohort_month, month_offset;

-- ==== h ====
-- Business question (h): how is GMV growing month over month for each product, and which
-- product-months grew or shrank? (CTE + CASE WHEN + LAG). Jan and Jun are partial months.
WITH monthly AS (
    SELECT SUBSTR(txn_date, 1, 7) AS txn_month, product,
           SUM(amount) AS gmv_kes, COUNT(*) AS txns
    FROM valid_txns
    GROUP BY txn_month, product
),
with_prev AS (
    SELECT *,
           LAG(gmv_kes) OVER (PARTITION BY product ORDER BY txn_month) AS prev_gmv_kes
    FROM monthly
)
SELECT txn_month, product, txns, gmv_kes, prev_gmv_kes,
       ROUND(100.0 * (gmv_kes - prev_gmv_kes) / prev_gmv_kes, 1) AS mom_growth_pct,
       CASE WHEN prev_gmv_kes IS NULL THEN 'first month'
            WHEN txn_month IN ('2026-01', '2026-06') THEN 'partial month - do not compare'
            WHEN gmv_kes > prev_gmv_kes THEN 'growth'
            WHEN gmv_kes < prev_gmv_kes THEN 'decline'
            ELSE 'flat' END AS trend
FROM with_prev
ORDER BY product, txn_month;

-- ==== X ====
-- Business question (extra, experiment): how many users and conversions are in each group?
SELECT e."group"                     AS grp,
       COUNT(*)                      AS users,
       SUM(e.converted)              AS conversions,
       ROUND(100.0 * AVG(e.converted), 2) AS conversion_pct
FROM experiment AS e
GROUP BY e."group"
ORDER BY e."group";
