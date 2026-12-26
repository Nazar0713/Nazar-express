import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { claimWebhookUpdate, completeWebhookUpdate, webhookClaimResponse, webhookCompletionFailure, webhookProcessingFailure } from "./webhook_retry.ts";

const BOT_TOKEN = Deno.env.get("TELEGRAM_BOT_TOKEN") ?? "";
const WEBHOOK_SECRET = Deno.env.get("TELEGRAM_WEBHOOK_SECRET") ?? "";
const WORKER_SECRET = Deno.env.get("TELEGRAM_WORKER_SECRET") ?? "";
const SUPABASE_URL = Deno.env.get("SUPABASE_URL") ?? "";
const SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
const WEBHOOK_URL = "https://gngzbkqmgmouelsvtjqo.supabase.co/functions/v1/nazar-telegram-bot";
const HEADERS = {
  "content-type": "application/json",
  apikey: SERVICE_ROLE_KEY,
  Authorization: `Bearer ${SERVICE_ROLE_KEY}`,
};

async function telegram(method: string, body: unknown) {
  const r = await fetch(`https://api.telegram.org/bot${BOT_TOKEN}/${method}`, {
    method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify(body),
  });
  const data = await r.json().catch(() => ({}));
  return { httpOk: r.ok, data };
}
const MAIN_KEYBOARD = { keyboard: [[{ text: "📦 Buyurtma yaratish" }, { text: "📋 Buyurtmalarim" }], [{ text: "🚚 Ochiq yuklar" }, { text: "👤 Kuryer bo‘lish" }], [{ text: "🟢 Ishga chiqish" }, { text: "⚪ Dam olish" }], [{ text: "❌ Bekor qilish" }]], resize_keyboard: true, is_persistent: true };
const REGISTER_KEYBOARD = { keyboard: [[{ text: "📱 Telefon raqamimni yuborish", request_contact: true }]], resize_keyboard: true, one_time_keyboard: true };

