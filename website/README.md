# DRIFT Premium website

This folder contains the static website activation and hosted-checkout hand-off page. It does not process or store card details. Checkout is created server-side by the Supabase Edge Function and completed on Stripe-hosted pages.

## Deploy

1. Choose and configure the official DRIFT domain with HTTPS.
2. Deploy this folder as the site root on a static host.
3. Configure the host to serve `index.html` for the `/activate` and `/success` routes (SPA fallback/rewrite). Preserve query strings.
4. Copy `config.js.example` to `config.js` and replace the Supabase project URL and public anon key. The anon key is public; never put the service-role key or Stripe secret in this file.
5. Publish reviewed Terms, Privacy and Refund pages and a real customer support contact before enabling payments.
6. Review each app store's current rules for website QR purchase links and digital-software feature unlocks. Disable the flow in any storefront build that does not permit it; the website-only model does not itself guarantee store approval.

## Supabase Edge Function secrets

Configure these secrets in the production Supabase project:

- `SUPABASE_URL`
- `SUPABASE_ANON_KEY`
- `SUPABASE_SERVICE_ROLE_KEY`
- `DRIFT_WEBSITE_URL` — exact official HTTPS origin, for example `https://www.example.com`
- `DRIFT_WEBSITE_CHECKOUT_ENABLED` — leave unset/`false` until storefront-policy review, legal pages and end-to-end testing are complete; set to `true` only when public website checkout is approved for the target distribution
- `websiteCheckoutEnabled` in the public `config.js` — keep `false` by default; set to `true` only for a deployment whose server-side checkout flag is also enabled
- `STRIPE_SECRET_KEY`
- `STRIPE_WEBHOOK_SECRET`
- `STRIPE_PRICE_YEARLY`
- `STRIPE_PRICE_LIFETIME`

Do not commit any secret values. Enable anonymous sign-ins in Supabase Auth so a new installation can receive its own account identity.

## Stripe configuration

Create two Stripe Prices in EUR:

- DRIFT Premium Yearly: EUR 9.99, recurring every year.
- DRIFT Premium Lifetime: EUR 24.99, one-time.

The checkout function verifies the active price, amount, currency and recurrence before creating a session. Checkout, webhooks and the billing portal accept Stripe TEST-mode keys only (`sk_test_` / `rk_test_`) and reject live-mode prices, sessions and events. Automatic tax and tax-ID collection are requested in Checkout; configure Stripe Tax and tax registrations for the countries where DRIFT will sell.

Configure the Stripe Billing Portal and allow customers to cancel yearly subscriptions. Set the portal's return URL to the verified DRIFT website. Configure a Stripe webhook to the deployed `stripe-webhook` Edge Function. Subscribe to:

- `checkout.session.completed`
- `checkout.session.async_payment_succeeded`
- `checkout.session.async_payment_failed`
- `customer.subscription.created`
- `customer.subscription.updated`
- `customer.subscription.deleted`
- `invoice.paid`
- `invoice.payment_failed`
- `charge.refunded`
- `charge.dispute.created`

The webhook verifies the Stripe signature, records event IDs, and updates the device-bound entitlement through a database function. Browser redirects never grant Premium.

## Customer flow

- On first device registration, the backend issues a seven-day / 168-hour free DRIFT Premium trial. The trial does not collect payment details and does not automatically renew. A paid yearly or lifetime licence outranks the trial.
- After the trial, the customer opens Settings → Device / Activation and reads the DRIFT Device ID.
- They scan the app QR or enter that ID on this website.
- The website creates a short-lived pairing session, presents yearly/lifetime options, and redirects to Stripe-hosted checkout.
- The signed webhook updates the entitlement. The customer returns to the app and refreshes the licence.
- Yearly customers can open Stripe's hosted billing portal from the website using a fresh pairing link.

## Release blockers

This repository does not contain production domain, Supabase project credentials, Stripe secret keys, Stripe price IDs, tax registrations, legal business details, support contact or reviewed legal text. The functions intentionally remain unavailable without the required secrets. Do not enable public sales until these values are supplied, legal pages are reviewed, end-to-end webhook tests pass, and the domain is verified.
