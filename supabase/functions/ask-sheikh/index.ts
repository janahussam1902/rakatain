import { admin, caller, json, scrub } from "../_shared/http.ts";

// Closed by the `ask_sheikh` flag until legal review of Egyptian law 86/2025 is done.
Deno.serve(async (req) => {
  const db = admin();
  const user = await caller(req, db);
  if (!user) return json({ error: "unauthorized" }, 401);
  const flag = await db.from("feature_flags").select("enabled").eq("key", "ask_sheikh").maybeSingle();
  if (!flag.data?.enabled) return json({ error: "closed" }, 403);
  const body = await req.json().catch(() => null);
  const text = typeof body?.text === "string" ? scrub(body.text).slice(0, 800).trim() : "";
  const topic = typeof body?.topic === "string" ? body.topic.slice(0, 40) : null;
  if (text.length < 10) return json({ error: "too_short" }, 400);
  const { data, error } = await db.from("questions").insert({ user_id: user.id, topic, text }).select("id").single();
  if (error) return json({ error: "failed" }, 500);
  // Only the id, topic and scrubbed text go out. Never the user's name or email.
  await fetch(`https://api.telegram.org/bot${Deno.env.get("TELEGRAM_BOT_TOKEN")}/sendMessage`, {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify({ chat_id: Deno.env.get("TELEGRAM_CHAT_ID"), text: `#Q-${data.id} · ${topic ?? ""}\n${text}` }),
  });
  await db.from("audit_log").insert({ action: "question_sent", detail: { id: data.id } });
  return json({ id: data.id });
});
