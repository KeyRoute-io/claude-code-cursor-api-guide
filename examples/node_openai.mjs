// Call KeyRoute with the OpenAI Node.js SDK (npm install openai).
// Set the key first:  export KEYROUTE_API_KEY="sk-..."
import OpenAI from "openai";

const client = new OpenAI({
  apiKey: process.env.KEYROUTE_API_KEY,
  baseURL: "https://api.keyroute.io/v1",
});

const models = await client.models.list();
console.log("Models available to this key:");
for (const m of models.data) console.log(" -", m.id);

const resp = await client.chat.completions.create({
  model: "gpt-4.1",
  messages: [{ role: "user", content: "Hello!" }],
});
console.log(resp.choices[0].message.content);
