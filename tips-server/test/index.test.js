import assert from "node:assert/strict";
import { afterEach, beforeEach, test } from "node:test";
import server from "../src/index.js";

const originalFetch = globalThis.fetch;
const originalError = console.error;
let calls;
let replies;

function environment(changes = {}) {
  return {
    ALLOWED_ORIGINS: "https://httpwav.yl33ly.dev",
    APPLE_MERCHANT_ID: "merchant.example",
    APPLE_TEAM_ID: "ABCDE12345",
    STRIPE_SECRET_KEY: "secret",
    LIMITER: { limit: async () => ({ success: true }) },
    ...changes,
  };
}

function post(path, body, { env = environment(), origin, method = "POST" } = {}) {
  const headers = origin ? { Origin: origin } : {};
  const content = typeof body === "string" ? body : JSON.stringify(body);
  return server.fetch(
    new Request(`https://tips.example${path}`, { method, headers, body: method === "POST" ? content : undefined }),
    env,
  );
}

beforeEach(() => {
  calls = [];
  replies = [];
  console.error = () => {};
  globalThis.fetch = async (url, options) => {
    calls.push({ url, headers: options.headers, form: Object.fromEntries(options.body) });
    const [status, body] = replies.shift();
    return Response.json(body, { status });
  };
});

afterEach(() => {
  globalThis.fetch = originalFetch;
  console.error = originalError;
});

test("the website gets a client secret for the chosen amount", async () => {
  replies = [[200, { client_secret: "pi_secret" }]];
  const response = await post("/payments", { amount: 500 }, { origin: "https://httpwav.yl33ly.dev" });
  assert.equal(response.status, 200);
  assert.equal(response.headers.get("Access-Control-Allow-Origin"), "https://httpwav.yl33ly.dev");
  assert.deepEqual(await response.json(), { clientSecret: "pi_secret" });
  assert.equal(calls[0].url, "https://api.stripe.com/v1/payment_intents");
  assert.equal(calls[0].form.amount, "500");
  assert.equal(calls[0].form.currency, "eur");
});

test("amounts outside the limits never reach Stripe", async () => {
  for (const amount of [99, 50001, 5.5, "500", null, undefined]) {
    assert.equal((await post("/payments", { amount })).status, 400);
  }
  assert.equal(calls.length, 0);
});

test("other origins, paths, methods and bodies are refused", async () => {
  assert.equal((await post("/payments", { amount: 500 }, { origin: "https://example.com" })).status, 403);
  assert.equal((await post("/other", {})).status, 404);
  assert.equal((await post("/payments", null, { method: "GET" })).status, 405);
  assert.equal((await post("/payments", "{")).status, 400);
  assert.equal((await post("/payments", "null")).status, 400);
  assert.equal((await post("/payments", "x".repeat(20001))).status, 413);
  assert.equal(calls.length, 0);
});

test("a browser may ask before it sends", async () => {
  const response = await post("/payments", null, { method: "OPTIONS", origin: "https://httpwav.yl33ly.dev" });
  assert.equal(response.status, 204);
  assert.equal(response.headers.get("Access-Control-Allow-Headers"), "Content-Type");
});

test("too many requests are refused", async () => {
  const env = environment({ LIMITER: { limit: async () => ({ success: false }) } });
  assert.equal((await post("/payments", { amount: 500 }, { env })).status, 429);
  assert.equal(calls.length, 0);
});

test("the Mac gets a merchant session for its team", async () => {
  let sent;
  const env = environment({
    MERCHANT_IDENTITY: {
      fetch: async (url, options) => {
        sent = { url, body: JSON.parse(options.body) };
        return Response.json({ merchantSessionIdentifier: "session" });
      },
    },
  });
  const response = await post("/apple-pay/session", {}, { env });
  assert.deepEqual(await response.json(), { merchantSessionIdentifier: "session" });
  assert.equal(sent.url, "https://apple-pay-gateway.apple.com/paymentservices/paymentSession");
  assert.equal(sent.body.initiative, "in_app");
  assert.equal(sent.body.initiativeContext, "ABCDE12345");
});

test("without a merchant certificate there is no session", async () => {
  assert.equal((await post("/apple-pay/session", {})).status, 503);
});

const payment = { amount: 1000, token: "{}", transaction: "abc", network: "Visa", instrument: "Visa 1234" };

test("an Apple Pay payment becomes a token and is confirmed once", async () => {
  replies = [[200, { id: "tok_1" }], [200, { status: "succeeded" }]];
  const response = await post("/apple-pay/payments", payment);
  assert.deepEqual(await response.json(), { paid: true });
  assert.equal(calls[0].form.pk_token, "{}");
  assert.equal(calls[0].headers["Idempotency-Key"], "token-abc");
  assert.equal(calls[1].form["payment_method_data[card][token]"], "tok_1");
  assert.equal(calls[1].form.amount, "1000");
  assert.equal(calls[1].headers["Idempotency-Key"], "payment-abc");
});

test("a declined card is told apart from an unfinished payment", async () => {
  replies = [[200, { id: "tok_1" }], [402, { error: { type: "card_error" } }]];
  assert.equal((await post("/apple-pay/payments", payment)).status, 402);
  replies = [[200, { id: "tok_1" }], [200, { status: "processing" }]];
  assert.equal((await post("/apple-pay/payments", payment)).status, 502);
});

test("Stripe's own errors stay on the server", async () => {
  replies = [[401, { error: { type: "invalid_request_error", message: "private" } }]];
  const response = await post("/apple-pay/payments", payment);
  assert.equal(response.status, 502);
  assert.deepEqual(await response.json(), { error: "stripe" });
});

test("a payment without a token is refused", async () => {
  assert.equal((await post("/apple-pay/payments", { amount: 1000, transaction: "abc" })).status, 400);
  assert.equal(calls.length, 0);
});
