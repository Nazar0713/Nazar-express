import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return json({ ok: false, error: "Method not allowed." }, 405);

  const expected = Deno.env.get("TELEGRAM_DISPATCH_SECRET") ?? "";
  const supplied = req.headers.get("x-dispatch-secret") ?? "";
  if (!expected || !supplied || supplied !== expected) {
    return json({ ok: false, error: "Unauthorized." }, 401);
  }

  const url = Deno.env.get("SUPABASE_URL") ?? "";
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  const botToken = Deno.env.get("TELEGRAM_BOT_TOKEN") ?? "";
  if (!url || !serviceKey || !botToken) {
    return json({ ok: false, error: "Server configuration is incomplete." }, 503);
  }

  const admin = createClient(url, serviceKey);
  const { error: wakeError } = await admin
    .from("telegram_dispatch_wakeups").delete().eq("id", true);
  if (wakeError) {
    console.error("Could not clear Telegram dispatcher wake-up", wakeError.message);
  }
  const { data: jobs, error: claimError } = await admin.rpc(
    "claim_telegram_notification_batch",
    { p_limit: 50 },
  );
  if (claimError) {
    console.error("Telegram outbox claim failed", claimError.message);
    return json({ ok: false, error: "Could not claim notification jobs." }, 500);
  }

  let sent = 0;
  let retried = 0;
  let failed = 0;
  let skipped = 0;

  for (const job of (jobs ?? []) as Array<Record<string, unknown>>) {
    const id = String(job.id ?? "");
    const chatId = job.chat_id;
    if (!id) continue;

    if (chatId === null || chatId === undefined) {
      await admin.rpc("finish_telegram_notification", {
        p_id: id,
        p_success: false,
        p_error: "SKIP: Telegram account is no longer linked.",
      });
      skipped++;
      continue;
    }

    const type = String(job.notification_type ?? "");
    const sourceTitle = String(job.title ?? "");
    let title = "Buyurtma holati yangilandi";
    let body = "Buyurtmangiz holatini Nazar Express ilovasida tekshiring.";
    if (type === "new_order") {
      title = "Yangi buyurtma";
      body = "Yangi yetkazib berish buyurtmasi mavjud. Tafsilotlarni ilovada ko‘ring.";
    } else if (type === "order_status" && sourceTitle === "Kuryer biriktirildi") {
      title = "Kuryer biriktirildi";
      body = "Buyurtmangizga kuryer biriktirildi.";
    } else if (type === "order_status" && sourceTitle === "Buyurtma yetkazildi") {
      title = "Buyurtma yetkazildi";
      body = "Buyurtmangiz yetkazildi deb belgilandi.";
    }
    const message = ["Nazar Express", title, body].join("\n");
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
          signal: AbortSignal.timeout(8000),
        },
      );
      const result = await response.json().catch(() => ({}));
      if (response.ok && result?.ok === true) {
        const { error } = await admin.rpc("finish_telegram_notification", {
          p_id: id, p_success: true, p_error: null,
        });
        if (error) throw error;
        sent++;
      } else {
        const description = safeText(result?.description ?? `Telegram HTTP ${response.status}`, 400);
        const { error } = await admin.rpc("finish_telegram_notification", {
          p_id: id, p_success: false, p_error: description,
        });
        if (error) throw error;
        retried++;
      }
    } catch (error) {
      const detail = safeText(error instanceof Error ? error.message : String(error), 400);
      const { error: finishError } = await admin.rpc("finish_telegram_notification", {
        p_id: id, p_success: false, p_error: detail,
      });
      if (finishError) {
        console.error("Could not update Telegram delivery state", finishError.message);
        failed++;
      } else {
        retried++;
      }
    }
  }

  return json({ ok: true, processed: (jobs ?? []).length, sent, retried, failed, skipped });
});

function safeText(value: unknown, maxLength: number): string {
  return typeof value === "string"
    ? value.replace(/[\r\n\t]+/g, " ").slice(0, maxLength)
    : "";
}
