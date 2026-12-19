import AsyncStorage from "@amazon-devices/react-native-async-storage__async-storage";
import { Crypto } from "@amazon-devices/keplercrypto";
import { createInstallationId } from "./installation-id";
import { DRIFT_SUPABASE_ANON_KEY, DRIFT_SUPABASE_URL } from "./drift-config";
import { postJson } from "./licensing-http";
import { ensureVegaSecureStorage, getSecureItem, setSecureItem } from "./secure-storage";

type Session = {
  access_token: string;
  refresh_token: string;
  expires_at?: number;
};

export type VegaDevice = {
  id: string;
  deviceId: string;
};

export type VegaPairing = {
  activationUrl: string;
  expiresAt: string;
};

const BASE_URL = DRIFT_SUPABASE_URL;
const ANON_KEY = DRIFT_SUPABASE_ANON_KEY;
const SECURE_SESSION_KEY = "drift:licensing:session:v2";
const LEGACY_SESSION_KEY = "drift:licensing:session:v1";

async function createInstallationUuid(): Promise<string> {
  // Vega's native CSPRNG is asynchronous. Never downgrade permanent device
  // binding identifiers to Math.random if the native crypto service is unavailable.
  const crypto = new Crypto();
  const random = await crypto.getRandom(16);
  return createInstallationId((length) => {
    if (length !== 16) throw new Error("The Vega secure random source only supports 16-byte installation IDs.");
    return new Uint8Array(random);
  });
}

function parseSession(serialized: string): Session {
  let parsed: Session;
  try {
    parsed = JSON.parse(serialized) as Session;
  } catch {
    throw new Error(
      "The saved DRIFT licensing session is unreadable. Do not reinstall the app; contact DRIFT support to protect your device licence.",
    );
  }
  if (!parsed || typeof parsed.refresh_token !== "string" || !parsed.refresh_token) {
    throw new Error(
      "The saved DRIFT licensing session is incomplete. Do not reinstall the app; contact DRIFT support to protect your device licence.",
    );
  }
  return parsed;
}

/**
 * Vega activation client. Refresh tokens are encrypted with an AES-256-GCM key
 * held by the app-principal-scoped TEE keystore. AsyncStorage contains ciphertext
 * only. If secure storage is unavailable, registration fails closed and never
 * creates a replacement anonymous identity.
 */
export class VegaLicensingClient {
  private session: Session | null = null;
  private device: VegaDevice | null = null;
  private readonly baseUrl = BASE_URL.replace(/\/$/, "");

  get isConfigured(): boolean {
    return this.baseUrl.startsWith("https://") &&
      !this.baseUrl.includes("YOUR_PROJECT_REF") &&
      ANON_KEY.length > 0;
  }

  private async auth(path: string, payload: unknown): Promise<Session> {
    const data = await postJson<Partial<Session>>(
      `${this.baseUrl}/auth/v1/${path}`,
      payload,
      { apikey: ANON_KEY, "Content-Type": "application/json" },
      "DRIFT sign-in",
    );
    if (!data.access_token || !data.refresh_token) {
      throw new Error("DRIFT sign-in returned an incomplete session.");
    }
    const session = data as Session;
    // Persist encrypted session before making it available to the rest of the app.
    await setSecureItem(SECURE_SESSION_KEY, JSON.stringify(session));
    this.session = session;
    return session;
  }

  private async getSession(): Promise<Session> {
    if (this.session && (!this.session.expires_at || this.session.expires_at * 1000 > Date.now() + 60_000)) {
      return this.session;
    }

    // Do this before anonymous signup. Otherwise a failed secure write could orphan
    // the only refresh token for a backend identity to which a paid licence is bound.
    await ensureVegaSecureStorage();

    let saved = await getSecureItem(SECURE_SESSION_KEY);
    const legacy = await AsyncStorage.getItem(LEGACY_SESSION_KEY);
    if (saved === null && legacy !== null) {
      // Migrate old plaintext sessions transactionally: write and verify encrypted
      // storage first, then remove the legacy plaintext record.
      const previous = parseSession(legacy);
      await setSecureItem(SECURE_SESSION_KEY, JSON.stringify(previous));
      await AsyncStorage.removeItem(LEGACY_SESSION_KEY);
      saved = JSON.stringify(previous);
    } else if (saved !== null && legacy !== null) {
      // A prior interrupted migration may have left the old plaintext copy behind.
      await AsyncStorage.removeItem(LEGACY_SESSION_KEY);
    }

    if (saved !== null) {
      const previous = parseSession(saved);
      // A transient timeout or rejected refresh must not discard the only durable
      // anonymous identity. Creating a replacement account would orphan a paid licence.
      return this.auth("token?grant_type=refresh_token", {
        refresh_token: previous.refresh_token,
      });
    }
    return this.auth("signup", { data: { app: "DRIFT" } });
  }

  private async call<T>(name: string, payload: unknown): Promise<T> {
    const session = await this.getSession();
    return postJson<T>(
      `${this.baseUrl}/functions/v1/${name}`,
      payload,
      {
        apikey: ANON_KEY,
        Authorization: `Bearer ${session.access_token}`,
        "Content-Type": "application/json",
      },
      `DRIFT ${name}`,
    );
  }

  async register(): Promise<VegaDevice> {
    if (!this.isConfigured) throw new Error("DRIFT licensing is not configured in this Vega build.");
    if (this.device) return this.device;
    let installationId = await AsyncStorage.getItem("drift:licensing:installation-id");
    if (!installationId) {
      installationId = await createInstallationUuid();
      await AsyncStorage.setItem("drift:licensing:installation-id", installationId);
    }
    const result = await this.call<{ device: VegaDevice }>("device-register", {
      installationId,
      platform: "fire_tv_vega",
      deviceName: "Amazon Fire TV Vega",
    });
    this.device = result.device;
    return result.device;
  }

  async createPairing(): Promise<VegaPairing> {
    const device = await this.register();
    return this.call<VegaPairing>("pairing-create", { deviceId: device.id });
  }

  async refreshEntitlement(): Promise<string> {
    const device = await this.register();
    const result = await this.call<{ entitlement: { active: boolean; type: string } }>(
      "entitlement-snapshot",
      { deviceId: device.id },
    );
    if (result.entitlement.active && result.entitlement.type === "FREE_TRIAL") {
      return "Your seven-day free DRIFT Premium trial is active. No payment is taken during the trial.";
    }
    return result.entitlement.active
      ? `DRIFT Premium active — ${result.entitlement.type}.`
      : "This device is currently on the free player tier.";
  }
}
