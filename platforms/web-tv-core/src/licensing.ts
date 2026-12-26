export interface DriftLicensingConfig {
  supabaseUrl: string;
  anonKey: string;
  platform: string;
  deviceName?: string;
}

export interface DriftEntitlement {
  type: string;
  active: boolean;
  source: string | null;
  productKey: string | null;
  startsAt: string | null;
  expiresAt: string | null;
  status: string;
}

interface AuthSession {
  access_token: string;
  refresh_token: string;
  expires_at?: number;
}

export interface DriftLicensingStorage {
  getItem(key: string): string | null | Promise<string | null>;
  setItem(key: string, value: string): void | Promise<void>;
}

export interface DriftDevice {
  id: string;
  deviceId: string;
  platform: string;
  deviceName: string | null;
}

export interface DriftPairing {
  deviceId: string;
  activationUrl: string;
  expiresAt: string;
  expiresInSeconds: number;
}

/**
 * Device registration for browser/TV clients.
 * Uses a Supabase anonymous auth identity and a persistent app installation UUID.
 * It never reads or sends a hardware MAC address.
 */
export class DriftLicensingClient {
  private readonly baseUrl: string;
  private session: AuthSession | null = null;
  private device: DriftDevice | null = null;

  constructor(
    private readonly config: DriftLicensingConfig,
    private readonly storage: DriftLicensingStorage,
  ) {
    this.baseUrl = config.supabaseUrl.replace(/\/$/, "");
  }

  get isConfigured(): boolean {
    return this.baseUrl.startsWith("https://") &&
      !this.baseUrl.includes("YOUR_PROJECT_REF") &&
      this.config.anonKey.length > 0 &&
      this.config.anonKey !== "YOUR_SUPABASE_ANON_KEY";
  }

  private async authRequest(path: string, body: unknown): Promise<AuthSession> {
    const response = await fetch(`${this.baseUrl}/auth/v1/${path}`, {
      method: "POST",
      headers: {
        apikey: this.config.anonKey,
        "Content-Type": "application/json",
      },
      body: JSON.stringify(body),
    });
    const data = await response.json() as Partial<AuthSession> & {
      msg?: string;
      message?: string;
    };
    if (!response.ok || !data.access_token || !data.refresh_token) {
      throw new Error(data.msg || data.message || "DRIFT account session could not be created.");
    }
    const session = data as AuthSession;
    await this.storage.setItem("drift.auth.session.v1", JSON.stringify(session));
    return session;
  }

  private async getSession(): Promise<AuthSession> {
    if (this.session && (!this.session.expires_at || this.session.expires_at * 1000 > Date.now() + 60_000)) {
      return this.session;
    }
    const stored = await this.storage.getItem("drift.auth.session.v1");
    if (stored) {
      let previous: AuthSession;
      try {
        previous = JSON.parse(stored) as AuthSession;
      } catch {
        throw new Error("The saved DRIFT licensing session is unreadable. Do not reinstall the app; contact DRIFT support to protect your device licence.");
      }
      if (!previous.refresh_token) {
        throw new Error("The saved DRIFT licensing session is incomplete. Do not reinstall the app; contact DRIFT support to protect your device licence.");
      }
      // A transient timeout or rejected refresh must not discard the only durable
      // anonymous identity. Creating a replacement account would orphan a paid licence.
      this.session = await this.authRequest(
        "token?grant_type=refresh_token",
        { refresh_token: previous.refresh_token },
      );
      return this.session;
    }
    this.session = await this.authRequest("signup", { data: { app: "DRIFT" } });
    return this.session;
  }

  private async call<T>(name: string, payload: unknown): Promise<T> {
    const session = await this.getSession();
    const response = await fetch(`${this.baseUrl}/functions/v1/${name}`, {
      method: "POST",
      headers: {
        apikey: this.config.anonKey,
        Authorization: `Bearer ${session.access_token}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify(payload),
    });
    const data = await response.json() as T & { error?: string };
    if (!response.ok) {
      throw new Error(data.error || `DRIFT ${name} request failed.`);
    }
    return data;
  }

  private createInstallationId(): string {
    const bytes = new Uint8Array(16);
    if (typeof crypto !== "undefined" && crypto.getRandomValues) {
      crypto.getRandomValues(bytes);
    } else {
      for (let index = 0; index < bytes.length; index += 1) {
        bytes[index] = Math.floor(Math.random() * 256);
      }
    }
    bytes[6] = (bytes[6]! & 0x0f) | 0x40;
    bytes[8] = (bytes[8]! & 0x3f) | 0x80;
    const hex = Array.from(bytes, (byte) => byte.toString(16).padStart(2, "0")).join("");
    return `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${hex.slice(16, 20)}-${hex.slice(20)}`;
  }

  private async installationId(): Promise<string> {
    const key = "drift.installation.id.v1";
    const existing = await this.storage.getItem(key);
    if (existing && /^[0-9a-f-]{36}$/i.test(existing)) return existing;
    const value = this.createInstallationId();
    await this.storage.setItem(key, value);
    return value;
  }

  async initialize(): Promise<DriftDevice> {
    if (this.device) return this.device;
    const result = await this.call<{ device: DriftDevice }>("device-register", {
      installationId: await this.installationId(),
      platform: this.config.platform,
      deviceName: this.config.deviceName ?? "DRIFT",
    });
    this.device = result.device;
    await this.storage.setItem("drift.device.record.v1", JSON.stringify(result.device));
    return result.device;
  }

  async createPairing(): Promise<DriftPairing> {
    const device = await this.initialize();
    return this.call<DriftPairing>("pairing-create", { deviceId: device.id });
  }

  async refreshEntitlement(): Promise<DriftEntitlement> {
    const device = await this.initialize();
    const result = await this.call<{ entitlement: DriftEntitlement }>(
      "entitlement-snapshot",
      { deviceId: device.id },
    );
    await this.storage.setItem("drift.entitlement.snapshot.v1", JSON.stringify(result.entitlement));
    return result.entitlement;
  }

  async cachedEntitlement(): Promise<DriftEntitlement | null> {
    const stored = await this.storage.getItem("drift.entitlement.snapshot.v1");
    if (!stored) return null;
    try {
      return JSON.parse(stored) as DriftEntitlement;
    } catch {
      return null;
    }
  }
}
