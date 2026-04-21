from google.cloud import spanner
import os

PROJECT_ID = "life-sciences-ai-poc"
INSTANCE_ID = "demofac"
DATABASE_ID = "life_sciences_kg"

client = spanner.Client(project=PROJECT_ID)
instance = client.instance(INSTANCE_ID)
database = instance.database(DATABASE_ID)

print("--- Tables ---")
with database.snapshot() as snapshot:
    res = snapshot.execute_sql("SELECT table_schema, table_name FROM information_schema.tables")
    for row in res:
        print(f"{row[0]}.{row[1]}")

print("\n--- Property Graphs ---")
with database.snapshot() as snapshot:
    try:
        res = snapshot.execute_sql("SELECT property_graph_name FROM information_schema.property_graphs")
        for row in res:
            print(row[0])
    except Exception as e:
        print(f"Error fetching property graphs: {e}")

print("\n--- Graph Node Labels and Properties (Discovery) ---")
# Try very basic scalar GQL
with database.snapshot() as snapshot:
    for prop in ["name", "molecule_id", "id", "molecule_name", "drug_id"]:
        try:
            query = f"GRAPH LifeSciencesGraph MATCH (n) RETURN n.{prop} AS val LIMIT 1"
            res = snapshot.execute_sql(query)
            for row in res:
                print(f"Found property '{prop}': {row[0]}")
                break
        except Exception as e:
            if "not found" in str(e):
                print(f"Property '{prop}' NOT found.")
            else:
                print(f"Error testing '{prop}': {e}")
