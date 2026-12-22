"""Call KeyRoute's native Anthropic endpoint (pip install anthropic).

Set the key first:  export KEYROUTE_API_KEY="sk-..."
Note: base_url has no /v1 here; the SDK appends /v1/messages itself.
"""
import os

from anthropic import Anthropic

client = Anthropic(
    auth_token=os.environ["KEYROUTE_API_KEY"],  # sent as Authorization: Bearer
    base_url="https://api.keyroute.io",
)

msg = client.messages.create(
    model="claude-sonnet-4-6",
    max_tokens=256,
    messages=[{"role": "user", "content": "Hello!"}],
)
print(msg.content[0].text)
