import time
import requests
import pandas as pd

API_URL = "http://127.0.0.1:8000/api/v1/alerts"
DATASET_PATH = "creditcard.csv"

def start_streaming():
    print("Loading dataset...")
    try:
        df = pd.read_csv(DATASET_PATH)
    except FileNotFoundError:
        print(f"Error: Could not find '{DATASET_PATH}' in your home folder.")
        return

    print("Starting real-time alert stream to PostgreSQL API...")
    for idx, row in df.iterrows():
        payload = {
            "time_seconds": float(row["Time"]),
            "amount": float(row["Amount"]),
            "true_fraud_label": int(row["Class"])
        }
        
        try:
            res = requests.post(API_URL, json=payload)
            if res.status_code == 201:
                data = res.json()
                print(f"[{idx}] Sent Alert ID: {data['transaction_id']} | Amount: ${payload['amount']} | Analyst: {data['analyst']} | SLA Breach: {data['sla_breach']}")
        except Exception as e:
            print(f"Streaming error on row {idx}: {e}")
            
        time.sleep(0.3)

if __name__ == "__main__":
    start_streaming()
