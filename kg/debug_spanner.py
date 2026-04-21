try:
    from google.cloud import spanner
    print("Spanner imported successfully")
except Exception as e:
    print(f"Spanner import failed: {e}")

import os
PROJECT_ID = "your-project-id"
INSTANCE_ID = "your-instance-id"
DATABASE_ID = "your-database-id"

try:
    spanner_client = spanner.Client(project=PROJECT_ID)
    instance = spanner_client.instance(INSTANCE_ID)
    database = instance.database(DATABASE_ID)
    print("Spanner client/instance/db objects created")
    
    with database.snapshot() as snapshot:
        print("Attempting SELECT 1...")
        snapshot.execute_sql("SELECT 1")
    print("SELECT 1 successful")
except Exception as e:
    print(f"Spanner test failed: {e}")
