// J&J Video Booth — booth-side API.
// actions:
//   prepare  {slug, upload_key, code}                         -> signed upload URLs for photo + video
//   complete {slug, upload_key, code, has_photo, has_video, video_seconds}
//   email    {slug, upload_key, code, email}                  -> sends the guest their links via Resend
// admin actions (need the admin key, used by the J&J app's Events / Invoices / Contracts screens):
//   admin_upload  {admin_key, slug, kind: welcome_video|welcome_photo|doc, name?, content_type?} -> signed upload URL
//   admin_set_welcome {admin_key, slug, path|null, kind|null}  -> saves (or clears) the event's welcome video/photo
//   admin_list_docs {admin_key, slug}                          -> the event's saved PDFs (contracts, invoices)
//   admin_doc_url {admin_key, path}                            -> 1-hour download link for a saved PDF
// Secrets: RESEND_API_KEY (required for email), BOOTH_FROM_EMAIL, BOOTH_GALLERY_URL
import { createClient } from "npm:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
  auth: { persistSession: false },
});
const BUCKET = "vb-media";
const GALLERY = Deno.env.get("BOOTH_GALLERY_URL") ?? "https://jj-video-booth.netlify.app";
const FROM = Deno.env.get("BOOTH_FROM_EMAIL") ?? "J&J Photo Booth <booth@jandjworkshop.com>";
const CODE_RE = /^[A-Z2-9]{6,10}$/;

async function eventFor(slug: string, key: string) {
  const { data } = await db.from("vb_events").select("id, title, honoree").eq("slug", slug).eq("upload_key", key).eq("active", true).maybeSingle();
  return data;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "POST only" }, 405);
  let b: Record<string, any>;
  try { b = await req.json(); } catch { return json({ error: "bad json" }, 400); }

  if (typeof b.action === "string" && b.action.startsWith("admin_")) return admin(b);

  const code = String(b.code ?? "").toUpperCase();
  if (!CODE_RE.test(code)) return json({ error: "bad code" }, 400);
  const ev = await eventFor(String(b.slug ?? ""), String(b.upload_key ?? ""));
  if (!ev) return json({ error: "unknown event or upload key" }, 403);

  const photoPath = `${ev.id}/${code}/photo.jpg`;
  const videoPath = `${ev.id}/${code}/video.mp4`;

  if (b.action === "prepare") {
    const { data: existing } = await db.from("vb_sessions").select("event_id").eq("code", code).maybeSingle();
    if (existing && existing.event_id !== ev.id) return json({ error: "code taken" }, 409);
    if (!existing) {
      const { error } = await db.from("vb_sessions").insert({ event_id: ev.id, code });
      if (error) return json({ error: error.message }, 500);
    }
    const p = await db.storage.from(BUCKET).createSignedUploadUrl(photoPath, { upsert: true });
    const v = await db.storage.from(BUCKET).createSignedUploadUrl(videoPath, { upsert: true });
    if (p.error || v.error) return json({ error: (p.error ?? v.error)!.message }, 500);
    return json({ photo_upload_url: p.data.signedUrl, video_upload_url: v.data.signedUrl });
  }

  if (b.action === "complete") {
    const { error } = await db.from("vb_sessions").update({
      photo_path: b.has_photo ? photoPath : null,
      video_path: b.has_video ? videoPath : null,
      video_seconds: Number.isFinite(b.video_seconds) ? Math.round(b.video_seconds) : null,
    }).eq("code", code).eq("event_id", ev.id);
    if (error) return json({ error: error.message }, 500);
    return json({ ok: true, link: `${GALLERY}/?s=${code}` });
  }

  if (b.action === "email") {
    const email = String(b.email ?? "").trim();
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) return json({ error: "bad email" }, 400);
    const { data: s } = await db.from("vb_sessions").select("id, emails_sent, photo_path").eq("code", code).eq("event_id", ev.id).maybeSingle();
    if (!s) return json({ error: "session not uploaded yet" }, 404);
    if (s.emails_sent >= 5) return json({ error: "email limit reached" }, 429);
    const key = Deno.env.get("RESEND_API_KEY");
    if (!key) return json({ error: "RESEND_API_KEY not set" }, 500);

    const link = `${GALLERY}/?s=${code}`;
    const photoUrl = s.photo_path ? db.storage.from(BUCKET).getPublicUrl(s.photo_path).data.publicUrl : "";
    const esc = (t: string) => t.replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c]!));
    const html = `
<div style="font-family:Georgia,serif;background:#0e0a08;color:#f3e9d8;padding:28px;text-align:center">
  <h1 style="font-weight:normal;margin:0 0 6px">${esc(ev.title)}</h1>
  <p style="margin:0 0 20px;color:#c9a96e">Thanks for celebrating ${esc(ev.honoree)}!</p>
  ${photoUrl ? `<img src="${photoUrl}" alt="Your booth photo" style="max-width:320px;width:100%;border-radius:6px">` : ""}
  <p style="margin:24px 0">
    <a href="${link}" style="background:#c9a96e;color:#0e0a08;padding:14px 26px;border-radius:30px;text-decoration:none;font-family:Arial,sans-serif;font-weight:bold">See &amp; download your photo and video</a>
  </p>
  <p style="font-size:12px;color:#8a7a66;font-family:Arial,sans-serif">J&amp;J Workshop Photo Booth · jandjworkshop.com</p>
</div>`;
    const r = await fetch("https://api.resend.com/emails", {
      method: "POST",
      headers: { Authorization: `Bearer ${key}`, "Content-Type": "application/json" },
      body: JSON.stringify({ from: FROM, to: [email], subject: `Your photo booth pics from ${ev.title}`, html }),
    });
    if (!r.ok) return json({ error: `resend: ${await r.text()}` }, 502);
    await db.from("vb_sessions").update({ guest_email: email, emails_sent: s.emails_sent + 1 }).eq("id", s.id);
    return json({ ok: true });
  }

  return json({ error: "unknown action" }, 400);
});

