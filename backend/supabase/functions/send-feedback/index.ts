// Receives an in-app feedback message from the Slow Down Rádijo app
// (JSON: { message, device, email? }) and relays it as an email via Resend to
// the station's inbox. Mirrors send-voice-message's relay pattern — the app
// never talks to Resend directly; RESEND_API_KEY only ever lives in this
// function's environment.
//
// A contact (1.5), so the station can ask about the details:
// - a registered listener's app sends its session (Authorization: Bearer):
//   the account's email, as Supabase Auth knows it, is used;
// - anyone can type an email into the form (optional), sent as `email`.
// Either becomes the email's Reply-To. Apps before 1.5 send neither.

import { allowRelay } from "../_shared/rate-limit.ts";

const RESEND_API_KEY = Deno.env.get("RESEND_API_KEY");
const RECIPIENT_EMAIL = "jsem@radekschenk.cz";
const MAX_MESSAGE_LENGTH = 4000;
// The apps send short values ("iPhone15,3", "iOS 18.1", "Android 17");
// anything longer or not a string is dropped rather than relayed.
const MAX_DEVICE_FIELD_LENGTH = 64;
const MAX_EMAIL_LENGTH = 254;
const EMAIL_PATTERN = /^[^\s@<>",;]+@[^\s@<>",;]+\.[^\s@<>",;]{2,}$/;
const SUPABASE_URL = Deno.env.get("SUPABASE_URL");
const SUPABASE_ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY");

interface DeviceInfo {
  appVersion?: string;
  buildNumber?: string;
  osVersion?: string;
  deviceModel?: string;
  appLanguage?: string;
  appearance?: string;
}

function jsonResponse(body: unknown, status: number): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

function escapeHtml(value: string): string {
  return value
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;");
}

function deviceField(value: unknown): string | undefined {
  return typeof value === "string" ? value.slice(0, MAX_DEVICE_FIELD_LENGTH) : undefined;
}

function deviceInfoLines(raw: DeviceInfo | undefined): string {
  if (!raw || typeof raw !== "object") return "(neznámé zařízení)";
  const device: DeviceInfo = {
    appVersion: deviceField(raw.appVersion),
    buildNumber: deviceField(raw.buildNumber),
    osVersion: deviceField(raw.osVersion),
    deviceModel: deviceField(raw.deviceModel),
    appLanguage: deviceField(raw.appLanguage),
    appearance: deviceField(raw.appearance),
  };
  const rows: [string, string | undefined][] = [
    ["Verze appky", device.appVersion && device.buildNumber ? `${device.appVersion} (${device.buildNumber})` : device.appVersion],
    // "iOS 18.1" or "Android 17": the value names the system itself.
    ["Systém", device.osVersion],
    ["Model", device.deviceModel],
    ["Jazyk appky", device.appLanguage],
    ["Vzhled", device.appearance],
  ];
  return rows
    .filter(([, value]) => !!value)
    .map(([label, value]) => `${label}: ${value}`)
    .join("\n");
}

function typedEmail(value: unknown): string | undefined {
  if (typeof value !== "string") return undefined;
  const email = value.trim();
  if (!email || email.length > MAX_EMAIL_LENGTH || !EMAIL_PATTERN.test(email)) return undefined;
  return email;
}

/** The signed-in listener's account email, checked with Supabase Auth. */
async function accountEmail(req: Request): Promise<string | undefined> {
  const auth = req.headers.get("Authorization");
  if (!auth?.startsWith("Bearer ") || !SUPABASE_URL || !SUPABASE_ANON_KEY) return undefined;
  try {
    const response = await fetch(`${SUPABASE_URL}/auth/v1/user`, {
      headers: { Authorization: auth, apikey: SUPABASE_ANON_KEY },
    });
    if (!response.ok) return undefined;
    const user = await response.json();
    if (user?.is_anonymous) return undefined;
    return typedEmail(user?.email);
  } catch {
    return undefined;
  }
}

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return jsonResponse({ error: "Method not allowed" }, 405);
  }

  if (!RESEND_API_KEY) {
    console.error("RESEND_API_KEY secret is not set");
    return jsonResponse({ error: "Server misconfigured" }, 500);
  }

  let payload: { message?: string; device?: DeviceInfo; email?: string };
  try {
    payload = await req.json();
  } catch {
    return jsonResponse({ error: "Expected JSON body" }, 400);
  }

  const message = typeof payload.message === "string" ? payload.message.trim() : undefined;
  if (!message) {
    return jsonResponse({ error: "Missing message" }, 400);
  }
  if (message.length > MAX_MESSAGE_LENGTH) {
    return jsonResponse({ error: "Message too long" }, 413);
  }

  if (!(await allowRelay(req, "feedback"))) {
    return jsonResponse({ error: "Too many messages, try again later" }, 429);
  }

  const verified = await accountEmail(req);
  const typed = typedEmail(payload.email);
  const contact = verified ?? typed;
  const contactLine = verified
    ? `Kontakt: ${verified} (e-mail účtu)`
    : typed
    ? `Kontakt: ${typed} (zadaný ve formuláři, neověřený)`
    : "Kontakt: nezadaný";

  const deviceBlock = `${contactLine}\n${deviceInfoLines(payload.device)}`;
  const text = `${message}\n\n---\n${deviceBlock}`;
  const html = `<p>${escapeHtml(message).replace(/\n/g, "<br>")}</p><hr><pre>${escapeHtml(deviceBlock)}</pre>`;

  const resendResponse = await fetch("https://api.resend.com/emails", {
    method: "POST",
    headers: {
      Authorization: `Bearer ${RESEND_API_KEY}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({
      from: "Slow Down Rádijo <vzkaz@radekschenk.cz>",
      to: [RECIPIENT_EMAIL],
      subject: "Zpětná vazba ze Slow Down Rádijo appky",
      text,
      html,
      ...(contact ? { reply_to: contact } : {}),
    }),
  });

  if (!resendResponse.ok) {
    const detail = await resendResponse.text();
    console.error("Resend error:", resendResponse.status, detail);
    return jsonResponse({ error: "Failed to send email" }, 502);
  }

  return jsonResponse({ success: true }, 200);
});
