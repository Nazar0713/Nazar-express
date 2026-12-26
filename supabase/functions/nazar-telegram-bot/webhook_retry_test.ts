import {
  claimWebhookUpdate,
  createTelegramOrder,
  completeWebhookUpdate,
  webhookClaimResponse,
  webhookCompletionFailure,
  webhookProcessingFailure,
  type RpcCall,
} from "./webhook_retry.ts";

Deno.test("new update receives a fenced claim token", async () => {
  let calledName = "";
  let calledArgs: Record<string, unknown> = {};
  const rpc: RpcCall = async (name, args) => {
    calledName = name;
    calledArgs = args;
    return { status: "claimed", claim_token: "claim-token-1" };
  };

  const claim = await claimWebhookUpdate(12345, rpc);
  if (calledName !== "claim_telegram_update_v2") throw new Error("v2 claim RPC was not called");
  if (calledArgs.p_update_id !== 12345) throw new Error("wrong update id was claimed");
  if (claim.status !== "claimed" || claim.claim_token !== "claim-token-1") {
    throw new Error("claim token was not returned");
  }
  if (webhookClaimResponse(claim) !== null) throw new Error("claimed update should continue processing");
});

Deno.test("active lease returns 503 so Telegram keeps retrying", () => {
  const response = webhookClaimResponse({ status: "busy" });
  if (response?.status !== 503) throw new Error("busy update must return 503");
});

Deno.test("completed update is acknowledged without processing again", () => {
  const response = webhookClaimResponse({ status: "processed" });
  if (response?.status !== 200) throw new Error("processed update must return 200");
});

Deno.test("invalid claim state returns 400", () => {
  const response = webhookClaimResponse({ status: "invalid" });
  if (response?.status !== 400) throw new Error("invalid update must return 400");
});

Deno.test("completion RPC receives the exact update and fencing token", async () => {
  let calledName = "";
  let calledArgs: Record<string, unknown> = {};
  const rpc: RpcCall = async (name, args) => {
    calledName = name;
    calledArgs = args;
    return true;
  };

  const completed = await completeWebhookUpdate(67890, "token-xyz", rpc);
  if (!completed) throw new Error("completion should succeed");
  if (calledName !== "complete_telegram_update_v2") throw new Error("wrong completion RPC");
  if (calledArgs.p_update_id !== 67890 || calledArgs.p_claim_token !== "token-xyz") {
    throw new Error("completion RPC received wrong claim identity");
  }
});

Deno.test("processing failure releases only the matching claim and returns 503", async () => {
  let calledName = "";
  let calledArgs: Record<string, unknown> = {};
  const rpc: RpcCall = async (name, args) => {
    calledName = name;
    calledArgs = args;
    return true;
  };

  const response = await webhookProcessingFailure(12345, "token-abc", rpc, () => {});
  if (calledName !== "release_telegram_update_v2") throw new Error("v2 release RPC was not called");
  if (calledArgs.p_update_id !== 12345 || calledArgs.p_claim_token !== "token-abc") {
    throw new Error("release RPC received wrong claim identity");
  }
  if (response.status !== 503) throw new Error("processing failure must return 503");
});

Deno.test("release RPC failure is logged and lease fallback still returns 503", async () => {
  let logged = false;
  const rpc: RpcCall = async () => {
    throw new Error("temporary database failure");
  };

  const response = await webhookProcessingFailure(67890, "token-def", rpc, (message) => {
    if (message !== "Could not release failed Telegram update") throw new Error("unexpected log message");
    logged = true;
  });

  if (!logged) throw new Error("release failure was not logged");
  if (response.status !== 503) throw new Error("release failure must return 503");
});

Deno.test("completion failure returns 503 without releasing a possibly completed side effect", () => {
  let logged = false;
  const response = webhookCompletionFailure(222, new Error("database timeout"), (message) => {
    if (!message.includes("222")) throw new Error("update id missing from completion log");
    logged = true;
  });
  if (!logged) throw new Error("completion failure was not logged");
  if (response.status !== 503) throw new Error("completion failure must return 503");
});

Deno.test("Telegram order creation always carries the same update idempotency key", async () => {
  const calls: Array<{ name: string; args: Record<string, unknown> }> = [];
  const rpc: RpcCall = async (name, args) => {
    calls.push({ name, args });
    return { success: true, order_id: "order-1", tracking_code: "NX-001" };
  };
  const order = {
    p_chat_id: 555,
    p_pickup_address: "Pickup address",
    p_destination_address: "Destination address",
    p_parcel_description: "Parcel",
    p_weight_grams: 1000,
    p_transport_mode: "car",
    p_sender_name: "Sender",
    p_sender_phone: "+998901234567",
    p_recipient_name: "Recipient",
    p_recipient_phone: "+998909876543",
  };

  const first = await createTelegramOrder(7654321, order, rpc);
  const retry = await createTelegramOrder(7654321, order, rpc);

  if (calls.length !== 2) throw new Error("expected two simulated attempts");
  for (const call of calls) {
    if (call.name !== "telegram_bot_create_order") throw new Error("wrong order RPC");
    if (call.args.p_update_id !== 7654321) throw new Error("retry did not reuse the update id");
  }
  if (JSON.stringify(first) !== JSON.stringify(retry)) throw new Error("simulated retry result differs");
});

Deno.test("Telegram order creation rejects invalid idempotency keys", async () => {
  let called = false;
  const rpc: RpcCall = async () => { called = true; return {}; };
  let rejected = false;
  try {
    await createTelegramOrder(0, {}, rpc);
  } catch {
    rejected = true;
  }
  if (!rejected || called) throw new Error("invalid update id must be rejected before RPC");
});
