export function isYearlySubscriptionManageable(
  status: string | null,
  currentPeriodEnd: string | null,
  nowMs = Date.now(),
): boolean {
  if (
    status === "active" ||
    status === "past_due" ||
    status === "unpaid" ||
    status === "trialing" ||
    status === "incomplete" ||
    status === "paused"
  ) {
    return true;
  }
  if (status !== "canceled" || !currentPeriodEnd) return false;
  const periodEndMs = Date.parse(currentPeriodEnd);
  return Number.isFinite(periodEndMs) && periodEndMs > nowMs;
}
