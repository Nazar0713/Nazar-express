import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ ok: false, error: "Method not allowed" }, 405);

  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  const token = Deno.env.get("TELEGRAM_BOT_TOKEN") ?? "";
  const webhookSecret = Deno.env.get("TELEGRAM_WEBHOOK_SECRET") ?? "";
  if (!supabaseUrl || !anonKey || !serviceKey || !token || !webhookSecret) {
    return json({ ok: false, error: "Server configuration is incomplete." }, 503);
  }

  const authHeader = req.headers.get("Authorization") ?? "";
  const jwt = authHeader.replace(/^Bearer\s+/i, "");
  if (!jwt) return json({ ok: false, error: "Authentication required." }, 401);
  const authClient = createClient(supabaseUrl, anonKey, { global: { headers: { Authorization: `Bearer ${jwt}` } } });
  const { data: userData, error: authError } = await authClient.auth.getUser(jwt);
  if (authError || !userData.user) return json({ ok: false, error: "Invalid session." }, 401);

  const admin = createClient(supabaseUrl, serviceKey);
  const { data: membership, error: memberError } = await admin
    .from("admin_memberships").select("staff_role,is_active")
    .eq("user_id", userData.user.id).eq("is_active", true).maybeSingle();
  if (memberError || !membership || !["super_admin", "admin"].includes(membership.staff_role)) {
    return json({ ok: false, error: "Administrator permission required." }, 403);
  }

  let input: Record<string, unknown>;
  try { input = await req.json(); } catch { return json({ ok: false, error: "Invalid JSON." }, 400); }
  const action = String(input.action ?? "");
  const api = async (method: string, body?: unknown) => {
    const response = await fetch(`https://api.telegram.org/bot${token}/${method}`, {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify(body ?? {}),
    });
    const data = await response.json().catch(() => ({}));
    if (!response.ok || !data.ok) throw new Error(String(data.description ?? "Telegram API request failed."));
    return data.result;
  };
  const log = async (success: boolean, detail: Record<string, unknown> = {}) => {
    await admin.from("telegram_bot_admin_logs").insert({
      actor_id: userData.user.id, action, success, detail,
    });
  };

  try {
    if (action === "status") {
      const [bot, webhook] = await Promise.all([api("getMe"), api("getWebhookInfo")]);
      await log(true, { action, webhook_pending: Number(webhook.pending_update_count ?? 0) });
      return json({ ok: true, bot: { id: bot.id, username: bot.username, first_name: bot.first_name }, webhook: {
        configured: Boolean(webhook.url), pending_updates: webhook.pending_update_count ?? 0,
        last_error_date: webhook.last_error_date ?? null,
        last_error_message: webhook.last_error_message ?? null,
        allowed_updates: webhook.allowed_updates ?? [],
      } });
    }
    if (action === "register_webhook") {
      const url = `${supabaseUrl}/functions/v1/nazar-telegram-bot`;
      const result = await api("setWebhook", {
        url, secret_token: webhookSecret, allowed_updates: ["message"], drop_pending_updates: false,
      });
      await log(true, { action, description: result.description ?? "Webhook registered" });
      return json({ ok: true, message: "Webhook muvaffaqiyatli ro‘yxatdan o‘tkazildi." });
    }
    if (action === "test_message") {
      const chatId = String(input.chat_id ?? "").trim();
      if (!/^-?\d{5,20}$/.test(chatId)) return json({ ok: false, error: "Telegram chat ID noto‘g‘ri." }, 400);
      await api("sendMessage", { chat_id: chatId, text: "Nazar Express: Telegram bot sinov xabari muvaffaqiyatli yuborildi." });
      // Do not persist Telegram chat identifiers in the general admin audit log.
      await log(true, { action });
      return json({ ok: true, message: "Sinov xabari yuborildi." });
    }
    if (action === "get_settings") {
      const { data, error } = await admin.from("telegram_bot_settings").select("notify_new_order,notify_courier_assigned,notify_order_completed,notify_order_progress,updated_at").eq("id", true).single();
      if (error) throw error;
      const { data: logs } = await admin.from("telegram_bot_admin_logs").select("action,success,detail,created_at").order("created_at", { ascending: false }).limit(20);
      const queueStatuses = ["pending", "processing", "sent", "failed", "skipped"];
      const queueEntries = await Promise.all(queueStatuses.map(async (status) => {
        const { count, error: countError } = await admin
          .from("telegram_notification_outbox")
          .select("id", { count: "exact", head: true })
          .eq("status", status);
        if (countError) throw countError;
        return [status, count ?? 0] as const;
      }));
      return json({ ok: true, settings: data, logs: logs ?? [], queue: Object.fromEntries(queueEntries) });
    }
    if (action === "retry_failed") {
      const { data: retried, error } = await admin
        .from("telegram_notification_outbox")
        .update({
          status: "pending",
          attempts: 0,
          next_attempt_at: new Date().toISOString(),
          locked_at: null,
          sent_at: null,
          last_error: null,
        })
        .eq("status", "failed")
        .select("id");
      if (error) throw error;
      const count = retried?.length ?? 0;
      await log(true, { action, count });
      return json({ ok: true, message: `${count} ta xabar qayta yuborish navbatiga qo‘shildi.` });
    }
    if (action === "save_settings") {
      const patch = {
        id: true,
        notify_new_order: input.notify_new_order === true,
        notify_courier_assigned: input.notify_courier_assigned === true,
        notify_order_completed: input.notify_order_completed === true,
        notify_order_progress: input.notify_order_progress === true,
        updated_at: new Date().toISOString(),
        updated_by: userData.user.id,
      };
      const { error } = await admin.from("telegram_bot_settings").upsert(patch, { onConflict: "id" });
      if (error) throw error;
      await log(true, { action, ...patch, updated_by: undefined });
      return json({ ok: true, message: "Sozlamalar saqlandi." });
    }
    return json({ ok: false, error: "Unknown action." }, 400);
  } catch (error) {
    await log(false, { error: String(error).slice(0, 300) });
    return json({ ok: false, error: String(error).slice(0, 300) }, 502);
  }
});
