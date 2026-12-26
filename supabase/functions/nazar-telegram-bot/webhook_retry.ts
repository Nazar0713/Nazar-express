export type RpcCall = (name: string, args: Record<string, unknown>) => Promise<unknown>;
export type ErrorLogger = (message: string, error: unknown) => void;

/**
 * Releases an update that was claimed before processing failed.
 * Returning HTTP 503 asks Telegram to retry the webhook delivery.
 */
export async function webhookProcessingFailure(
  updateId: number,
  rpc: RpcCall,
  log: ErrorLogger = (message, error) => console.error(message, error),
): Promise<Response> {
  try {
    await rpc("release_telegram_update", { p_update_id: updateId });
  } catch (releaseError) {
    log("Could not release failed Telegram update", releaseError);
  }

  return new Response("Temporary processing error", { status: 503 });
}
