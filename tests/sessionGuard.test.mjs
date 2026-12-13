import test from "node:test";
import assert from "node:assert/strict";
import { isCurrentSession } from "../src/utils/sessionGuard.mjs";

test("accepts a result for the unchanged active user and session generation", () => {
  assert.equal(isCurrentSession(4, 4, "user-a", "user-a"), true);
});

test("rejects a delayed result after a newer session generation", () => {
  assert.equal(isCurrentSession(5, 4, "user-a", "user-a"), false);
});

test("rejects a result after the active user changes", () => {
  assert.equal(isCurrentSession(4, 4, "user-b", "user-a"), false);
});

test("rejects unauthenticated or empty user identities", () => {
  assert.equal(isCurrentSession(4, 4, null, null), false);
  assert.equal(isCurrentSession(4, 4, "", ""), false);
});
