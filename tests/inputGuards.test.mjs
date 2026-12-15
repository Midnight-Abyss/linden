import test from "node:test";
import assert from "node:assert/strict";
import { normalizeUuidBatch, validateLeadStatus, validateBoundedInteger } from "../src/utils/inputGuards.mjs";

const idA = "8a6c1349-bc31-4876-b7bd-c89ead795781";
const idB = "1b9bbafe-88a8-4a75-b5bf-7f25cf5af41e";

test("normalizes UUID batches and removes duplicates", () => {
  assert.deepEqual(normalizeUuidBatch([idA, idB, idA.toUpperCase()]), [idA, idB]);
});

test("rejects non-arrays, empty batches, oversized batches and malformed UUIDs", () => {
  assert.throws(() => normalizeUuidBatch(idA), /non-empty array/);
  assert.throws(() => normalizeUuidBatch([]), /non-empty array/);
  assert.throws(() => normalizeUuidBatch(Array(101).fill(idA)), /at most 100/);
  assert.throws(() => normalizeUuidBatch(["not-a-uuid"]), /valid UUIDs/);
});

test("allows a separately configured export batch ceiling", () => {
  assert.equal(normalizeUuidBatch([idA], { maxItems: 500 }).length, 1);
});

test("accepts only database-defined lead statuses", () => {
  for (const status of ["new", "contacted", "qualified", "converted", "lost"]) {
    assert.equal(validateLeadStatus(status), status);
  }
  assert.throws(() => validateLeadStatus("admin"), /supported CRM statuses/);
  assert.throws(() => validateLeadStatus(null), /supported CRM statuses/);
});

test("rejects invalid configurable UUID batch ceilings", () => {
  for (const maxItems of [0, -1, 1.5, Number.NaN, Number.POSITIVE_INFINITY, true, 1001]) {
    assert.throws(
      () => normalizeUuidBatch([idA], { maxItems }),
      /maxItems must be a positive integer/
    );
  }
});


test("enforces the configured UUID batch ceiling before deduplication", () => {
  const atLimit = Array(1000).fill(idA);
  assert.deepEqual(normalizeUuidBatch(atLimit, { maxItems: 1000 }), [idA]);
  assert.throws(
    () => normalizeUuidBatch([...atLimit, idB], { maxItems: 1000 }),
    /at most 1000 items/
  );
});


test("rejects sparse UUID arrays rather than silently skipping holes", () => {
  const sparse = new Array(2);
  sparse[1] = idA;
  assert.throws(() => normalizeUuidBatch(sparse), /valid UUIDs/);
});

test("validates bounded query limits and summary windows", () => {
  assert.equal(validateBoundedInteger(1, { min: 1, max: 500, fieldName: "Limit" }), 1);
  assert.equal(validateBoundedInteger(500, { min: 1, max: 500, fieldName: "Limit" }), 500);
  assert.equal(validateBoundedInteger(3650, { min: 1, max: 3650, fieldName: "Days" }), 3650);
  for (const value of [0, -1, 1.5, Number.NaN, Number.POSITIVE_INFINITY, true, 501]) {
    assert.throws(
      () => validateBoundedInteger(value, { min: 1, max: 500, fieldName: "Limit" }),
      /Limit must be a safe integer/
    );
  }
  assert.throws(
    () => validateBoundedInteger(3651, { min: 1, max: 3650, fieldName: "Days" }),
    /Days must be a safe integer/
  );
});
