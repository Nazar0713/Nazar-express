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
  if (req.method !== "POST") return json({ ok: false, error: "Method not allowed." }, 405);

  const url = Deno.env.get("SUPABASE_URL") ?? "";
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  const botUsername = Deno.env.get("TELEGRAM_BOT_USERNAME") ?? "";
  if (!url || !anonKey || !serviceKey) return json({ ok: false, error: "Server configuration is incomplete." }, 503);

  const jwt = (req.headers.get("Authorization") ?? "").replace(/^Bearer\\s+/i, "");
  if (!jwt) return json({ ok: false, error: "Authentication required." }, 401);
  const authClient = createClient(url, anonKey, { global: { headers: { Authorization: `Bearer ${jwt}` } } });
  const { data, error } = await authClient.auth.getUser(jwt);
  if (error || !data.user) return json({ ok: false, error: "Invalid session." }, 401);

  const admin = createClient(url, serviceKey);
  let input: Record<string, unknown> = {};
  try { input = await req.json(); } catch { /* default to create_link for older app builds */ }
  const action = String(input.action ?? "create_link");
  const userId = data.user.id;

  if (action === "status") {
    const { data: link, error: linkError } = await admin
      .from("telegram_chat_links").select("linked_at")
      .eq("user_id", userId).maybeSingle();
    if (linkError) return json({ ok: false, error: "Telegram ulanish holatini tekshirib bo‘lmadi." }, 500);
    return json({ ok: true, linked: Boolean(link), linked_at: link?.linked_at ?? null });
  }

  if (action === "unlink") {
    const [{ error: linkError }, { error: tokenError }] = await Promise.all([
      admin.from("telegram_chat_links").delete().eq("user_id", userId),
      admin.from("telegram_link_tokens").delete().eq("user_id", userId),
    ]);
    if (linkError || tokenError) return json({ ok: false, error: "Telegram akkauntini uzib bo‘lmadi." }, 500);
    return json({ ok: true, linked: false, message: "Telegram akkaunti uzildi." });
  }

  if (action !== "create_link") return json({ ok: false, error: "Unknown action." }, 400);
  if (!/^[A-Za-z0-9_]{5,32}$/.test(botUsername)) {
    return json({ ok: false, error: "Telegram bot username serverda sozlanmagan." }, 503);
  }

  const tokenBytes = crypto.getRandomValues(new Uint8Array(32));
  const token = Array.from(tokenBytes, (b) => b.toString(16).padStart(2, "0")).join("");
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(token));
  const tokenHash = Array.from(new Uint8Array(digest), (b) => b.toString(16).padStart(2, "0")).join("");

  const { error: cleanupError } = await admin.from("telegram_link_tokens")
    .delete().eq("user_id", userId).is("consumed_at", null);
  if (cleanupError) return json({ ok: false, error: "Xavfsiz havola tayyorlanmadi. Qayta urinib ko‘ring." }, 500);

  const { error: insertError } = await admin.from("telegram_link_tokens").insert({
    token_hash: tokenHash,
    user_id: userId,
    expires_at: new Date(Date.now() + 10 * 60 * 1000).toISOString(),
  });
  if (insertError) {
    console.error("Telegram link token insert failed", insertError.message);
    return json({ ok: false, error: "Telegram havolasini yaratib bo‘lmadi." }, 500);
  }

  return json({
    ok: true,
    linked: false,
    expires_in_seconds: 600,
    deep_link: `https://t.me/${botUsername}?start=${token}`,
  });
});
