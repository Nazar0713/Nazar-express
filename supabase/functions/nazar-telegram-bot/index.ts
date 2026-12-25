import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const BOT_TOKEN = Deno.env.get("TELEGRAM_BOT_TOKEN") ?? "";
const WEBHOOK_SECRET = Deno.env.get("TELEGRAM_WEBHOOK_SECRET") ?? "";
const WEBHOOK_URL = "https://gngzbkqmgmouelsvtjqo.supabase.co/functions/v1/nazar-telegram-bot";

async function telegram(method: string, body: unknown) {
  const r = await fetch(`https://api.telegram.org/bot${BOT_TOKEN}/${method}`, {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify(body),
  });
  const data = await r.json().catch(() => ({}));
  return { httpOk: r.ok, data };
}

async function sendMessage(chatId: number, text: string) {
  const result = await telegram("sendMessage", { chat_id: chatId, text });
  if (!result.httpOk || !result.data?.ok) console.error("Telegram sendMessage error", result.data?.description ?? "Unknown Telegram API error");
}

Deno.serve(async (req: Request) => {
  if (!BOT_TOKEN || !WEBHOOK_SECRET) return Response.json({ ok: false, error: "Required server secrets are missing." }, { status: 503 });
  const url = new URL(req.url);

  if (req.method === "GET") return new Response("Nazar Express Telegram webhook is ready.", { status: 200 });
  if (req.method !== "POST") return new Response("Method not allowed", { status: 405 });

  if (url.searchParams.get("register") === "1") {
    if (req.headers.get("x-admin-secret") !== WEBHOOK_SECRET) return Response.json({ ok: false, error: "Admin secret did not match the saved webhook secret." }, { status: 401 });
    try {
      const result = await telegram("setWebhook", {
        url: WEBHOOK_URL,
        secret_token: WEBHOOK_SECRET,
        allowed_updates: ["message"],
        drop_pending_updates: false,
      });
      if (!result.httpOk || !result.data?.ok) {
        console.error("Telegram setWebhook rejected", result.data?.description ?? "Unknown Telegram API error");
        return Response.json({ ok: false, error: result.data?.description ?? "Telegram rejected the webhook registration.", telegram_error_code: result.data?.error_code ?? null }, { status: 502 });
      }
      return Response.json({ ok: true, description: result.data.description ?? "Webhook was registered." });
    } catch (error) {
      console.error("Webhook registration failed", String(error));
      return Response.json({ ok: false, error: "Could not contact Telegram API. Check function logs." }, { status: 502 });
    }
  }

  if (req.headers.get("x-telegram-bot-api-secret-token") !== WEBHOOK_SECRET) return new Response("Unauthorized", { status: 401 });
  let update: any;
  try { update = await req.json(); } catch { return new Response("Invalid JSON", { status: 400 }); }
  const message = update?.message;
  const chatId = message?.chat?.id;
  const text = (message?.text ?? "").trim();

  if (typeof chatId === "number" && text) {
    if (text === "/start" || text.startsWith("/start ")) await sendMessage(chatId, "Assalomu alaykum! Nazar Express botiga xush kelibsiz.\n\nBuyurtma yaratish va kuzatish xizmatlari ulanmoqda.\n\nYordam: /help");
    else if (text === "/help") await sendMessage(chatId, "Nazar Express yordam xizmati. Buyurtma va operator xizmatlari tayyorlanmoqda.");
    else if (text === "/status") await sendMessage(chatId, "Buyurtmani kuzatish xizmati hali ulanmagan.");
    else if (text === "/order") await sendMessage(chatId, "Buyurtma yaratish xizmati tayyorlanmoqda.");
    else await sendMessage(chatId, "Buyruqni tushunmadim. Yordam uchun /help yuboring.");
  }
  return new Response("ok", { status: 200 });
});