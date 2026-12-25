import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const BOT_TOKEN = Deno.env.get("TELEGRAM_BOT_TOKEN") ?? "";
const WEBHOOK_SECRET = Deno.env.get("TELEGRAM_WEBHOOK_SECRET") ?? "";
const SUPABASE_URL = Deno.env.get("SUPABASE_URL") ?? "";
const SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
const WEBHOOK_URL = `${SUPABASE_URL}/functions/v1/nazar-telegram-bot`;

const admin = SUPABASE_URL && SERVICE_ROLE_KEY
  ? createClient(SUPABASE_URL, SERVICE_ROLE_KEY)
  : null;

async function telegram(method: string, body: unknown) {
  const response = await fetch(`https://api.telegram.org/bot${BOT_TOKEN}/${method}`, {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify(body),
    signal: AbortSignal.timeout(8000),
  });
  const data = await response.json().catch(() => ({}));
  return { httpOk: response.ok, data };
}

async function sendMessage(chatId: number, message: string) {
  const result = await telegram("sendMessage", {
    chat_id: chatId, text: message, disable_web_page_preview: true,
  });
  if (!result.httpOk || !result.data?.ok) {
    console.error("Telegram sendMessage failed", result.data?.description ?? "Unknown error");
  }
}

async function redeemLinkToken(token: string, chatId: number) {
  if (!admin) throw new Error("Supabase service is unavailable.");
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(token));
  const tokenHash = Array.from(new Uint8Array(digest), (b) => b.toString(16).padStart(2, "0")).join("");
  const { data, error } = await admin.rpc("consume_telegram_link_token", {
    p_token_hash: tokenHash,
    p_chat_id: chatId,
  });
  if (error) throw error;
  return data === true;
}

const statusLabels: Record<string, string> = {
  pending: "Yangi",
  assigned: "Kuryer biriktirilgan",
  picked_up: "Jo‘natma olib ketilgan",
  in_transit: "Yo‘lda",
  awaiting_confirmation: "Tasdiq kutilmoqda",
  completed: "Yetkazildi",
  cancelled: "Bekor qilingan",
  failed: "Muvaffaqiyatsiz",
};

async function linkedUserId(chatId: number): Promise<string | null> {
  if (!admin) return null;
  const { data, error } = await admin.from("telegram_chat_links")
    .select("user_id").eq("telegram_chat_id", chatId).maybeSingle();
  if (error) throw error;
  return data?.user_id ?? null;
}

async function latestOrder(userId: string, trackingCode?: string) {
  if (!admin) return null;
  let query = admin.from("orders")
    .select("tracking_code,status,created_at")
    .or(`customer_id.eq.${userId},courier_id.eq.${userId}`);
  if (trackingCode) query = query.eq("tracking_code", trackingCode);
  else query = query.not("status", "in", "(completed,cancelled,failed)");
  const { data, error } = await query
    .order("created_at", { ascending: false }).limit(1).maybeSingle();
  if (error) throw error;
  return data;
}

function orderReply(order: Record<string, unknown> | null): string {
  if (!order) return "Sizga tegishli faol buyurtma topilmadi.";
  const tracking = safeText(order.tracking_code, 32);
  const status = statusLabels[String(order.status)] ?? "Holat yangilanmoqda";
  return `Buyurtma: ${tracking}\nHolat: ${status}`;
}

function safeText(value: unknown, maxLength: number): string {
  return typeof value === "string"
    ? value.replace(/[\\r\\n\\t]+/g, " ").slice(0, maxLength)
    : "";
}

Deno.serve(async (req: Request) => {
  if (!BOT_TOKEN || !WEBHOOK_SECRET || !SUPABASE_URL || !SERVICE_ROLE_KEY || !admin) {
    return Response.json({ ok: false, error: "Required server secrets are missing." }, { status: 503 });
  }
  const url = new URL(req.url);
  if (req.method === "GET") return new Response("Nazar Express Telegram webhook is ready.", { status: 200 });
  if (req.method !== "POST") return new Response("Method not allowed", { status: 405 });

  if (url.searchParams.get("register") === "1") {
    if (req.headers.get("x-admin-secret") !== WEBHOOK_SECRET) {
      return Response.json({ ok: false, error: "Unauthorized" }, { status: 401 });
    }
    const result = await telegram("setWebhook", {
      url: WEBHOOK_URL, secret_token: WEBHOOK_SECRET,
      allowed_updates: ["message"], drop_pending_updates: false,
    });
    if (!result.httpOk || !result.data?.ok) {
      return Response.json({ ok: false, error: "Telegram webhook registration failed." }, { status: 502 });
    }
    return Response.json({ ok: true, description: result.data.description ?? "Webhook registered." });
  }

  if (req.headers.get("x-telegram-bot-api-secret-token") !== WEBHOOK_SECRET) {
    return new Response("Unauthorized", { status: 401 });
  }
  let update: Record<string, any>;
  try { update = await req.json(); } catch { return new Response("Invalid JSON", { status: 400 }); }
  const message = update?.message;
  const chat = message?.chat;
  const chatId = chat?.id;
  const rawText = (message?.text ?? "").trim();
  if (chat?.type !== "private" || typeof chatId !== "number" || !rawText) {
    return new Response("ok", { status: 200 });
  }

  const parts = rawText.split(/\\s+/);
  const command = (parts[0] ?? "").split("@")[0].toLowerCase();
  if (command === "/start") {
    const payload = parts[1] ?? "";
    if (/^[a-f0-9]{64}$/i.test(payload)) {
      try {
        const linked = await redeemLinkToken(payload, chatId);
        await sendMessage(chatId, linked
          ? "Telegram akkauntingiz Nazar Express hisobiga muvaffaqiyatli bog‘landi. Buyurtmalaringiz haqida xabarlar shu yerga keladi. /help"
          : "Havola yaroqsiz, muddati tugagan yoki avval ishlatilgan. Ilovadan yangi havola oling.");
      } catch {
        await sendMessage(chatId, "Ulanishda vaqtinchalik xatolik. Keyinroq qayta urinib ko‘ring.");
      }
    } else {
      await sendMessage(chatId, "Assalomu alaykum! Telegramni bog‘lash uchun Nazar Express ilovasidagi Profil bo‘limidan maxsus havola oling. /help");
    }
  } else if (command === "/help") {
    await sendMessage(chatId, "Nazar Express buyruqlari:\n/status — oxirgi faol buyurtma holati\n/status TREK_KOD — o‘zingizga tegishli buyurtma holati\n/order — oxirgi faol buyurtma\nTelegramni bog‘lash uchun ilovadagi Profil bo‘limidan havola oling.");
  } else if (command === "/status" || command === "/order") {
    try {
      const userId = await linkedUserId(chatId);
      if (!userId) {
        await sendMessage(chatId, "Telegram akkauntingiz ilovaga ulanmagan. Nazar Express ilovasidagi Profil bo‘limidan bog‘lash havolasini oling.");
      } else {
        const trackingCode = command === "/status" && parts[1]
          ? safeText(parts[1], 32).toUpperCase()
          : undefined;
        const order = await latestOrder(userId, trackingCode);
        await sendMessage(chatId, orderReply(order));
      }
    } catch {
      await sendMessage(chatId, "Buyurtma holatini hozir tekshirib bo‘lmadi. Birozdan keyin qayta urinib ko‘ring.");
    }
  } else {
    await sendMessage(chatId, "Buyruqni tushunmadim. Yordam uchun /help yuboring.");
  }

  return new Response("ok", { status: 200 });
});
