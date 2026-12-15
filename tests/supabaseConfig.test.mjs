import test from "node:test";
import assert from "node:assert/strict";
import { validateSupabaseBrowserConfig } from "../src/lib/supabaseConfig.mjs";

function anonJwt(role = "anon") {
  const payload = Buffer.from(JSON.stringify({ role })).toString("base64url");
  return `header.${payload}.signature`;
}

test("accepts HTTPS and a legacy anon JWT or publishable key", () => {
  assert.equal(
    validateSupabaseBrowserConfig("https://project.supabase.co", anonJwt()).anonKey,
    anonJwt()
  );
  assert.equal(
    validateSupabaseBrowserConfig("https://project.supabase.co/", "sb_publishable_test").url,
    "https://project.supabase.co"
  );
});

test("rejects service-role keys and non-public JWT roles", () => {
  assert.throws(
    () => validateSupabaseBrowserConfig("https://project.supabase.co", "sb_secret_test"),
    /must never be exposed/
  );
  assert.throws(
    () => validateSupabaseBrowserConfig("https://project.supabase.co", anonJwt("service_role")),
    /Only a Supabase anon JWT/
  );
});

test("rejects Supabase URLs that include an API path suffix", () => {
  assert.throws(
    () => validateSupabaseBrowserConfig("https://project.supabase.co/rest/v1", anonJwt()),
    /project origin, not an API path/
  );
});

test("rejects insecure non-local URLs and URL credentials", () => {
  assert.throws(
    () => validateSupabaseBrowserConfig("http://project.supabase.co", anonJwt()),
    /HTTPS/
  );
  assert.throws(
    () => validateSupabaseBrowserConfig("https://user:pass@project.supabase.co", anonJwt()),
    /credentials/
  );
});
