import { webhookProcessingFailure, type RpcCall } from "./webhook_retry.ts";

Deno.test("failed webhook processing releases the claimed update and returns 503", async () => {
  let calledName = "";
  let calledArgs: Record<string, unknown> = {};
  const rpc: RpcCall = async (name, args) => {
    calledName = name;
    calledArgs = args;
    return true;
  };

  const response = await webhookProcessingFailure(12345, rpc, () => {});

  if (calledName !== "release_telegram_update") throw new Error("release RPC was not called");
  if (calledArgs.p_update_id !== 12345) throw new Error("wrong update id was released");
  if (response.status !== 503) throw new Error(`expected 503, got ${response.status}`);
  if (await response.text() !== "Temporary processing error") throw new Error("unexpected response body");
});

Deno.test("release RPC failure is logged and still returns 503 for Telegram retry", async () => {
  let logged = false;
  const rpc: RpcCall = async () => {
    throw new Error("temporary database failure");
  };

  const response = await webhookProcessingFailure(67890, rpc, (message) => {
    if (message !== "Could not release failed Telegram update") throw new Error("unexpected log message");
    logged = true;
  });

  if (!logged) throw new Error("release failure was not logged");
  if (response.status !== 503) throw new Error(`expected 503, got ${response.status}`);
});
