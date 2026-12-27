const currency = "eur";
const smallestTip = 100;
const largestTip = 50000;
const largestBody = 20000;
const description = "Tip for httpwav";
const merchantSessionURL = "https://apple-pay-gateway.apple.com/paymentservices/paymentSession";

class Refusal extends Error {
  constructor(status, code) {
    super(code);
    this.status = status;
    this.code = code;
  }
}

const routes = {
  "/payments": createPayment,
  "/apple-pay/session": requestMerchantSession,
  "/apple-pay/payments": payWithApplePay,
};

export default {
  async fetch(request, env) {
    const origin = request.headers.get("Origin");
    const allowed = env.ALLOWED_ORIGINS.split(",").map((entry) => entry.trim());
    if (origin && !allowed.includes(origin)) return answer(403, { error: "origin" });
    const headers = origin ? { "Access-Control-Allow-Origin": origin, Vary: "Origin" } : {};

    if (request.method === "OPTIONS") {
      return new Response(null, {
        status: 204,
        headers: {
          ...headers,
          "Access-Control-Allow-Methods": "POST",
          "Access-Control-Allow-Headers": "Content-Type",
          "Access-Control-Max-Age": "86400",
        },
      });
    }

    const route = routes[new URL(request.url).pathname];
    if (!route) return answer(404, { error: "path" }, headers);
    if (request.method !== "POST") return answer(405, { error: "method" }, headers);

    const { success } = await env.LIMITER.limit({ key: request.headers.get("CF-Connecting-IP") ?? "unknown" });
    if (!success) return answer(429, { error: "limit" }, headers);

    try {
      return answer(200, await route(await readBody(request), env), headers);
    } catch (error) {
      if (error instanceof Refusal) return answer(error.status, { error: error.code }, headers);
      console.error(error.name);
      return answer(502, { error: "upstream" }, headers);
    }
  },
};

function answer(status, body, headers = {}) {
  return Response.json(body, { status, headers: { ...headers, "Cache-Control": "no-store" } });
}

async function readBody(request) {
  const text = await request.text();
  if (text.length > largestBody) throw new Refusal(413, "size");
  try {
    const body = JSON.parse(text);
    if (body !== null && typeof body === "object") return body;
  } catch {
    throw new Refusal(400, "body");
  }
  throw new Refusal(400, "body");
}

function checkedAmount(amount) {
  if (!Number.isInteger(amount) || amount < smallestTip || amount > largestTip) throw new Refusal(400, "amount");
  return amount;
}

function checkedText(value, longest) {
  if (typeof value !== "string" || value === "" || value.length > longest) throw new Refusal(400, "payment");
  return value;
}

async function createPayment(body, env) {
  const intent = await stripe(env, "payment_intents", {
    amount: checkedAmount(body.amount),
    currency,
    description,
    "payment_method_types[]": "card",
    "metadata[source]": "website",
  });
  return { clientSecret: intent.client_secret };
}

async function requestMerchantSession(_, env) {
  if (!env.MERCHANT_IDENTITY || !env.APPLE_MERCHANT_ID || !env.APPLE_TEAM_ID) throw new Refusal(503, "setup");
  const response = await env.MERCHANT_IDENTITY.fetch(merchantSessionURL, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      merchantIdentifier: env.APPLE_MERCHANT_ID,
      displayName: "httpwav",
      initiative: "in_app",
      initiativeContext: env.APPLE_TEAM_ID,
    }),
  });
  if (!response.ok) {
    console.error("merchant session", response.status);
    throw new Refusal(502, "session");
  }
  return response.json();
}

async function payWithApplePay(body, env) {
  const amount = checkedAmount(body.amount);
  const transaction = checkedText(body.transaction, 200);
  const parameters = {
    pk_token: checkedText(body.token, 15000),
    pk_token_transaction_id: transaction,
  };
  if (body.network) parameters.pk_token_payment_network = checkedText(body.network, 50);
  if (body.instrument) parameters.pk_token_instrument_name = checkedText(body.instrument, 100);

  const token = await stripe(env, "tokens", parameters, `token-${transaction}`);
  const intent = await stripe(
    env,
    "payment_intents",
    {
      amount,
      currency,
      description,
      "payment_method_types[]": "card",
      "payment_method_data[type]": "card",
      "payment_method_data[card][token]": token.id,
      confirm: "true",
      error_on_requires_action: "true",
      "metadata[source]": "mac",
    },
    `payment-${transaction}`,
  );
  if (intent.status !== "succeeded") throw new Refusal(502, "unfinished");
  return { paid: true };
}

async function stripe(env, path, parameters, idempotencyKey) {
  const headers = { Authorization: `Bearer ${env.STRIPE_SECRET_KEY}` };
  if (idempotencyKey) headers["Idempotency-Key"] = idempotencyKey;
  const response = await fetch(`https://api.stripe.com/v1/${path}`, {
    method: "POST",
    headers,
    body: new URLSearchParams(parameters),
  });
  const result = await response.json();
  if (response.ok) return result;
  console.error("stripe", path, response.status, result.error?.type, result.error?.code);
  if (response.status === 402) throw new Refusal(402, "declined");
  throw new Refusal(502, "stripe");
}
