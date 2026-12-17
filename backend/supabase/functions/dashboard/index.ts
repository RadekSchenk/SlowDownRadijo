// Data for the station's web dashboard (backend/web/dashboard/index.html).
//
// The page sends `Authorization: Bearer <DASHBOARD_TOKEN>`; with the right
// token this returns `dashboard_data()` (036_dashboard.sql) — station
// totals only, nothing about any one listener. Deploy with --no-verify-jwt:
// the token here replaces Supabase's JWT check.
//
//   supabase secrets set DASHBOARD_TOKEN=$(openssl rand -hex 24)
//   supabase functions deploy dashboard --no-verify-jwt

import { createClient } from "npm:@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
// Trimmed: a value pasted from `openssl rand -hex 24 | pbcopy` carries its newline.
const TOKEN = (Deno.env.get("DASHBOARD_TOKEN") ?? "").trim();

const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, content-type",
  "Access-Control-Allow-Methods": "GET, OPTIONS",
};

function json(body: unknown, status = 200, extra: Record<string, string> = {}) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json", ...CORS, ...extra },
  });
}

async function sha256(text: string): Promise<Uint8Array> {
  return new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text)));
}

// Compares hashes so the time taken says nothing about the token.
async function tokenMatches(given: string): Promise<boolean> {
  if (TOKEN.length < 16) return false; // not configured: closed
  const [a, b] = await Promise.all([sha256(given), sha256(TOKEN)]);
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a[i] ^ b[i];
  return diff === 0;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response(null, { headers: CORS });
  if (req.method !== "GET") return json({ error: "method_not_allowed" }, 405);

  const given = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "").trim();
  if (!(await tokenMatches(given))) return json({ error: "unauthorized" }, 401);

  const supabase = createClient(SUPABASE_URL, SERVICE_ROLE_KEY, {
    auth: { persistSession: false },
  });
  const { data, error } = await supabase.rpc("dashboard_data");
  if (error) {
    console.error("dashboard_data failed:", error);
    return json({ error: "query_failed" }, 500);
  }
  return json(data, 200, { "Cache-Control": "private, max-age=300" });
});
