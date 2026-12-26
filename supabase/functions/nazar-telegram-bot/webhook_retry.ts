export type RpcCall = (name: string, args: Record<string, unknown>) => Promise<unknown>;
export type ErrorLogger = (message: string, error: unknown) => void;

export type WebhookClaim =
  | { status: "claimed"; claim_token: string }
  | { status: "busy" | "processed" | "invalid" };

export async function claimWebhookUpdate(
  updateId: number,
  rpc: RpcCall,
): Promise<WebhookClaim> {
  const result = await rpc("claim_telegram_update_v2", { p_update_id: updateId });
  if (!result || typeof result !== "object" || !("status" in result)) {
    throw new Error("Unexpected Telegram claim response");
  }

  const claim = result as Record<string, unknown>;
  if (claim.status === "claimed" && typeof claim.claim_token === "string") {
    return { status: "claimed", claim_token: claim.claim_token };
  }
  if (claim.status === "busy" || claim.status === "processed" || claim.status === "invalid") {
    return { status: claim.status };
  }
  throw new Error("Unexpected Telegram claim state");
}

export function webhookClaimResponse(claim: WebhookClaim): Response | null {
  if (claim.status === "claimed") return null;
  if (claim.status === "processed") return new Response("ok", { status: 200 });
  if (claim.status === "busy") return new Response("Temporary processing error", { status: 503 });
  return new Response("Invalid update id", { status: 400 });
}

export async function completeWebhookUpdate(
  updateId: number,
  claimToken: string,
  rpc: RpcCall,
): Promise<boolean> {
  return await rpc("complete_telegram_update_v2", {
    p_update_id: updateId,
    p_claim_token: claimToken,
  }) === true;
}

/**
 * Makes a failed claim immediately reclaimable. If this RPC itself fails,
 * the database lease expires after ten minutes and permits a later retry.
 */
export async function webhookProcessingFailure(
  updateId: number,
  claimToken: string,
  rpc: RpcCall,
  log: ErrorLogger = (message, error) => console.error(message, error),
): Promise<Response> {
  try {
    await rpc("release_telegram_update_v2", {
      p_update_id: updateId,
      p_claim_token: claimToken,
    });
  } catch (releaseError) {
    log("Could not release failed Telegram update", releaseError);
  }

  return new Response("Temporary processing error", { status: 503 });
}

/**
 * Do not release after completion RPC failure: side effects may already have
 * happened. Keep the fencing token/lease so an immediate duplicate cannot run.
 */
export function webhookCompletionFailure(
  updateId: number,
  error: unknown,
  log: ErrorLogger = (message, cause) => console.error(message, cause),
): Response {
  log(`Could not mark Telegram update ${updateId} complete`, error);
  return new Response("Temporary processing error", { status: 503 });
}

export async function createTelegramOrder(
  updateId: number,
  order: Record<string, unknown>,
  rpc: RpcCall,
): Promise<Record<string, unknown>> {
  if (!Number.isSafeInteger(updateId) || updateId <= 0) {
    throw new Error("Invalid Telegram update id for order creation");
  }
  const result = await rpc("telegram_bot_create_order", {
    ...order,
    p_update_id: updateId,
  });
  if (!result || typeof result !== "object" || Array.isArray(result)) {
    throw new Error("Unexpected Telegram order creation response");
  }
  return result as Record<string, unknown>;
}
