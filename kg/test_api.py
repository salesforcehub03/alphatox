from flask_server import app, MOCK_MODE
import json

with app.test_client() as client:
    response = client.get('/api/graph?drug=All')
    print(f"MOCK_MODE: {MOCK_MODE}")
    print(f"Status Code: {response.status_code}")
    data = response.get_json()
    print(f"Nodes: {len(data.get('nodes', []))}")
    print(f"Links: {len(data.get('links', []))}")
    if data.get('error'):
        print(f"Error: {data['error']}")