async function sendMessage(chatId: number, message: string, extra: Record<string, unknown> = {}) {
  const result = await telegram("sendMessage", { chat_id: chatId, text: message, ...extra });
  if (!result.httpOk || !result.data?.ok) console.error("Telegram sendMessage failed", result.data?.description ?? "Unknown error");
}
async function rpc(name: string, args: Record<string, unknown>) {
  const response = await fetch(`${SUPABASE_URL}/rest/v1/rpc/${name}`, {
    method: "POST", headers: HEADERS, body: JSON.stringify(args),
  });
  if (!response.ok) throw new Error(`${name} RPC failed: ${response.status}`);
  return response.json();
}
async function runtimeSecret(name: string): Promise<string> {
  return await rpc("get_telegram_runtime_secret", { p_name: name });
}
async function rest(path: string, init: RequestInit = {}) {
  const response = await fetch(`${SUPABASE_URL}/rest/v1/${path}`, {
    ...init, headers: { ...HEADERS, ...(init.headers ?? {}) },
  });
  if (!response.ok) throw new Error(`Supabase request failed: ${response.status}`);
  return response.status === 204 ? null : response.json();
}
async function deliverOutboxBatch() {
  const rows = await rpc("claim_telegram_outbox", { p_limit: 20 });
  let sent = 0;
  let retried = 0;
  for (const row of rows ?? []) {
    try {
      const result = await telegram("sendMessage", { chat_id: row.telegram_chat_id, text: row.message_text });
      if (result.httpOk && result.data?.ok) {
        await rpc("complete_telegram_outbox", { p_id: row.id });
        sent++;
      } else {
        const description = String(result.data?.description ?? "Telegram API rejected the message");
        await rpc("fail_telegram_outbox", { p_id: row.id, p_error: description });
        retried++;
      }
    } catch (error) {
      const description = error instanceof Error ? error.message : "Network error";
      try { await rpc("fail_telegram_outbox", { p_id: row.id, p_error: description }); } catch (markError) {
        console.error("Could not reschedule Telegram outbox item", row.id, markError);
      }
      retried++;
    }
  }
  return { claimed: rows?.length ?? 0, sent, retried };
}
async function redeemLinkToken(token: string, chatId: number) {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(token));
  const tokenHash = Array.from(new Uint8Array(digest), (b) => b.toString(16).padStart(2, "0")).join("");
  return await rpc("consume_telegram_link_token", { p_token_hash: tokenHash, p_chat_id: chatId });
}
async function registerTelegramUser(chatId: number, telegramUserId: number, phone: string, fullName: string) {
  const email = `telegram-${chatId}@telegram.nazar.invalid`;
  const passwordBytes = crypto.getRandomValues(new Uint8Array(32));
  const password = Array.from(passwordBytes, b => b.toString(16).padStart(2, "0")).join("") + "aA1!";
  const response = await fetch(`${SUPABASE_URL}/auth/v1/admin/users`, {
    method: "POST",
    headers: HEADERS,
    body: JSON.stringify({ email, password, email_confirm: true, user_metadata: { full_name: fullName, phone, preferred_language: "uz", registration_source: "telegram" } }),
  });
  const result = await response.json().catch(() => ({}));
  if (!response.ok || !result.id) throw new Error("Telegram registration failed: " + String(result.msg ?? result.message ?? response.status));
  await rpc("telegram_bot_link_chat", { p_chat_id: chatId, p_user_id: result.id });
  return result.id as string;
}
async function linkedUser(chatId: number) {
  const rows = await rest(`telegram_chat_links?telegram_chat_id=eq.${chatId}&select=user_id`);
  return rows?.[0]?.user_id as string | undefined;
}
async function session(chatId: number) {
  const rows = await rest(`telegram_bot_sessions?telegram_chat_id=eq.${chatId}&select=*`);
  return rows?.[0] ?? null;
}
async function saveSession(chatId: number, userId: string, step: string, payload: Record<string, unknown>) {
  await rest("telegram_bot_sessions?on_conflict=telegram_chat_id", {
    method: "POST",
    headers: { Prefer: "resolution=merge-duplicates,return=minimal" },
    body: JSON.stringify({ telegram_chat_id: chatId, user_id: userId, flow: "customer_order", step, payload, updated_at: new Date().toISOString() }),
  });
}
async function clearSession(chatId: number) {
  await rest(`telegram_bot_sessions?telegram_chat_id=eq.${chatId}`, { method: "DELETE", headers: { Prefer: "return=minimal" } });
}
async function profile(userId: string) {
  const rows = await rest(`profiles?id=eq.${userId}&select=role,courier_enabled,courier_review,is_available`);
  return rows?.[0] ?? null;
}
async function showMyOrders(chatId: number, userId: string) {
  const rows = await rest(`orders?or=(customer_id.eq.${userId},courier_id.eq.${userId})&deleted_at=is.null&select=id,tracking_code,status,pickup_address,destination_address,weight_grams,transport_mode,created_at&order=created_at.desc&limit=8`);
  if (!rows?.length) return sendMessage(chatId, "Sizda hozircha buyurtmalar yo‘q.");
  const text = rows.map((o: any) =>
    `#${o.tracking_code ?? o.id}\nHolat: ${o.status}\n${o.pickup_address} → ${o.destination_address}\nOg‘irlik: ${o.weight_grams ? (o.weight_grams / 1000) + " kg" : "ko‘rsatilmagan"}`
  ).join("\n\n");
  return sendMessage(chatId, `Oxirgi buyurtmalaringiz:\n\n${text}`);
}
async function showOpenOrders(chatId: number, userId: string) {
  const p = await profile(userId);
  if (!p || (p.role !== "courier" && p.courier_enabled !== true)) {
    return sendMessage(chatId, "Yuklarni ko‘rish uchun bot orqali kuryerlik arizasini yuboring.");
  }
  if (p.courier_review !== "approved" || p.is_available !== true) {
    return sendMessage(chatId, "Buyurtmalarni qabul qilish uchun profilingiz tasdiqlangan va ish holatingiz faol bo‘lishi kerak.");
  }
  const rows = await rest("orders?status=eq.pending&courier_id=is.null&deleted_at=is.null&select=id,tracking_code,pickup_address,destination_address,parcel_description,weight_grams,transport_mode,created_at&order=created_at.desc&limit=8");
  if (!rows?.length) return sendMessage(chatId, "Hozircha ochiq buyurtmalar yo‘q.");
  for (const o of rows) {
    await sendMessage(chatId,
      `Yangi yuk #${o.tracking_code ?? o.id}\n${o.pickup_address} → ${o.destination_address}\n${o.parcel_description}\nOg‘irlik: ${o.weight_grams ? o.weight_grams / 1000 + " kg" : "—"}\nTransport: ${o.transport_mode ?? "—"}`,
      { reply_markup: { inline_keyboard: [[{ text: "Buyurtmani qabul qilish", callback_data: `accept:${o.id}` }]] } });
  }
}
async function beginOrder(chatId: number, userId: string) {
  await saveSession(chatId, userId, "pickup", {});
  await sendMessage(chatId, "Yangi buyurtma. Yuk olinadigan manzilni kiriting (kamida 5 belgi).");
}
const steps = [
  ["pickup", "Yuk olinadigan manzilni kiriting."],
  ["destination", "Yuk yetkaziladigan manzilni kiriting."],
  ["description", "Yuk haqida qisqacha ma’lumot yozing."],
  ["weight", "Yuk og‘irligini kilogrammda kiriting (masalan: 2.5)."],
  ["transport", "Transport turini tanlang: car — avtomobil, scooter — skuter, foot — piyoda."],
  ["sender_name", "Jo‘natuvchining ismini kiriting."],
  ["sender_phone", "Jo‘natuvchining telefon raqamini kiriting."],
  ["recipient_name", "Qabul qiluvchining ismini kiriting."],
  ["recipient_phone", "Qabul qiluvchining telefon raqamini kiriting."],
] as const;
async function handleOrderStep(chatId: number, userId: string, current: any, rawText: string) {
  const value = rawText.trim();
  const payload = { ...(current.payload ?? {}) };
  const index = steps.findIndex(([key]) => key === current.step);
  if (index < 0) { await clearSession(chatId); return sendMessage(chatId, "Buyurtma jarayoni bekor qilindi. /new orqali qayta boshlang."); }
  if (value.length < 2 || value.length > 500) return sendMessage(chatId, "Ma’lumot uzunligini tekshiring va qayta kiriting.");
  if (current.step === "weight") {
    const kg = Number(value.replace(",", "."));
    if (!Number.isFinite(kg) || kg <= 0 || kg > 100) return sendMessage(chatId, "Og‘irlik 0 dan katta va 100 kg dan oshmasligi kerak.");
    payload.weight_grams = Math.round(kg * 1000);
  } else if (current.step === "transport") {
    if (!["car", "scooter", "foot"].includes(value.toLowerCase())) return sendMessage(chatId, "Faqat car, scooter yoki foot deb kiriting.");
    payload.transport_mode = value.toLowerCase();
  } else {
    payload[current.step] = value;
  }
  if (index < steps.length - 1) {
    const next = steps[index + 1];
    await saveSession(chatId, userId, next[0], payload);
    return sendMessage(chatId, next[1]);
  }
  try {
    const result = await rpc("telegram_bot_create_order", {
      p_chat_id: chatId,
      p_pickup_address: payload.pickup,
      p_destination_address: payload.destination,
      p_parcel_description: payload.description,
      p_weight_grams: payload.weight_grams,
      p_transport_mode: payload.transport_mode,
      p_sender_name: payload.sender_name,
      p_sender_phone: payload.sender_phone,
      p_recipient_name: payload.recipient_name,
      p_recipient_phone: value,
    });
    await clearSession(chatId);
    return sendMessage(chatId, `Buyurtma yaratildi.\nTrek-kod: ${result.tracking_code ?? "—"}\nHolatini /orders orqali ko‘rishingiz mumkin.`);
  } catch (error) {
    console.error("Telegram order creation failed", error);
    await clearSession(chatId);
    return sendMessage(chatId, "Buyurtmani yaratib bo‘lmadi. Ma’lumotlarni tekshirib /new orqali qayta urinib ko‘ring.");
  }
}
async function handleText(chatId: number, rawText: string) {
  const text = rawText.trim();
  const menuCommands: Record<string, string> = { "📦 buyurtma yaratish": "/new", "📋 buyurtmalarim": "/orders", "🚚 ochiq yuklar": "/open", "👤 kuryer bo‘lish": "/courier", "🟢 ishga chiqish": "/available", "⚪ dam olish": "/offline", "❌ bekor qilish": "/cancel" };
  const normalizedText = menuCommands[text.toLowerCase()] ?? text;
  const command = normalizedText.split(/\s+/, 1)[0].split("@")[0].toLowerCase();
  if (command === "/courier") {
    const uid = await linkedUser(chatId);
    if (!uid) return sendMessage(chatId, "Avval ro‘yxatdan o‘ting: /start buyrug‘ini yuboring.", { reply_markup: REGISTER_KEYBOARD });
    try { await rpc("telegram_bot_request_courier", { p_chat_id: chatId }); return sendMessage(chatId, "Kuryerlik arizangiz qabul qilindi. Administrator tasdiqlagach, ochiq yuklarni ko‘ra olasiz.", { reply_markup: MAIN_KEYBOARD }); }
    catch { return sendMessage(chatId, "Kuryerlik arizasini yuborishda xatolik. Keyinroq urinib ko‘ring."); }
  }
  if (command === "/start") {
    const payload = text.match(/^\/start(?:@\w+)?\s+([a-f0-9]{64})$/i)?.[1];
    if (payload) {
      try {
        const linked = await redeemLinkToken(payload, chatId);
        await sendMessage(chatId, linked === true
          ? "Telegram akkauntingiz Nazar Express hisobiga bog‘landi."
          : "Havola yaroqsiz yoki muddati tugagan. /start orqali ro‘yxatdan o‘ting.", { reply_markup: MAIN_KEYBOARD });
      } catch { await sendMessage(chatId, "Ulanishda xatolik. Keyinroq qayta urinib ko‘ring."); }
    } else {
      const uid = await linkedUser(chatId);
      if (uid) {
        await sendMessage(chatId, "🚚 Nazar Express xizmatiga xush kelibsiz!\n📦 Shaharlararo va viloyatlararo posilkalarni bot orqali yuboring.\n📍 Buyurtmalaringiz holatini shu yerda kuzating.", { reply_markup: MAIN_KEYBOARD });
      } else {
        await sendMessage(chatId, "🚚 Nazar Express xizmatiga xush kelibsiz!\n📦 Buyurtma berish uchun avval telefon raqamingizni tasdiqlang. Pastdagi tugmani bosing va o‘z raqamingizni yuboring.", { reply_markup: REGISTER_KEYBOARD });
      }
    }
    return;
  }
  if (command === "/help") return sendMessage(chatId, "Buyruqlar:\n/new — yuk jo‘natish\n/orders — buyurtmalarim\n/open — kuryerlar uchun ochiq yuklar\n/courier — kuryerlik arizasi\n/cancel — joriy amalni bekor qilish", { reply_markup: MAIN_KEYBOARD });
  if (command === "/cancel") { await clearSession(chatId); return sendMessage(chatId, "Joriy amal bekor qilindi."); }

  const userId = await linkedUser(chatId);
  if (!userId) return sendMessage(chatId, "Avval /start yuborib, telefon raqamingizni ulashing.", { reply_markup: REGISTER_KEYBOARD });
  if (command === "/available" || command === "/offline") {
    try {
      const result = await rpc("telegram_bot_set_availability", { p_chat_id: chatId, p_available: command === "/available" });
      return sendMessage(chatId, result.is_available ? "Siz ishga chiqdingiz. Endi ochiq yuklarni ko‘rishingiz mumkin." : "Siz dam olish holatiga o‘tdingiz. Yangi buyurtmalar kelmaydi.", { reply_markup: MAIN_KEYBOARD });
    } catch {
      return sendMessage(chatId, "Bu amal faqat administrator tasdiqlagan kuryerlar uchun. Avval «Kuryer bo‘lish» orqali ariza yuboring.");
    }
  }
  if (command === "/new") return beginOrder(chatId, userId);
  if (command === "/orders") return showMyOrders(chatId, userId);
  if (command === "/open") return showOpenOrders(chatId, userId);

  const current = await session(chatId);
  if (current?.user_id === userId && current.flow === "customer_order") {
    return handleOrderStep(chatId, userId, current, text);
  }
  return sendMessage(chatId, "Buyruqni tushunmadim. /help yuboring.");
}
async function handleCallback(chatId: number, userId: string | undefined, data: string, callbackId: string) {
  if (data.startsWith("accept:")) {
    if (!userId) {
      await telegram("answerCallbackQuery", { callback_query_id: callbackId, text: "Avval akkauntingizni bog‘lang.", show_alert: true });
      return;
    }
    const orderId = data.slice("accept:".length);
    if (!/^[0-9a-f-]{36}$/i.test(orderId)) return;
    try {
      const result = await rpc("telegram_bot_accept_order", { p_chat_id: chatId, p_order_id: orderId });
      await telegram("answerCallbackQuery", { callback_query_id: callbackId, text: result.success ? "Buyurtma sizga biriktirildi." : "Buyurtma endi mavjud emas.", show_alert: true });
      if (result.success) await sendMessage(chatId, `Buyurtma qabul qilindi. Trek-kod: ${result.tracking_code ?? "—"}\nYetkazish holatini hozircha bot orqali kuzating.`);
    } catch {
      await telegram("answerCallbackQuery", { callback_query_id: callbackId, text: "Sizda bu buyurtmani qabul qilish huquqi yo‘q yoki xatolik yuz berdi.", show_alert: true });
    }
  }
}

