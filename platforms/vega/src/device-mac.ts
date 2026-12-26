import AsyncStorage from "@amazon-devices/react-native-async-storage__async-storage";

const APP_MAC_STORAGE_KEY = "drift:app-mac";

const PLACEHOLDER_MACS = new Set(["000000000000", "FFFFFFFFFFFF", "020000000000"]);

export function normalizeMacAddress(value: string | null | undefined): string | null {
  if (!value) return null;
  const hex = value.trim().replace(/[^0-9a-fA-F]/g, "").toUpperCase();
  if (hex.length !== 12) return null;
  if (PLACEHOLDER_MACS.has(hex)) return null;
  const firstOctet = Number.parseInt(hex.slice(0, 2), 16);
  if ((firstOctet & 0x01) === 0x01) return null;
  return hex.match(/.{2}/g)!.join(":");
}

export function isHardwareMac(value: string | null | undefined): boolean {
  const mac = normalizeMacAddress(value);
  if (!mac) return false;
  const firstOctet = Number.parseInt(mac.slice(0, 2), 16);
  return (firstOctet & 0x02) === 0;
}

export function deriveAppMacFromDeviceId(deviceId: string): string {
  let hashA = 2166136261;
  let hashB = 2166136261 ^ 0x9e3779b9;
  for (let index = 0; index < deviceId.length; index += 1) {
    const code = deviceId.charCodeAt(index);
    hashA = Math.imul(hashA ^ code, 16777619);
    hashB = Math.imul(hashB ^ code, 16777619);
  }
  const bytes = [
    (hashA >>> 24) & 0xff,
    (hashA >>> 16) & 0xff,
    (hashA >>> 8) & 0xff,
    hashA & 0xff,
    (hashB >>> 24) & 0xff,
    (hashB >>> 16) & 0xff,
  ];
  bytes[0] = (bytes[0]! | 0x02) & 0xfe;
  return bytes.map((byte) => byte.toString(16).padStart(2, "0").toUpperCase()).join(":");
}

async function readPlatformMac(): Promise<string | null> {
  const native = globalThis as {
    KeplerDeviceInfo?: { getMacAddress?: () => Promise<string> | string };
    DeviceInfo?: { getMacAddress?: () => Promise<string> | string };
  };
  const readers = [native.KeplerDeviceInfo?.getMacAddress, native.DeviceInfo?.getMacAddress];
  for (const reader of readers) {
    if (typeof reader !== "function") continue;
    try {
      const mac = normalizeMacAddress(String(await reader()));
      if (isHardwareMac(mac)) return mac;
    } catch {
      // Vega currently exposes no public MAC reader in this app; keep probing safely.
    }
  }
  return null;
}

export async function resolveDisplayMac(deviceId: string): Promise<string> {
  const platformMac = await readPlatformMac();
  if (platformMac) return platformMac;
  const stored = normalizeMacAddress(await AsyncStorage.getItem(APP_MAC_STORAGE_KEY));
  if (stored) return stored;
  const derived = deriveAppMacFromDeviceId(deviceId || "DRIFT");
  await AsyncStorage.setItem(APP_MAC_STORAGE_KEY, derived);
  return derived;
}