// ---------- admin (J&J app) ----------
const DOCS = "vb-docs";
async function admin(b: Record<string, any>) {
  const key = String(b.admin_key ?? "");
  const { data: ok } = await db.from("vb_settings").select("id").eq("admin_key", key).maybeSingle();
  if (!key || !ok) return json({ error: "bad admin key" }, 403);

  if (b.action === "admin_doc_url") {
    const path = String(b.path ?? "");
    if (!path || path.includes("..")) return json({ error: "bad path" }, 400);
    const r = await db.storage.from(DOCS).createSignedUrl(path, 3600);
    if (r.error) return json({ error: r.error.message }, 500);
    return json({ url: r.data.signedUrl });
  }

  const { data: ev } = await db.from("vb_events").select("id").eq("slug", String(b.slug ?? "")).maybeSingle();
  if (!ev) return json({ error: "unknown event" }, 404);

  if (b.action === "admin_upload") {
    let bucket = BUCKET, path = "", type = "";
    const stamp = Date.now();
    if (b.kind === "welcome_video") {
      const mov = String(b.content_type ?? "") === "video/quicktime";
      path = `${ev.id}/welcome/welcome-${stamp}.${mov ? "mov" : "mp4"}`; type = mov ? "video/quicktime" : "video/mp4";
    } else if (b.kind === "welcome_photo") {
      path = `${ev.id}/welcome/welcome-${stamp}.jpg`; type = "image/jpeg";
    } else if (b.kind === "doc") {
      const name = String(b.name ?? "document.pdf").replace(/[^A-Za-z0-9 ._-]+/g, "").trim().slice(0, 80) || "document.pdf";
      bucket = DOCS; path = `${ev.id}/${name.toLowerCase().endsWith(".pdf") ? name : name + ".pdf"}`; type = "application/pdf";
    } else return json({ error: "bad kind" }, 400);
    const r = await db.storage.from(bucket).createSignedUploadUrl(path, { upsert: true });
    if (r.error) return json({ error: r.error.message }, 500);
    return json({ upload_url: r.data.signedUrl, path, content_type: type });
  }

  if (b.action === "admin_set_welcome") {
    const path = b.path ? String(b.path) : null;
    const kind = path ? (b.kind === "photo" ? "photo" : "video") : null;
    if (path && !path.startsWith(`${ev.id}/welcome/`)) return json({ error: "bad path" }, 400);
    const { error } = await db.from("vb_events").update({ welcome_path: path, welcome_kind: kind }).eq("id", ev.id);
    if (error) return json({ error: error.message }, 500);
    return json({ ok: true });
  }

  if (b.action === "admin_list_docs") {
    const r = await db.storage.from(DOCS).list(ev.id, { limit: 200, sortBy: { column: "created_at", order: "desc" } });
    if (r.error) return json({ error: r.error.message }, 500);
    const files = (r.data ?? []).filter((f) => f.id).map((f) => ({
      name: f.name, path: `${ev.id}/${f.name}`, created_at: f.created_at ?? f.updated_at ?? null,
      size: (f.metadata as any)?.size ?? 0,
    }));
    return json({ files });
  }

  return json({ error: "unknown action" }, 400);
}
