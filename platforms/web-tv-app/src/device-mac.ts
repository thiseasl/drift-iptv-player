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

export function persistAppMac(deviceId: string, storage: Pick<Storage, "getItem" | "setItem"> = localStorage): string {
  const existing = normalizeMacAddress(storage.getItem(APP_MAC_STORAGE_KEY));
  if (existing) return existing;
  const derived = deriveAppMacFromDeviceId(deviceId || "DRIFT");
  storage.setItem(APP_MAC_STORAGE_KEY, derived);
  return derived;
}

function firstUsableMac(values: Array<string | null | undefined>): string | null {
  for (const value of values) {
    if (!isHardwareMac(value)) continue;
    const mac = normalizeMacAddress(value);
    if (mac) return mac;
  }
  return null;
}

async function readTizenMac(): Promise<string | null> {
  const network = (globalThis as { webapis?: { network?: { getMac?: () => string } } }).webapis?.network;
  if (typeof network?.getMac !== "function") return null;
  try {
    const mac = normalizeMacAddress(network.getMac());
    return isHardwareMac(mac) ? mac : null;
  } catch {
    return null;
  }
}

async function readWebOsMac(): Promise<string | null> {
  const webOS = (globalThis as {
    webOS?: { service?: { request?: (uri: string, options: Record<string, unknown>) => void } };
    PalmServiceBridge?: new () => {
      onservicecallback: ((payload: string) => void) | null;
      call: (uri: string, params: string) => void;
    };
  });
  const fromStatus = (status: Record<string, unknown> | null): string | null => {
    if (!status) return null;
    const wired = status.wired as { macAddress?: string } | undefined;
    const wifi = status.wifi as { macAddress?: string } | undefined;
    const wiredInfo = status.wiredInfo as { macAddress?: string } | undefined;
    const wifiInfo = status.wifiInfo as { macAddress?: string } | undefined;
    return firstUsableMac([
      wired?.macAddress,
      wifi?.macAddress,
      wiredInfo?.macAddress,
      wifiInfo?.macAddress,
      typeof status.macAddress === "string" ? status.macAddress : null,
    ]);
  };

  if (typeof webOS.webOS?.service?.request === "function") {
    const status = await new Promise<Record<string, unknown> | null>((resolve) => {
      const timer = window.setTimeout(() => resolve(null), 1500);
      webOS.webOS!.service!.request!("luna://com.webos.service.connectionmanager/getStatus", {
        method: "getStatus",
        onSuccess: (payload: Record<string, unknown>) => {
          window.clearTimeout(timer);
          resolve(payload);
        },
        onFailure: () => {
          window.clearTimeout(timer);
          resolve(null);
        },
      });
    });
    const mac = fromStatus(status);
    if (mac) return mac;
  }

  if (typeof webOS.PalmServiceBridge === "function") {
    const status = await new Promise<Record<string, unknown> | null>((resolve) => {
      try {
        const bridge = new webOS.PalmServiceBridge!();
        const timer = window.setTimeout(() => resolve(null), 1500);
        bridge.onservicecallback = (payload: string) => {
          window.clearTimeout(timer);
          try { resolve(JSON.parse(payload) as Record<string, unknown>); }
          catch { resolve(null); }
        };
        bridge.call("luna://com.palm.connectionmanager/getStatus", "{}");
      } catch {
        resolve(null);
      }
    });
    return fromStatus(status);
  }
  return null;
}

function readVidaaMac(): string | null {
  const host = globalThis as Record<string, unknown>;
  const candidates = ["Hisense_GetMacAddress", "Hisense_GetNetMacAddress", "Hisense_GetWifiMac", "Hisense_GetWiredMac"];
  for (const name of candidates) {
    const reader = host[name];
    if (typeof reader !== "function") continue;
    try {
      const mac = normalizeMacAddress(String((reader as () => unknown)() ?? ""));
      if (isHardwareMac(mac)) return mac;
    } catch {
      // Try the next documented Hisense reader if this one is missing or blocked.
    }
  }
  return null;
}

function readWhaleMac(): string | null {
  const info = (globalThis as { DeviceInfo?: Record<string, unknown> }).DeviceInfo;
  if (!info) return null;
  const product = info.Product as Record<string, unknown> | undefined;
  const network = info.Network as Record<string, unknown> | undefined;
  return firstUsableMac([
    typeof info.mac === "string" ? info.mac : null,
    typeof info.macAddress === "string" ? info.macAddress : null,
    typeof product?.mac === "string" ? product.mac : null,
    typeof product?.macAddress === "string" ? product.macAddress : null,
    typeof network?.mac === "string" ? network.mac : null,
    typeof network?.macAddress === "string" ? network.macAddress : null,
  ]);
}

async function readTitanMac(): Promise<string | null> {
  const titan = (globalThis as {
    TitanSDK?: { getTitanSDK?: () => { deviceInfo?: { getDeviceInfo?: () => Promise<Record<string, unknown>> } } };
  }).TitanSDK?.getTitanSDK?.();
  try {
    const info = await titan?.deviceInfo?.getDeviceInfo?.();
    if (!info) return null;
    return firstUsableMac([
      typeof info.mac === "string" ? info.mac : null,
      typeof info.macAddress === "string" ? info.macAddress : null,
      typeof info.ethernetMac === "string" ? info.ethernetMac : null,
      typeof info.wifiMac === "string" ? info.wifiMac : null,
    ]);
  } catch {
    return null;
  }
}

async function readWindowsMac(): Promise<string | null> {
  const bridge = (globalThis as {
    chrome?: { webview?: { postMessage?: (message: string) => void; addEventListener?: (type: "message", listener: (event: MessageEvent) => void) => void; removeEventListener?: (type: "message", listener: (event: MessageEvent) => void) => void } };
  }).chrome?.webview;
  if (!bridge?.postMessage || !bridge.addEventListener || !bridge.removeEventListener) return null;
  const requestId = "drift-mac-" + Date.now();
  return await new Promise((resolve) => {
    const timeout = window.setTimeout(() => {
      bridge.removeEventListener!("message", onMessage);
      resolve(null);
    }, 2500);
    const onMessage = (event: MessageEvent) => {
      let response: unknown;
      try { response = typeof event.data === "string" ? JSON.parse(event.data) : event.data; }
      catch { return; }
      if (!response || typeof response !== "object" || !("requestId" in response) || response.requestId !== requestId) return;
      window.clearTimeout(timeout);
      bridge.removeEventListener!("message", onMessage);
      const mac = "mac" in response && typeof response.mac === "string" ? response.mac : "";
      resolve(isHardwareMac(mac) ? normalizeMacAddress(mac) : null);
    };
    bridge.addEventListener!("message", onMessage);
    bridge.postMessage!(JSON.stringify({ requestId, operation: "mac" }));
  });
}

export async function resolvePlatformMac(): Promise<string | null> {
  return (await readTizenMac())
    ?? (await readWebOsMac())
    ?? readVidaaMac()
    ?? readWhaleMac()
    ?? (await readTitanMac())
    ?? (await readWindowsMac());
}

export async function resolveDisplayMac(deviceId: string): Promise<{ mac: string; source: "platform" | "app" }> {
  const platformMac = await resolvePlatformMac();
  if (platformMac) return { mac: platformMac, source: "platform" };
  return { mac: persistAppMac(deviceId), source: "app" };
}
