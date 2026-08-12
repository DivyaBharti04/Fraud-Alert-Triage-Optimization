from datetime import datetime
import random
from fastapi import FastAPI, HTTPException
import psycopg2
from pydantic import BaseModel

app = FastAPI(title="Fraud Triage API")

# Database connection settings
DB_CONFIG = {
    "dbname": "Fraud_Triage",
    "user": "postgres",
    "password": "1234",
    "host": "localhost",
    "port": "5432",
}


class TransactionPayload(BaseModel):
    time_seconds: float
    amount: float
    true_fraud_label: int  # 0 = Not Fraud, 1 = Fraud


def get_db():
    return psycopg2.connect(**DB_CONFIG)


@app.get("/")
def read_root():
    return {"message": "Fraud Triage API is running"}


@app.post("/api/v1/alerts", status_code=201)
def process_alert(payload: TransactionPayload):
    try:
        # Assign Analyst
        analysts = [f"ANALYST_{i:02d}" for i in range(1, 11)]
        assigned_analyst = random.choice(analysts)

        # SLA & Duration Logic (Simulating peak-hour bottleneck)
        current_hour = datetime.now().hour
        is_peak = 14 <= current_hour <= 17

        duration = round(
            random.uniform(10, 25) + (random.uniform(15, 30) if is_peak else 0),
            2,
        )
        sla_breach = duration > 30.0

        # Triage Decision Logic
        if payload.true_fraud_label == 1:
            triage_decision = "Escalated"
        else:
            triage_decision = random.choice(
                [
                    "Dismissed - False Positive",
                    "Dismissed - False Positive",
                    "Escalated",
                ]
            )

        # Insert directly into PostgreSQL
        conn = get_db()
        cur = conn.cursor()

        query = """
            INSERT INTO public.fraud_triage_data 
            (time_seconds, amount, true_fraud_label, alert_timestamp, analyst_id, triage_duration_minutes, sla_breach, triage_decision)
            VALUES (%s, %s, %s, NOW(), %s, %s, %s, %s)
            RETURNING transaction_id;
        """

        cur.execute(
            query,
            (
                payload.time_seconds,
                payload.amount,
                payload.true_fraud_label,
                assigned_analyst,
                duration,
                sla_breach,
                triage_decision,
            ),
        )

        row_id = cur.fetchone()[0]
        conn.commit()
        cur.close()
        conn.close()

        return {
            "status": "success",
            "transaction_id": row_id,
            "analyst": assigned_analyst,
            "sla_breach": sla_breach,
        }

    except Exception as e:
        raise HTTPException(status_code=500, detail=str(e))