Deno.serve(async (req: Request) => {
  if (!BOT_TOKEN || !SUPABASE_URL || !SERVICE_ROLE_KEY) {
    return Response.json({ ok: false, error: "Required server secrets are missing." }, { status: 503 });
  }
  let WEBHOOK_SECRET: string;
  let WORKER_SECRET: string;
  try {
    [WEBHOOK_SECRET, WORKER_SECRET] = await Promise.all([
      runtimeSecret("telegram_webhook_secret"),
      runtimeSecret("telegram_worker_secret"),
    ]);
  } catch {
    return Response.json({ ok: false, error: "Runtime secrets are unavailable." }, { status: 503 });
  }
  if (!WEBHOOK_SECRET || !WORKER_SECRET) return Response.json({ ok: false, error: "Runtime secrets are unavailable." }, { status: 503 });
  const url = new URL(req.url);
  if (req.method === "GET") return new Response("Nazar Express Telegram bot is ready.", { status: 200 });
  if (url.searchParams.get("worker") === "1") {
    if (!WORKER_SECRET || req.headers.get("x-worker-secret") !== WORKER_SECRET) {
      return Response.json({ ok: false, error: "Unauthorized" }, { status: 401 });
    }
    try {
      const result = await deliverOutboxBatch();
      return Response.json({ ok: true, ...result });
    } catch (error) {
      console.error("Telegram outbox worker failed", error);
      return Response.json({ ok: false, error: "Outbox processing failed." }, { status: 503 });
    }
  }
  if (req.method !== "POST") return new Response("Method not allowed", { status: 405 });
  if (url.searchParams.get("register") === "1") {
    if (req.headers.get("x-admin-secret") !== WEBHOOK_SECRET) return Response.json({ ok: false, error: "Unauthorized" }, { status: 401 });
    const result = await telegram("setWebhook", {
      url: WEBHOOK_URL, secret_token: WEBHOOK_SECRET,
      allowed_updates: ["message", "callback_query"], drop_pending_updates: false,
    });
    if (!result.httpOk || !result.data?.ok) return Response.json({ ok: false, error: "Telegram webhook registration failed." }, { status: 502 });
    return Response.json({ ok: true, description: result.data.description ?? "Webhook registered." });
  }
  if (req.headers.get("x-telegram-bot-api-secret-token") !== WEBHOOK_SECRET) return new Response("Unauthorized", { status: 401 });
  let update: any;
  try { update = await req.json(); } catch { return new Response("Invalid JSON", { status: 400 }); }
  const updateId = update?.update_id;
  if (!Number.isSafeInteger(updateId) || updateId <= 0) return new Response("Invalid update id", { status: 400 });
  let claim: Awaited<ReturnType<typeof claimWebhookUpdate>>;
  try {
    claim = await claimWebhookUpdate(updateId, rpc);
  } catch (error) {
    console.error("Telegram update claim failed", error);
    return new Response("Temporary processing error", { status: 503 });
  }
  const claimResponse = webhookClaimResponse(claim);
  if (claimResponse) return claimResponse;
  if (claim.status !== "claimed") return new Response("Temporary processing error", { status: 503 });

  try {
    if (update.callback_query) {
      const query = update.callback_query;
      const chatId = query.message?.chat?.id;
      if (typeof chatId === "number") await handleCallback(chatId, await linkedUser(chatId), String(query.data ?? ""), query.id);
    } else {
      const message = update.message;
      const chatId = message?.chat?.id;
      if (typeof chatId === "number" && message?.contact) {
        const contact = message.contact;
        const senderId = message.from?.id;
        if (contact.user_id !== senderId) {
          await sendMessage(chatId, "Iltimos, faqat o‘zingizning telefon raqamingizni tugma orqali yuboring.", { reply_markup: REGISTER_KEYBOARD });
        } else {
          try {
            const fullName = [message.from?.first_name, message.from?.last_name].filter(Boolean).join(" ").trim() || "Telegram foydalanuvchisi";
            await registerTelegramUser(chatId, senderId, String(contact.phone_number ?? ""), fullName);
            await sendMessage(chatId, "Ro‘yxatdan o‘tish muvaffaqiyatli yakunlandi. Endi buyurtma yaratishingiz mumkin.", { reply_markup: MAIN_KEYBOARD });
          } catch (error) {
            console.error("Telegram registration failed", error);
            await sendMessage(chatId, "Ro‘yxatdan o‘tishda xatolik yuz berdi. /start orqali qayta urinib ko‘ring.", { reply_markup: REGISTER_KEYBOARD });
          }
        }
      } else {
        const text = message?.text;
        if (typeof chatId === "number" && typeof text === "string") await handleText(chatId, text);
      }
    }
  } catch (error) {
    console.error("Telegram update processing failed", error);
    return await webhookProcessingFailure(updateId, claim.claim_token, rpc);
  }

  try {
    const completed = await completeWebhookUpdate(updateId, claim.claim_token, rpc);
    if (!completed) {
      return webhookCompletionFailure(updateId, new Error("Completion RPC returned false"));
    }
  } catch (error) {
    return webhookCompletionFailure(updateId, error);
  }

  return new Response("ok", { status: 200 });
});
