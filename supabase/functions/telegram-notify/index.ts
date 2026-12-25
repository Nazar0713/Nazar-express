import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, x-nazar-hook-secret",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const hookSecret = Deno.env.get("NAZAR_TELEGRAM_HOOK_SECRET");
  const supplied = req.headers.get("x-nazar-hook-secret");
  if (!hookSecret || !supplied || supplied !== hookSecret) {
    return json({ error: "Unauthorized" }, 401);
  }

  const token = Deno.env.get("TELEGRAM_BOT_TOKEN");
  const chatIds = (Deno.env.get("TELEGRAM_ADMIN_CHAT_IDS") ?? "")
    .split(",").map((v) => v.trim()).filter(Boolean);
  if (!token || chatIds.length === 0) {
    return json({ error: "Telegram secrets are not configured" }, 503);
  }

  let payload: Record<string, unknown>;
  try { payload = await req.json(); } catch { return json({ error: "Invalid JSON" }, 400); }

  const allowedEvents = new Set(["new_order", "order_accepted", "order_status_changed", "courier_review"]);
  const event = String(payload.event ?? "");
  if (!allowedEvents.has(event)) return json({ error: "Unsupported event" }, 400);

  // Deliberately exclude phone numbers, exact addresses and GPS coordinates from Telegram.
  const tracking = safe(payload.tracking_code, 32);
  const status = safe(payload.status, 48);
  const city = safe(payload.city, 64);
  const title = ({
    new_order: "Yangi buyurtma",
    order_accepted: "Kuryer buyurtmani qabul qildi",
    order_status_changed: "Buyurtma holati o‘zgardi",
    courier_review: "Kuryer tekshiruvi",
  } as Record<string, string>)[event];
  const lines = [`Nazar Express — ${title}`];
  if (tracking) lines.push(`Trek-kod: ${tracking}`);
  if (status) lines.push(`Holat: ${status}`);
  if (city) lines.push(`Shahar: ${city}`);
  const message = lines.join("\n");

  const results = await Promise.all(chatIds.map(async (chat_id) => {
    const response = await fetch(`https://api.telegram.org/bot${token}/sendMessage`, {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ chat_id, text: message, disable_web_page_preview: true }),
    });
    return { ok: response.ok, status: response.status };
  }));
  const failed = results.filter((r) => !r.ok).length;
  return json({ sent: results.length - failed, failed }, failed ? 502 : 200);
});

function safe(value: unknown, max: number): string {
  return typeof value === "string" ? value.replace(/[\r\n\t]/g, " ").slice(0, max) : "";
}
function json(value: unknown, status = 200) {
  return new Response(JSON.stringify(value), {
    status,
    headers: { ...cors, "content-type": "application/json" },
  });
}
