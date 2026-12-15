const PUBLIC_KEY_PREFIX = "sb_publishable_";
const SECRET_KEY_PREFIX = "sb_secret_";

export function validateSupabaseBrowserConfig(urlValue, keyValue) {
  if (typeof urlValue !== "string" || typeof keyValue !== "string" || !urlValue || !keyValue) {
    throw new TypeError("Supabase browser URL and public key are required");
  }

  let url;
  try {
    url = new URL(urlValue);
  } catch {
    throw new TypeError("Supabase URL must be a valid absolute URL");
  }
  const localHost = ["localhost", "127.0.0.1", "[::1]"].includes(url.hostname);
  if (url.protocol !== "https:" && !(localHost && url.protocol === "http:")) {
    throw new TypeError("Supabase browser URL must use HTTPS outside local development");
  }
  if (url.username || url.password || url.search || url.hash) {
    throw new TypeError("Supabase URL must not contain credentials, query parameters or fragments");
  }
  if (url.pathname !== "/") {
    throw new TypeError("Supabase browser URL must identify the project origin, not an API path");
  }

  if (keyValue.startsWith(SECRET_KEY_PREFIX) || keyValue.toLowerCase().includes("service_role")) {
    throw new TypeError("A Supabase secret/service-role key must never be exposed to browser code");
  }
  if (keyValue.startsWith(PUBLIC_KEY_PREFIX)) {
    return Object.freeze({ url: url.href.replace(/\/$/, ""), anonKey: keyValue });
  }

  const parts = keyValue.split(".");
  if (parts.length !== 3) {
    throw new TypeError("Supabase key must be a public publishable key or an anon JWT");
  }
  try {
    const payload = parts[1].replace(/-/g, "+").replace(/_/g, "/");
    const claims = JSON.parse(atob(payload.padEnd(Math.ceil(payload.length / 4) * 4, "=")));
    if (claims.role !== "anon") {
      throw new TypeError("Only a Supabase anon JWT may be used in browser code");
    }
  } catch (error) {
    if (error instanceof TypeError) throw error;
    throw new TypeError("Supabase browser key is not a valid public anon JWT");
  }
  return Object.freeze({ url: url.href.replace(/\/$/, ""), anonKey: keyValue });
}
