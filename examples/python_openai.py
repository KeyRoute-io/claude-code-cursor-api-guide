"""Call KeyRoute with the OpenAI Python SDK (pip install openai).

Set the key first:  export KEYROUTE_API_KEY="sk-..."
"""
import os

from openai import OpenAI

client = OpenAI(
    api_key=os.environ["KEYROUTE_API_KEY"],
    base_url="https://api.keyroute.io/v1",
)

print("Models available to this key:")
for m in client.models.list().data:
    print(" -", m.id)

resp = client.chat.completions.create(
    model="gpt-4.1",
    messages=[{"role": "user", "content": "Hello!"}],
)
print(resp.choices[0].message.content)
