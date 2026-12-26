import { isStripeLiveMode, isStripeTestSecretKey } from "./stripe-mode.ts";

function assertEqual<T>(actual: T, expected: T, message: string): void {
  if (actual !== expected) {
    throw new Error(
      `${message}: expected ${String(expected)}, received ${String(actual)}`,
    );
  }
}

Deno.test("accepts Stripe TEST secret and restricted keys", () => {
  assertEqual(
    isStripeTestSecretKey("sk_test_example"),
    true,
    "secret test key",
  );
  assertEqual(
    isStripeTestSecretKey("rk_test_example"),
    true,
    "restricted test key",
  );
});

Deno.test("rejects live, empty and unknown Stripe keys", () => {
  assertEqual(isStripeTestSecretKey("sk_live_example"), false, "live secret");
  assertEqual(
    isStripeTestSecretKey("rk_live_example"),
    false,
    "live restricted",
  );
  assertEqual(isStripeTestSecretKey(""), false, "empty key");
  assertEqual(isStripeTestSecretKey("sk_test"), false, "truncated prefix");
});

Deno.test("detects Stripe live-mode objects", () => {
  assertEqual(isStripeLiveMode(true), true, "live flag");
  assertEqual(isStripeLiveMode(false), false, "test flag");
  assertEqual(isStripeLiveMode(undefined), false, "missing flag");
});
