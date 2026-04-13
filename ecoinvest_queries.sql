-- ============================================================
--  EcoInvest Analytics — SQL Portfolio Queries
--  Platform: SQLite  |  DB: ecoinvest.db
--  Skill Level: Basic → Advanced
-- ============================================================

-- ════════════════════════════════════════════════════════════
--  LEVEL 1 — BASIC  (SELECT, WHERE, GROUP BY, ORDER BY)
-- ════════════════════════════════════════════════════════════

-- Q1. How many investors do we have per country?
-- Business Q: Where is our user base concentrated?
SELECT
    country,
    COUNT(*)            AS total_investors,
    ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM investors), 1) AS pct
FROM investors
GROUP BY country
ORDER BY total_investors DESC;

-- Q2. What is the average ESG score per sector?
-- Business Q: Which sectors are truly "green"?
SELECT
    sector,
    COUNT(*)                    AS num_projects,
    ROUND(AVG(esg_score), 1)   AS avg_esg_score,
    ROUND(AVG(expected_return), 2) AS avg_return_pct
FROM green_projects
GROUP BY sector
ORDER BY avg_esg_score DESC;

-- Q3. Total investment amount by investor segment
-- Business Q: Which segment drives the most capital?
SELECT
    i.segment,
    COUNT(DISTINCT i.investor_id)  AS num_investors,
    COUNT(inv.investment_id)       AS num_investments,
    ROUND(SUM(inv.amount), 0)      AS total_invested,
    ROUND(AVG(inv.amount), 0)      AS avg_ticket_size
FROM investors i
JOIN investments inv ON i.investor_id = inv.investor_id
WHERE inv.status = 'Completed'
GROUP BY i.segment
ORDER BY total_invested DESC;

-- Q4. Top 10 most funded green projects
-- Business Q: Which projects hit (or exceeded) their targets?
SELECT
    project_name,
    sector,
    ROUND(target_amount / 1000000.0, 2)  AS target_M,
    ROUND(raised_amount / 1000000.0, 2)  AS raised_M,
    ROUND(raised_amount * 100.0 / target_amount, 1) AS funding_pct,
    status
FROM green_projects
ORDER BY raised_amount DESC
LIMIT 10;


-- ════════════════════════════════════════════════════════════
--  LEVEL 2 — INTERMEDIATE  (JOINs, Subqueries, CASE)
-- ════════════════════════════════════════════════════════════

-- Q5. Campaign ROI: cost per acquisition vs. total revenue generated
-- Business Q: Which campaigns were actually worth the budget?
SELECT
    c.campaign_id,
    c.campaign_name,
    c.channel,
    c.goal,
    ROUND(c.budget, 0)                          AS budget,
    COUNT(DISTINCT inv.investor_id)             AS new_investors,
    ROUND(SUM(inv.amount), 0)                   AS revenue_generated,
    ROUND(c.budget / NULLIF(COUNT(DISTINCT inv.investor_id), 0), 0) AS cost_per_acquisition,
    ROUND(SUM(inv.amount) / NULLIF(c.budget, 0), 2) AS roi_multiplier
FROM campaigns c
LEFT JOIN investments inv
    ON c.campaign_id = inv.campaign_id
    AND inv.status = 'Completed'
GROUP BY c.campaign_id
ORDER BY roi_multiplier DESC NULLS LAST;

-- Q6. Acquisition channel quality: volume + avg investment size
-- Business Q: Which channel brings high-value investors (not just volume)?
SELECT
    i.acquisition_channel,
    COUNT(DISTINCT i.investor_id)       AS total_investors,
    SUM(CASE WHEN inv.status='Completed' THEN 1 ELSE 0 END) AS completed_investments,
    ROUND(AVG(CASE WHEN inv.status='Completed' THEN inv.amount END), 0) AS avg_investment,
    ROUND(SUM(CASE WHEN inv.status='Completed' THEN inv.amount ELSE 0 END), 0) AS total_ltv
FROM investors i
LEFT JOIN investments inv ON i.investor_id = inv.investor_id
GROUP BY i.acquisition_channel
ORDER BY total_ltv DESC;

-- Q7. Email funnel analysis (sent → open → click → convert)
-- Business Q: Where does the funnel leak most?
SELECT
    c.campaign_name,
    c.channel,
    SUM(CASE WHEN e.event_type = 'sent'      THEN 1 ELSE 0 END) AS sent,
    SUM(CASE WHEN e.event_type = 'opened'    THEN 1 ELSE 0 END) AS opened,
    SUM(CASE WHEN e.event_type = 'clicked'   THEN 1 ELSE 0 END) AS clicked,
    SUM(CASE WHEN e.event_type = 'converted' THEN 1 ELSE 0 END) AS converted,
    ROUND(SUM(CASE WHEN e.event_type = 'opened'    THEN 1.0 ELSE 0 END) /
          NULLIF(SUM(CASE WHEN e.event_type = 'sent' THEN 1 ELSE 0 END), 0) * 100, 1) AS open_rate_pct,
    ROUND(SUM(CASE WHEN e.event_type = 'clicked'   THEN 1.0 ELSE 0 END) /
          NULLIF(SUM(CASE WHEN e.event_type = 'opened' THEN 1 ELSE 0 END), 0) * 100, 1) AS ctr_pct,
    ROUND(SUM(CASE WHEN e.event_type = 'converted' THEN 1.0 ELSE 0 END) /
          NULLIF(SUM(CASE WHEN e.event_type = 'clicked' THEN 1 ELSE 0 END), 0) * 100, 1) AS click_to_convert_pct
