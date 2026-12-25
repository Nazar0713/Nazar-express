import "jsr:@supabase/functions-js/edge-runtime.d.ts";

const hookSecret = Deno.env.get("NAZAR_TELEGRAM_HOOK_SECRET") ?? "";
const botToken = Deno.env.get("TELEGRAM_BOT_TOKEN") ?? "";
const adminChatIds = (Deno.env.get("TELEGRAM_ADMIN_CHAT_IDS") ?? "")
  .split(",")
  .map((value) => value.trim())
  .filter((value) => /^-?\d{5,20}$/.test(value))
  .slice(0, 20);

Deno.serve(async (request: Request) => {
  if (request.method !== "POST") {
    return json({ error: "Method not allowed" }, 405);
  }
  if (!hookSecret || !botToken || adminChatIds.length === 0) {
    return json({ error: "Notification secrets are not configured" }, 503);
  }

  const supplied = request.headers.get("x-nazar-hook-secret") ?? "";
  if (!constantTimeEqual(supplied, hookSecret)) {
    return json({ error: "Unauthorized" }, 401);
  }

  let payload: Record<string, unknown>;
  try {
    payload = await request.json();
  } catch {
    return json({ error: "Invalid JSON" }, 400);
  }

  // Accept only Supabase Database Webhook events from the orders table.
  if (payload.table !== "orders" || payload.schema !== "public") {
    return json({ error: "Unsupported source" }, 400);
  }
  const eventType = String(payload.type ?? "").toUpperCase();
  if (eventType !== "INSERT" && eventType !== "UPDATE") {
    return json({ ignored: true }, 200);
  }

  const record = asRecord(payload.record);
  const oldRecord = asRecord(payload.old_record);
  if (!record || record.deleted_at != null) {
    return json({ ignored: true }, 200);
  }

  const status = safe(record.status, 32);
  const previousStatus = safe(oldRecord?.status, 32);
  let title = "";
  if (eventType === "INSERT" && status === "pending") {
    title = "Yangi buyurtma";
  } else if (eventType === "UPDATE" && status && status !== previousStatus) {
    title = "Buyurtma holati o‘zgardi";
  } else {
    return json({ ignored: true }, 200);
  }

  const tracking = safe(record.tracking_code, 24);
  const message = [
    "NAZAR EXPRESS",
    title,
    tracking ? `Trek-kod: ${tracking}` : "",
    status ? `Holat: ${status}` : "",
  ].filter(Boolean).join("\n");

  const results = await Promise.all(adminChatIds.map(async (chatId) => {
    try {
      const response = await fetch(
        `https://api.telegram.org/bot${botToken}/sendMessage`,
        {
          method: "POST",
          headers: { "content-type": "application/json" },
          body: JSON.stringify({
            chat_id: chatId,
            text: message,
            disable_web_page_preview: true,
          }),
        },
      );
      const result = await response.json().catch(() => ({}));
      return response.ok && result?.ok === true;
    } catch {
      return false;
    }
  }));

  const sent = results.filter(Boolean).length;
  const failed = results.length - sent;
  return json({ sent, failed }, failed > 0 ? 502 : 200);
});

function asRecord(value: unknown): Record<string, unknown> | null {
  return value !== null && typeof value === "object" && !Array.isArray(value)
    ? value as Record<string, unknown>
    : null;
}

function safe(value: unknown, maxLength: number): string {
  return typeof value === "string"
    ? value.replace(/[\r\n\t]/g, " ").slice(0, maxLength)
    : "";
}

function constantTimeEqual(left: string, right: string): boolean {
  const encoder = new TextEncoder();
  const a = encoder.encode(left);
  const b = encoder.encode(right);
  if (a.length !== b.length) return false;
  let difference = 0;
  for (let index = 0; index < a.length; index++) {
    difference |= a[index] ^ b[index];
  }
  return difference === 0;
}

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json" },
  });
}
