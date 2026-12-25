import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const BOT_TOKEN = Deno.env.get("TELEGRAM_BOT_TOKEN") ?? "";
const WEBHOOK_SECRET = Deno.env.get("TELEGRAM_WEBHOOK_SECRET") ?? "";
const SUPABASE_URL = Deno.env.get("SUPABASE_URL") ?? "";
const SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
const WEBHOOK_URL = "https://gngzbkqmgmouelsvtjqo.supabase.co/functions/v1/nazar-telegram-bot";

async function telegram(method: string, body: unknown) {
  const r = await fetch(`https://api.telegram.org/bot${BOT_TOKEN}/${method}`, {
    method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify(body),
  });
  const data = await r.json().catch(() => ({}));
  return { httpOk: r.ok, data };
}
async function sendMessage(chatId: number, message: string) {
  const result = await telegram("sendMessage", { chat_id: chatId, text: message });
  if (!result.httpOk || !result.data?.ok) console.error("Telegram sendMessage failed", result.data?.description ?? "Unknown error");
}

async function claimWebhookUpdate(updateId: number) {
  const response = await fetch(`${SUPABASE_URL}/rest/v1/rpc/claim_telegram_update`, {
    method: "POST",
    headers: { "content-type": "application/json", apikey: SERVICE_ROLE_KEY, Authorization: `Bearer ${SERVICE_ROLE_KEY}` },
    body: JSON.stringify({ p_update_id: updateId }),
  });
  if (!response.ok) throw new Error("Telegram update idempotency RPC failed");
  return response.json() === true;
}

async function redeemLinkToken(token: string, chatId: number) {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(token));
  const tokenHash = Array.from(new Uint8Array(digest), (b) => b.toString(16).padStart(2, "0")).join("");
  const response = await fetch(`${SUPABASE_URL}/rest/v1/rpc/consume_telegram_link_token`, {
    method: "POST",
    headers: { "content-type": "application/json", apikey: SERVICE_ROLE_KEY, Authorization: `Bearer ${SERVICE_ROLE_KEY}` },
    body: JSON.stringify({ p_token_hash: tokenHash, p_chat_id: chatId }),
  });
  if (!response.ok) throw new Error("Telegram link redemption RPC failed");
  return response.json();
}

Deno.serve(async (req: Request) => {
  if (!BOT_TOKEN || !WEBHOOK_SECRET || !SUPABASE_URL || !SERVICE_ROLE_KEY) {
    return Response.json({ ok: false, error: "Required server secrets are missing." }, { status: 503 });
  }
  const url = new URL(req.url);
  if (req.method === "GET") return new Response("Nazar Express Telegram webhook is ready.", { status: 200 });
  if (req.method !== "POST") return new Response("Method not allowed", { status: 405 });

  if (url.searchParams.get("register") === "1") {
    if (req.headers.get("x-admin-secret") !== WEBHOOK_SECRET) return Response.json({ ok: false, error: "Unauthorized" }, { status: 401 });
    const result = await telegram("setWebhook", {
      url: WEBHOOK_URL, secret_token: WEBHOOK_SECRET, allowed_updates: ["message"], drop_pending_updates: false,
    });
    if (!result.httpOk || !result.data?.ok) return Response.json({ ok: false, error: "Telegram webhook registration failed." }, { status: 502 });
    return Response.json({ ok: true, description: result.data.description ?? "Webhook registered." });
  }

  if (req.headers.get("x-telegram-bot-api-secret-token") !== WEBHOOK_SECRET) return new Response("Unauthorized", { status: 401 });
  let update: any;
  try { update = await req.json(); } catch { return new Response("Invalid JSON", { status: 400 }); }
  const updateId = update?.update_id;
  if (!Number.isSafeInteger(updateId) || updateId <= 0) {
    return new Response("Invalid update id", { status: 400 });
  }
  try {
    const claimed = await claimWebhookUpdate(updateId);
    if (!claimed) return new Response("ok", { status: 200 });
  } catch {
    // Fail closed: Telegram will retry when the idempotency store is unavailable.
    return new Response("Temporary processing error", { status: 503 });
  }

  const message = update?.message;
  const chatId = message?.chat?.id;
  const rawText = (message?.text ?? "").trim();
  if (typeof chatId !== "number" || !rawText) return new Response("ok", { status: 200 });

  const command = rawText.split(/\s+/, 1)[0].split("@")[0];
  if (command === "/start") {
    const payload = rawText.match(/^\/start(?:@\w+)?\s+([a-f0-9]{64})$/i)?.[1];
    if (payload) {
      try {
        const linked = await redeemLinkToken(payload, chatId);
        await sendMessage(chatId, linked === true
          ? "Telegram akkauntingiz Nazar Express hisobiga muvaffaqiyatli bog‘landi."
          : "Havola yaroqsiz, muddati tugagan yoki avval ishlatilgan. Ilovadan yangi havola oling.");
      } catch {
        await sendMessage(chatId, "Ulanishda vaqtinchalik xatolik. Keyinroq qayta urinib ko‘ring.");
      }
    } else {
      await sendMessage(chatId, "Assalomu alaykum! Nazar Express botiga xush kelibsiz. Telegramni bog‘lash uchun ilovadan maxsus havola oling. Yordam: /help");
    }
  } else if (command === "/help") {
    await sendMessage(chatId, "Telegram akkauntini bog‘lash uchun Nazar Express ilovasidan havola oling. Havola 10 daqiqa amal qiladi.");
  } else if (command === "/status") {
    await sendMessage(chatId, "Buyurtmani kuzatish xizmati hali ulanmagan.");
  } else if (command === "/order") {
    await sendMessage(chatId, "Buyurtma yaratish xizmati hali ulanmagan.");
  } else {
    await sendMessage(chatId, "Buyruqni tushunmadim. Yordam uchun /help yuboring.");
  }
  return new Response("ok", { status: 200 });
});