FROM email_events e
JOIN campaigns c ON e.campaign_id = c.campaign_id
GROUP BY c.campaign_id
HAVING sent > 0
ORDER BY open_rate_pct DESC;

-- Q8. Investor age group × segment matrix (cross-tab)
-- Business Q: Which demographics convert to HNW/Institutional?
SELECT
    age_group,
    SUM(CASE WHEN segment = 'Retail'        THEN 1 ELSE 0 END) AS retail,
    SUM(CASE WHEN segment = 'HNW'           THEN 1 ELSE 0 END) AS hnw,
    SUM(CASE WHEN segment = 'Institutional' THEN 1 ELSE 0 END) AS institutional,
    SUM(CASE WHEN segment = 'Impact'        THEN 1 ELSE 0 END) AS impact,
    COUNT(*) AS total
FROM investors
GROUP BY age_group
ORDER BY age_group;


-- ════════════════════════════════════════════════════════════
--  LEVEL 3 — ADVANCED  (CTEs, Window Functions, Cohort)
-- ════════════════════════════════════════════════════════════

-- Q9. RFM Segmentation (Recency / Frequency / Monetary)
-- Business Q: Who are our Champions, At-Risk, and Lost investors?
WITH rfm_raw AS (
    SELECT
        i.investor_id,
        i.name,
        i.segment,
        MAX(inv.investment_date)                           AS last_investment,
        JULIANDAY('2025-01-01') - JULIANDAY(MAX(inv.investment_date)) AS recency_days,
        COUNT(inv.investment_id)                           AS frequency,
        SUM(inv.amount)                                    AS monetary
    FROM investors i
    JOIN investments inv ON i.investor_id = inv.investor_id
    WHERE inv.status = 'Completed'
    GROUP BY i.investor_id
),
rfm_scored AS (
    SELECT *,
        NTILE(5) OVER (ORDER BY recency_days ASC)  AS r_score,   -- lower recency = better
        NTILE(5) OVER (ORDER BY frequency DESC)    AS f_score,
        NTILE(5) OVER (ORDER BY monetary DESC)     AS m_score
    FROM rfm_raw
),
rfm_labeled AS (
    SELECT *,
        (r_score + f_score + m_score) AS rfm_total,
        CASE
            WHEN r_score >= 4 AND f_score >= 4 AND m_score >= 4 THEN 'Champion'
            WHEN r_score >= 3 AND f_score >= 3                   THEN 'Loyal'
            WHEN r_score >= 4 AND f_score <= 2                   THEN 'New & Promising'
            WHEN r_score <= 2 AND f_score >= 3                   THEN 'At Risk'
            WHEN r_score = 1  AND f_score <= 2                   THEN 'Lost'
            ELSE 'Needs Attention'
        END AS rfm_segment
    FROM rfm_scored
)
SELECT
    rfm_segment,
    COUNT(*)                          AS num_investors,
    ROUND(AVG(recency_days), 0)       AS avg_days_since_last,
    ROUND(AVG(frequency), 1)          AS avg_investments,
    ROUND(AVG(monetary), 0)           AS avg_lifetime_value,
    ROUND(SUM(monetary), 0)           AS total_value
FROM rfm_labeled
GROUP BY rfm_segment
ORDER BY total_value DESC;


-- Q10. Monthly cohort retention (signup month → investment activity)
-- Business Q: Do investors who signed up in certain months stick longer?
WITH cohorts AS (
    SELECT
        investor_id,
        STRFTIME('%Y-%m', signup_date) AS cohort_month
    FROM investors
),
activity AS (
    SELECT
        i.investor_id,
        c.cohort_month,
        STRFTIME('%Y-%m', inv.investment_date) AS activity_month
    FROM cohorts c
    JOIN investors i ON c.investor_id = i.investor_id
    JOIN investments inv ON i.investor_id = inv.investor_id
    WHERE inv.status = 'Completed'
),
cohort_size AS (
    SELECT cohort_month, COUNT(DISTINCT investor_id) AS cohort_investors
    FROM cohorts
    GROUP BY cohort_month
),
periods AS (
    SELECT
        a.cohort_month,
        (CAST(SUBSTR(a.activity_month, 1, 4) AS INT) - CAST(SUBSTR(a.cohort_month, 1, 4) AS INT)) * 12
        + (CAST(SUBSTR(a.activity_month, 6, 2) AS INT) - CAST(SUBSTR(a.cohort_month, 6, 2) AS INT)) AS months_since_signup,
        COUNT(DISTINCT a.investor_id) AS active_investors
    FROM activity a
    GROUP BY a.cohort_month, months_since_signup
)
SELECT
    p.cohort_month,
    cs.cohort_investors,
    p.months_since_signup                                      AS month_offset,
    p.active_investors,
    ROUND(p.active_investors * 100.0 / cs.cohort_investors, 1) AS retention_pct
