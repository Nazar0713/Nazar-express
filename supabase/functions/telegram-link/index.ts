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
  if (!url || !anonKey || !serviceKey || !/^[A-Za-z0-9_]{5,32}$/.test(botUsername)) {
    return json({ ok: false, error: "Server configuration is incomplete." }, 503);
  }

  const jwt = (req.headers.get("Authorization") ?? "").replace(/^Bearer\\s+/i, "");
  if (!jwt) return json({ ok: false, error: "Authentication required." }, 401);
  const authClient = createClient(url, anonKey, { global: { headers: { Authorization: `Bearer ${jwt}` } } });
  const { data, error } = await authClient.auth.getUser(jwt);
  if (error || !data.user) return json({ ok: false, error: "Invalid session." }, 401);

  const admin = createClient(url, serviceKey);
  const tokenBytes = crypto.getRandomValues(new Uint8Array(32));
  const token = Array.from(tokenBytes, (b) => b.toString(16).padStart(2, "0")).join("");
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(token));
  const tokenHash = Array.from(new Uint8Array(digest), (b) => b.toString(16).padStart(2, "0")).join("");
  const { error: cleanupError } = await admin.from("telegram_link_tokens").delete().eq("user_id", data.user.id).is("consumed_at", null);\n  if (cleanupError) return json({ ok: false, error: "Could not prepare a secure link. Try again." }, 500);\n  const { error: insertError } = await admin.from("telegram_link_tokens").insert({
    token_hash: tokenHash,
    user_id: data.user.id,
    expires_at: new Date(Date.now() + 10 * 60 * 1000).toISOString(),
  });
  if (insertError) {
    console.error("Telegram link token insert failed", insertError.message);
    return json({ ok: false, error: "Could not create a Telegram link. Try again." }, 500);
  }
  return json({
    ok: true,
    expires_in_seconds: 600,
    deep_link: `https://t.me/${botUsername}?start=${token}`,
  });
});
