# Fraud Alert Triage & Investigation Process Optimization

An end-to-end real-time data engineering and analytics pipeline designed to ingest high-volume financial transaction streams, dynamically evaluate SLA compliance, assign investigative analysts, persist state in PostgreSQL, and deliver live operational intelligence via Power BI.

---

## 🏗️ System Architecture & Operational Swimlane Workflow

```
[ Transaction Dataset Stream ]
              │
              ▼
    [ stream_producer.py ]  ──(HTTP POST /api/v1/alerts)──► [ FastAPI Ingestion App ]
                                                                      │
                                                                      ▼
                                                            [ SLA Logic & Analyst Assignment ]
                                                                      │
                                                                      ▼
                                                            [ PostgreSQL Data Warehouse ]
                                                                      │
                                                                      ▼
                                                            [ Power BI Reporting & Analytics ]
```

### **Process Swimlane Architecture Diagram**
![System Architecture Diagram](./architecture_diagram.png)

### **Component & Process Breakdown:**
1. **System Lane**: Automated detection layer processing incoming streams via `stream_producer.py` and flagging high-risk alerts using FastAPI ingestion.
2. **L1 Triage Analyst Lane (`ANALYST_01` to `10`)**: Conducts initial investigation. If an alert is evaluated as benign (`No`), it is marked as a **False Positive** and closed (`DISMISSED_FALSE_POSITIVE`). If suspicious or uncertain (`Yes`), it is escalated.
3. **L2 Senior Investigator Lane**: Handles complex escalations (`ESCALATED_TO_FRAUD_TEAM`). If fraud is confirmed, the account is blocked and notified; otherwise, the account is cleared and closed as legitimate.
4. **PostgreSQL Relational Warehouse (`Fraud_Triage`)**: Persists over 285,000 transaction records, handling metrics, SLA flags, and disposition labels in `fraud_triage_data`.
5. **Analytical Engine (`triage.sql`)**: Executes SQL queries leveraging CTEs, window functions, and multi-variable CASE statements for risk segmentation and bottleneck tracking.
6. **Power BI Dashboard (`Bank powerBI final.pbix`)**: Live operational dashboard displaying alert volume, false-positive distributions, SLA breach rates, and analyst workloads.

---

## 📊 Relational Data Schema (`fraud_triage_data`)

| Column Name | Data Type | Description |
| :--- | :--- | :--- |
| `transaction_id` | `SERIAL (PK)` | Auto-incrementing primary key identifier |
| `time_seconds` | `NUMERIC` | Elapsed transaction time from baseline |
| `amount` | `NUMERIC` | Transaction monetary value ($) |
| `true_fraud_label` | `INTEGER` | Ground truth classification (`0` = Legitimate, `1` = Fraud) |
| `alert_timestamp` | `TIMESTAMP` | Real-time API ingestion timestamp |
| `analyst_id` | `VARCHAR` | Identifier of assigned triage analyst |
| `triage_duration_minutes` | `NUMERIC` | Calculated time taken to investigate alert |
| `sla_breach` | `BOOLEAN` | SLA compliance flag (`TRUE` if duration > 30 mins) |
| `triage_decision` | `VARCHAR` | Disposition (`ESCALATED`, `DISMISSED_FALSE_POSITIVE`) |

---

## 📈 SQL Analytical Scripts (`triage.sql`)

Below is the complete database setup, dynamic triage schema creation, and analytical queries powering the project:

```sql
-- 1. Table Creation & Initial Ingestion
DROP TABLE IF EXISTS transactions;

CREATE TABLE transactions (
    time_seconds NUMERIC,
    v1 NUMERIC, v2 NUMERIC, v3 NUMERIC, v4 NUMERIC, v5 NUMERIC,
    v6 NUMERIC, v7 NUMERIC, v8 NUMERIC, v9 NUMERIC, v10 NUMERIC,
    v11 NUMERIC, v12 NUMERIC, v13 NUMERIC, v14 NUMERIC, v15 NUMERIC,
    v16 NUMERIC, v17 NUMERIC, v18 NUMERIC, v19 NUMERIC, v20 NUMERIC,
    v21 NUMERIC, v22 NUMERIC, v23 NUMERIC, v24 NUMERIC, v25 NUMERIC,
    v26 NUMERIC, v27 NUMERIC, v28 NUMERIC,
    amount NUMERIC,
    class INTEGER
);

ALTER TABLE transactions ADD COLUMN id SERIAL;

-- 2. Triage Data Schema Generation with Dynamic Logic
DROP TABLE IF EXISTS fraud_triage_data;

CREATE TABLE fraud_triage_data AS
SELECT 
    id AS transaction_id,
    time_seconds,
    TIMESTAMP '2026-08-01 00:00:00' + (time_seconds || ' seconds')::INTERVAL AS alert_timestamp,
    amount,
    class AS true_fraud_label,
    
    'ANALYST_' || LPAD((FLOOR(RANDOM() * 10) + 1)::TEXT, 2, '0') AS analyst_id,
    
    CASE 
        WHEN amount > 1000 THEN FLOOR(RANDOM() * 25 + 15)::INT  
        WHEN class = 1 THEN FLOOR(RANDOM() * 20 + 20)::INT      
        ELSE FLOOR(RANDOM() * 20 + 5)::INT                      
    END AS triage_duration_minutes,
    
    CASE 
        WHEN class = 1 THEN 'ESCALATED'                         
        WHEN amount > 500 AND RANDOM() < 0.40 THEN 'ESCALATED'  
        WHEN RANDOM() < 0.15 THEN 'ESCALATED'                    
        ELSE 'DISMISSED_FALSE_POSITIVE'
    END AS triage_decision
FROM transactions;

-- 3. SLA Breach Assessment Logic
ALTER TABLE fraud_triage_data 
ADD COLUMN sla_breach BOOLEAN;

UPDATE fraud_triage_data
SET sla_breach = CASE WHEN triage_duration_minutes > 30 THEN TRUE ELSE FALSE END;

-- 4. False Positive Rate & Overall Operational Burden
SELECT 
    COUNT(*) AS total_reviewed_alerts,
    SUM(CASE WHEN true_fraud_label = 0 THEN 1 ELSE 0 END) AS total_false_positives,
    SUM(CASE WHEN true_fraud_label = 1 THEN 1 ELSE 0 END) AS total_true_frauds,
    ROUND((SUM(CASE WHEN true_fraud_label = 0 THEN 1 ELSE 0 END)::DECIMAL / COUNT(*)) * 100, 2) AS false_positive_rate_pct
FROM fraud_triage_data;

-- 5. Risk Segmentation by Transaction Amount Band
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

-- 6. Hourly Workload & Cumulative SLA Degradation (CTE & Window Function)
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
```

---

## 🚀 Environment Setup & Execution Guide

### **1. Prerequisites**
* Python 3.9+
* PostgreSQL 16+
* Power BI Desktop

### **2. Database Setup**
Execute the `triage.sql` script in pgAdmin or psql connected to PostgreSQL:
```bash
psql -U postgres -d Fraud_Triage -f triage.sql
```

### **3. Run FastAPI Application**
Start the API server:
```bash
uvicorn app:app --reload --port 8000
```

### **4. Launch Live Stream Producer**
In a new terminal window, run the stream producer to post real-time alerts to the REST endpoint:
```bash
python3 stream_producer.py
```

### **5. Power BI Integration**
1. Open `Bank powerBI final.pbix` in Power BI Desktop.
2. Click **Refresh** under the Home tab to load the latest records from PostgreSQL.
