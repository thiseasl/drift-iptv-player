import AsyncStorage from "@amazon-devices/react-native-async-storage__async-storage";
import { Crypto } from "@amazon-devices/keplercrypto";
import { createInstallationId } from "./installation-id";
import { DRIFT_SUPABASE_ANON_KEY, DRIFT_SUPABASE_URL } from "./drift-config";
import { postJson } from "./licensing-http";
import { readProtectedSecret, writeProtectedSecret } from "./vega-keyvault";
import { playbackAllowed, uiText, type DriftPlaybackEntitlement } from "@drift/web-tv-core";
import type { VegaSecretStore } from "./vega-secure-storage";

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

const secretStore: VegaSecretStore = {
  getItem: (key) => AsyncStorage.getItem(key),
  setItem: (key, value) => AsyncStorage.setItem(key, value),
  removeItem: (key) => AsyncStorage.removeItem(key),
};

async function readLicensingSecret(key: string): Promise<string | null> {
  return readProtectedSecret(secretStore, key);
}

async function writeLicensingSecret(key: string, value: string): Promise<void> {
  await writeProtectedSecret(secretStore, key, value);
}

/**
 * Vega device activation client.
 * Refresh tokens are stored as AES-GCM ciphertext. The wrapping key is a
 * non-exportable KeyVault key reached through the native DriftKeyVault TurboModule.
 * Persistence fails closed unless KeyVault reports TEE protection. Vega Virtual
 * Device TEE reports are not proof of retail hardware backing.
 */
export class VegaLicensingClient {
  private session: Session | null = null;
  private device: VegaDevice | null = null;
  private entitlement: DriftPlaybackEntitlement | null = null;
  private readonly baseUrl = BASE_URL.replace(/\/$/, "");

  get isConfigured(): boolean {
    return this.baseUrl.startsWith("https://") &&
      !this.baseUrl.includes("YOUR_PROJECT_REF") &&
      ANON_KEY.length > 0 &&
      ANON_KEY !== "YOUR_SUPABASE_ANON_KEY";
  }

  private async auth(path: string, payload: unknown): Promise<Session> {
    const data = await postJson<Partial<Session>>(
      `${this.baseUrl}/auth/v1/${path}`,
      payload,
      { apikey: ANON_KEY, "Content-Type": "application/json" },
      "DRIFT sign-in",
    );
    if (!data.access_token || !data.refresh_token) {
      throw new Error(uiText("en", "sessionIncomplete"));
    }
    const session = data as Session;
    await writeLicensingSecret("drift:licensing:session:v1", JSON.stringify(session));
    this.session = session;
    return session;
  }

  private async getSession(): Promise<Session> {
    if (this.session && (!this.session.expires_at || this.session.expires_at * 1000 > Date.now() + 60_000)) {
      return this.session;
    }
    const saved = await readLicensingSecret("drift:licensing:session:v1");
    if (saved !== null) {
      let previous: Session;
      try {
        previous = JSON.parse(saved) as Session;
      } catch {
        // Never silently create a new anonymous identity: the existing backend
        // device and any paid licence are bound to the identity represented here.
        throw new Error(uiText("en", "sessionUnreadable"));
      }
      if (!previous.refresh_token) {
        throw new Error(uiText("en", "sessionIncompleteSaved"));
      }
      if (!saved.startsWith("v1:")) {
        await writeLicensingSecret("drift:licensing:session:v1", saved);
      }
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
    if (!this.isConfigured) throw new Error(uiText("en", "licensingUnconfigured"));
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

  async refreshEntitlement(language = "en"): Promise<string> {
    const snapshot = await this.refreshEntitlementSnapshot();
    if (snapshot.active && snapshot.type === "FREE_TRIAL") {
      return uiText(language, "trialActive");
    }
    return snapshot.active
      ? uiText(language, "premiumActive", { type: snapshot.type ?? "Premium" })
      : uiText(language, "freeTier");
  }

  async refreshEntitlementSnapshot(): Promise<DriftPlaybackEntitlement> {
    const device = await this.register();
    const result = await this.call<{ entitlement: DriftPlaybackEntitlement & { type: string } }>(
      "entitlement-snapshot",
      { deviceId: device.id },
    );
    this.entitlement = result.entitlement;
    await AsyncStorage.setItem("drift:entitlement:snapshot:v1", JSON.stringify(result.entitlement));
    return result.entitlement;
  }

  async cachedEntitlement(): Promise<DriftPlaybackEntitlement | null> {
    if (this.entitlement) return this.entitlement;
    const stored = await AsyncStorage.getItem("drift:entitlement:snapshot:v1");
    if (!stored) return null;
    try {
      this.entitlement = JSON.parse(stored) as DriftPlaybackEntitlement;
      return this.entitlement;
    } catch {
      return null;
    }
  }

  async playbackAllowed(): Promise<boolean> {
    return playbackAllowed({
      licensingConfigured: this.isConfigured,
      entitlement: await this.cachedEntitlement(),
    });
  }
}
