# Android / Android TV / Fire TV Android licensing

The Android app now includes a DRIFT Premium section in Settings.

- Creates a random app-installation UUID and persists it in app-private SharedPreferences. Android backup is disabled for this app.
- Creates an anonymous Supabase auth session and stores the session encrypted with the app's Android Keystore-backed AES-256-GCM `SecretStorage` helper.
- Registers the installation and displays the server-issued `DRFT-...` Device ID.
- Generates the ten-minute website activation QR locally with the existing ZXing dependency.
- Refreshes the device-scoped entitlement from the backend.
- Never reads or transmits a hardware MAC address, serial number, IMEI or advertising ID.

## Local build configuration

Add these public client values to the root `local.properties` file:

```properties
DRIFT_SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co
DRIFT_SUPABASE_ANON_KEY=YOUR_SUPABASE_ANON_KEY
```

Enable anonymous sign-ins in Supabase Auth. The anon key is public client configuration; do not put a service-role key or Stripe secret in the Android build.

The UI and client code are implemented, but production Supabase credentials, physical-device QR scanning, network/offline behavior, account persistence and end-to-end payment activation still require validation on Android phones, Android TV and Fire TV Android hardware.
