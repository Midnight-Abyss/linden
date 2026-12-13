/** Return true only while an async result still belongs to the active session. */
export function isCurrentSession(currentVersion, expectedVersion, currentUserId, expectedUserId) {
  return Boolean(expectedUserId) &&
    currentVersion === expectedVersion &&
    currentUserId === expectedUserId;
}
