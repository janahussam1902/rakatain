import { admin, json } from "../_shared/http.ts";

// A reply counts only from a registered, licensed scholar, replying to a bot
// message that carries the question id, with Telegram's secret header present.
Deno.serve(async (req) => {
  if (req.headers.get("x-telegram-bot-api-secret-token") !== Deno.env.get("TELEGRAM_WEBHOOK_SECRET")) return json({ error: "forbidden" }, 403);
  const update = await req.json().catch(() => null);
  const message = update?.message;
  const id = message?.reply_to_message?.text?.match(/#Q-(\d+)/)?.[1];
  if (!id || typeof message?.text !== "string") return json({ ok: true });
  const db = admin();
  const sheikh = await db.from("sheikhs").select("telegram_id").eq("telegram_id", message.from?.id).eq("licensed", true).maybeSingle();
  if (!sheikh.data) return json({ ok: true });
  await db.from("questions").update({ answer: message.text.slice(0, 4000), answered_by: sheikh.data.telegram_id, answered_at: new Date().toISOString() }).eq("id", id).is("answer", null);
  await db.from("audit_log").insert({ action: "question_answered", detail: { id, by: sheikh.data.telegram_id } });
  return json({ ok: true });
});
