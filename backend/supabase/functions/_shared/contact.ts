// A listener's contact, so the station can reply (send-feedback 1.5,
// send-voice-message 1.8):
// - a registered listener's app sends its session (Authorization: Bearer):
//   the account's email, as Supabase Auth knows it, is used;
// - anyone can type an email into the form (optional), sent as `email`.
// Either becomes the email's Reply-To.

const MAX_EMAIL_LENGTH = 254;
const EMAIL_PATTERN = /^[^\s@<>",;]+@[^\s@<>",;]+\.[^\s@<>",;]{2,}$/;
const SUPABASE_URL = Deno.env.get("SUPABASE_URL");
const SUPABASE_ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY");

/** Something that looks like an email, else undefined. */
export function typedEmail(value: unknown): string | undefined {
  if (typeof value !== "string") return undefined;
  const email = value.trim();
  if (!email || email.length > MAX_EMAIL_LENGTH || !EMAIL_PATTERN.test(email)) return undefined;
  return email;
}

/** The signed-in listener's account email, checked with Supabase Auth. */
export async function accountEmail(req: Request): Promise<string | undefined> {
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

/** The Reply-To and the line about it at the end of the email. */
export async function contact(req: Request, typed: unknown): Promise<{ replyTo?: string; line: string }> {
  const verified = await accountEmail(req);
  const email = typedEmail(typed);
  if (verified) return { replyTo: verified, line: `Kontakt: ${verified} (e-mail účtu)` };
  if (email) return { replyTo: email, line: `Kontakt: ${email} (zadaný v appce, neověřený)` };
  return { line: "Kontakt: nezadaný" };
}
