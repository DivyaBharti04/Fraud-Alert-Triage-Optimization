-- DROP TABLE transactions;

-- CREATE TABLE transactions (
--     time_seconds NUMERIC,
--     v1 NUMERIC, v2 NUMERIC, v3 NUMERIC, v4 NUMERIC, v5 NUMERIC,
--     v6 NUMERIC, v7 NUMERIC, v8 NUMERIC, v9 NUMERIC, v10 NUMERIC,
--     v11 NUMERIC, v12 NUMERIC, v13 NUMERIC, v14 NUMERIC, v15 NUMERIC,
--     v16 NUMERIC, v17 NUMERIC, v18 NUMERIC, v19 NUMERIC, v20 NUMERIC,
--     v21 NUMERIC, v22 NUMERIC, v23 NUMERIC, v24 NUMERIC, v25 NUMERIC,
--     v26 NUMERIC, v27 NUMERIC, v28 NUMERIC,
--     amount NUMERIC,
--     class INTEGER
-- );

-- SELECT COUNT(*) FROM transactions;
-- -- ALTER TABLE transactions ADD COLUMN id SERIAL;

-- DROP TABLE IF EXISTS fraud_triage_data;

-- CREATE TABLE fraud_triage_data AS
-- SELECT 
--     id AS transaction_id,
--     time_seconds,
--     TIMESTAMP '2026-08-01 00:00:00' + (time_seconds || ' seconds')::INTERVAL AS alert_timestamp,
--     amount,
--     class AS true_fraud_label,
    
--     'ANALYST_' || LPAD((FLOOR(RANDOM() * 10) + 1)::TEXT, 2, '0') AS analyst_id,
    
--     CASE 
--         WHEN amount > 1000 THEN FLOOR(RANDOM() * 25 + 15)::INT  
--         WHEN class = 1 THEN FLOOR(RANDOM() * 20 + 20)::INT      
--         ELSE FLOOR(RANDOM() * 20 + 5)::INT                      
--     END AS triage_duration_minutes,
    
--     CASE 
--         WHEN class = 1 THEN 'ESCALATED'                         
--         WHEN amount > 500 AND RANDOM() < 0.40 THEN 'ESCALATED'  
--         WHEN RANDOM() < 0.15 THEN 'ESCALATED'                   
--         ELSE 'DISMISSED_FALSE_POSITIVE'
--     END AS triage_decision
-- FROM transactions;

-- ALTER TABLE fraud_triage_data 
-- ADD COLUMN sla_breach BOOLEAN;

-- UPDATE fraud_triage_data
-- SET sla_breach = CASE WHEN triage_duration_minutes > 30 THEN TRUE ELSE FALSE END;

-- SELECT 
--     triage_decision,
--     COUNT(*) AS total_alerts,
--     ROUND(AVG(triage_duration_minutes), 2) AS avg_duration_min,
--     SUM(CASE WHEN sla_breach THEN 1 ELSE 0 END) AS total_sla_breaches
-- FROM fraud_triage_data
-- GROUP BY triage_decision;

-- SELECT 
--     COUNT(*) AS total_reviewed_alerts,
--     SUM(CASE WHEN true_fraud_label = 0 THEN 1 ELSE 0 END) AS total_false_positives,
--     SUM(CASE WHEN true_fraud_label = 1 THEN 1 ELSE 0 END) AS total_true_frauds,
--     ROUND(
--         (SUM(CASE WHEN true_fraud_label = 0 THEN 1 ELSE 0 END)::DECIMAL / COUNT(*)) * 100, 
--         2
--     ) AS false_positive_rate_pct
-- FROM fraud_triage_data;

-- SELECT 
--     analyst_id,
--     COUNT(*) AS total_assigned_alerts,
--     SUM(CASE WHEN sla_breach THEN 1 ELSE 0 END) AS sla_breaches,
--     ROUND(
--         (SUM(CASE WHEN sla_breach THEN 1 ELSE 0 END)::DECIMAL / COUNT(*)) * 100, 
--         2
--     ) AS sla_breach_rate_pct
-- FROM fraud_triage_data
-- GROUP BY analyst_id
-- ORDER BY sla_breach_rate_pct DESC;


