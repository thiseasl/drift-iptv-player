/** DRIFT website checkout stays in Stripe TEST mode until production sales are approved. */
export function isStripeTestSecretKey(secret: string): boolean {
  return secret.startsWith("sk_test_") || secret.startsWith("rk_test_");
}

export function isStripeLiveMode(livemode: unknown): boolean {
  return livemode === true;
}
