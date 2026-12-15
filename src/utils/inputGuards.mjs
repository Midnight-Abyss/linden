const UUID_PATTERN = /^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;
const LEAD_STATUSES = new Set(["new", "contacted", "qualified", "converted", "lost"]);

export function normalizeUuidBatch(values, { maxItems = 100, fieldName = "IDs" } = {}) {
  if (!Number.isSafeInteger(maxItems) || maxItems < 1 || maxItems > 1000) {
    throw new TypeError("maxItems must be a positive integer no greater than 1000");
  }
  if (!Array.isArray(values) || values.length === 0 || values.length > maxItems) {
    throw new TypeError(`${fieldName} must be a non-empty array of at most ${maxItems} items`);
  }
  const normalized = [];
  const seen = new Set();
  for (const value of values) {
    if (typeof value !== "string" || !UUID_PATTERN.test(value)) {
      throw new TypeError(`${fieldName} must contain only valid UUIDs`);
    }
    const id = value.toLowerCase();
    if (!seen.has(id)) {
      seen.add(id);
      normalized.push(id);
    }
  }
  return normalized;
}

export function validateLeadStatus(value) {
  if (typeof value !== "string" || !LEAD_STATUSES.has(value)) {
    throw new TypeError("Lead status must be one of the supported CRM statuses");
  }
  return value;
}

export function validateBoundedInteger(value, { min = 1, max, fieldName = "Value" } = {}) {
  if (
    !Number.isSafeInteger(min) ||
    !Number.isSafeInteger(max) ||
    min < 0 ||
    max < min ||
    !Number.isSafeInteger(value) ||
    value < min ||
    value > max
  ) {
    throw new TypeError(`${fieldName} must be a safe integer between ${min} and ${max}`);
  }
  return value;
}