-- SELECT 
--     CASE 
--         WHEN amount < 20 THEN '1. Under $20 (Micro)'
--         WHEN amount BETWEEN 20 AND 100 THEN '2. $20-$100 (Low)'
-- --         WHEN amount BETWEEN 100.01 AND 500 THEN '3. $100-$500 (Medium)'
-- --         ELSE '4. Above $500 (High)'
-- --     END AS amount_band,
-- --     COUNT(*) AS total_alerts,
-- --     SUM(CASE WHEN true_fraud_label = 0 THEN 1 ELSE 0 END) AS false_positives,
-- --     SUM(CASE WHEN true_fraud_label = 1 THEN 1 ELSE 0 END) AS true_frauds,
-- --     ROUND(
-- --         (SUM(CASE WHEN true_fraud_label = 0 THEN 1 ELSE 0 END)::DECIMAL / COUNT(*)) * 100, 
-- --         2
-- --     ) AS false_positive_rate_pct
-- -- FROM fraud_triage_data
-- -- GROUP BY amount_band
-- -- ORDER BY amount_band ASC;

-- WITH HourlyStats AS (
--     SELECT 
--         EXTRACT(HOUR FROM alert_timestamp) AS hour_of_day,
--         COUNT(*) AS total_alerts,
--         SUM(CASE WHEN sla_breach THEN 1 ELSE 0 END) AS breaches,
--         AVG(triage_duration_minutes) AS avg_duration
--     FROM fraud_triage_data
--     GROUP BY 1
-- )
-- SELECT 
--     hour_of_day,
--     total_alerts,
--     breaches,
--     ROUND(ROUND(breaches::numeric / total_alerts, 4) * 100, 2) AS breach_rate_pct,
--     -- Window function: Running total of volume to show bottleneck accumulation
--     SUM(total_alerts) OVER (ORDER BY hour_of_day) AS cumulative_daily_volume
-- FROM HourlyStats
-- ORDER BY hour_of_day;

-- 1. False Positive Rate & Overall Burden
SELECT 
    COUNT(*) AS total_reviewed_alerts,
    SUM(CASE WHEN true_fraud_label = 0 THEN 1 ELSE 0 END) AS total_false_positives,
    SUM(CASE WHEN true_fraud_label = 1 THEN 1 ELSE 0 END) AS total_true_frauds,
    ROUND((SUM(CASE WHEN true_fraud_label = 0 THEN 1 ELSE 0 END)::DECIMAL / COUNT(*)) * 100, 2) AS false_positive_rate_pct
FROM fraud_triage_data;

-- 2. Risk Segmentation by Amount Band
SELECT 
    CASE 
        WHEN amount < 20 THEN '1. Under $20 (Micro)'
        WHEN amount BETWEEN 20 AND 100 THEN '2. $20-$100 (Low)'
        WHEN amount BETWEEN 100.01 AND 500 THEN '3. $100-$500 (Medium)'
        ELSE '4. Above $500 (High)'
    END AS amount_band,
    COUNT(*) AS total_alerts,
    SUM(CASE WHEN true_fraud_label = 0 THEN 1 ELSE 0 END) AS false_positives,
    SUM(CASE WHEN true_fraud_label = 1 THEN 1 ELSE 0 END) AS true_frauds,
    ROUND((SUM(CASE WHEN true_fraud_label = 0 THEN 1 ELSE 0 END)::DECIMAL / COUNT(*)) * 100, 2) AS false_positive_rate_pct
FROM fraud_triage_data
GROUP BY 1
ORDER BY 1 ASC;

-- 3. Hourly Workload & Cumulative SLA Degradation (Advanced CTE)
WITH HourlyStats AS (
    SELECT 
        EXTRACT(HOUR FROM alert_timestamp) AS hour_of_day,
        COUNT(*) AS total_alerts,
        SUM(CASE WHEN sla_breach THEN 1 ELSE 0 END) AS breaches,
        AVG(triage_duration_minutes) AS avg_duration
    FROM fraud_triage_data
    GROUP BY 1
)
SELECT 
    hour_of_day,
    total_alerts,
    breaches,
    ROUND((breaches::DECIMAL / total_alerts) * 100, 2) AS breach_rate_pct,
    SUM(total_alerts) OVER (ORDER BY hour_of_day) AS cumulative_daily_volume
FROM HourlyStats
ORDER BY hour_of_day;