FROM periods p
JOIN cohort_size cs ON p.cohort_month = cs.cohort_month
WHERE p.months_since_signup BETWEEN 0 AND 6
ORDER BY p.cohort_month, p.months_since_signup;


-- Q11. Running total & MoM growth (window functions)
-- Business Q: Is the platform growing? Is growth accelerating?
WITH monthly AS (
    SELECT
        STRFTIME('%Y-%m', investment_date) AS month,
        COUNT(*)                           AS num_investments,
        ROUND(SUM(amount), 0)              AS total_amount,
        COUNT(DISTINCT investor_id)        AS unique_investors
    FROM investments
    WHERE status = 'Completed'
    GROUP BY month
)
SELECT
    month,
    num_investments,
    total_amount,
    unique_investors,
    SUM(total_amount) OVER (ORDER BY month)                     AS cumulative_amount,
    LAG(total_amount) OVER (ORDER BY month)                     AS prev_month_amount,
    ROUND((total_amount - LAG(total_amount) OVER (ORDER BY month))
          * 100.0 / NULLIF(LAG(total_amount) OVER (ORDER BY month), 0), 1) AS mom_growth_pct,
    ROUND(AVG(total_amount) OVER (ORDER BY month ROWS BETWEEN 2 PRECEDING AND CURRENT ROW), 0) AS rolling_3m_avg
FROM monthly
ORDER BY month;


-- Q12. ESG score vs. funding success correlation by sector
-- Business Q: Do investors actually care about ESG? Does higher score = better funding?
WITH project_stats AS (
    SELECT
        gp.sector,
        gp.project_name,
        gp.esg_score,
        ROUND(gp.raised_amount * 100.0 / gp.target_amount, 1) AS funding_pct,
        COUNT(inv.investment_id)                               AS num_investors,
        ROUND(AVG(inv.amount), 0)                              AS avg_ticket,
        CASE
            WHEN gp.esg_score >= 85 THEN 'High ESG (85+)'
            WHEN gp.esg_score >= 70 THEN 'Mid ESG (70-84)'
            ELSE 'Low ESG (<70)'
        END AS esg_tier
    FROM green_projects gp
    LEFT JOIN investments inv ON gp.project_id = inv.project_id
        AND inv.status = 'Completed'
    GROUP BY gp.project_id
)
SELECT
    esg_tier,
    COUNT(*)                         AS num_projects,
    ROUND(AVG(esg_score), 1)         AS avg_esg,
    ROUND(AVG(funding_pct), 1)       AS avg_funding_pct,
    ROUND(AVG(num_investors), 1)     AS avg_investors_per_project,
    ROUND(AVG(avg_ticket), 0)        AS avg_investment_size
FROM project_stats
GROUP BY esg_tier
ORDER BY avg_esg DESC;


-- Q13. Campaign attribution: first-touch vs last-touch comparison
-- Business Q: Which channel deserves credit — the one that acquired or the one that closed?
WITH investor_touchpoints AS (
    SELECT
        inv.investor_id,
        inv.campaign_id,
        inv.amount,
        inv.investment_date,
        ROW_NUMBER() OVER (PARTITION BY inv.investor_id ORDER BY inv.investment_date ASC)  AS touch_rank_first,
        ROW_NUMBER() OVER (PARTITION BY inv.investor_id ORDER BY inv.investment_date DESC) AS touch_rank_last
    FROM investments inv
    WHERE inv.status = 'Completed'
),
first_touch AS (
    SELECT c.channel, ROUND(SUM(t.amount), 0) AS first_touch_revenue, COUNT(*) AS first_touch_count
    FROM investor_touchpoints t
    JOIN campaigns c ON t.campaign_id = c.campaign_id
    WHERE t.touch_rank_first = 1
    GROUP BY c.channel
),
last_touch AS (
    SELECT c.channel, ROUND(SUM(t.amount), 0) AS last_touch_revenue, COUNT(*) AS last_touch_count
    FROM investor_touchpoints t
    JOIN campaigns c ON t.campaign_id = c.campaign_id
    WHERE t.touch_rank_last = 1
    GROUP BY c.channel
)
SELECT
    COALESCE(f.channel, l.channel)    AS channel,
    COALESCE(f.first_touch_count, 0)  AS first_touch_investments,
    COALESCE(l.last_touch_count, 0)   AS last_touch_investments,
    COALESCE(f.first_touch_revenue,0) AS first_touch_revenue,
    COALESCE(l.last_touch_revenue,0)  AS last_touch_revenue
FROM first_touch f
FULL OUTER JOIN last_touch l ON f.channel = l.channel
ORDER BY first_touch_revenue DESC;
