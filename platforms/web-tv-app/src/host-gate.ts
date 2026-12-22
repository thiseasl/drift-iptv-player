import { UI_LANGUAGE_STORAGE_KEY, normalizeUiLanguage, uiText } from "../../web-tv-core/dist/ui-language.js";

export type SupportedPlayerHost = "tizen" | "webos" | "windows" | "vidaa" | "whale" | "titan";

function hostGateLanguage(): string {
  try {
    return normalizeUiLanguage(globalThis.localStorage?.getItem(UI_LANGUAGE_STORAGE_KEY));
  } catch {
    return "en";
  }
}

interface WhaleDeviceInfo {
  Channel?: { appStore?: string };
  Product?: { platform?: string };
}

interface PlayerHostWindow {
  tizen?: unknown;
  webapis?: { avplay?: unknown };
  webOSSystem?: unknown;
  PalmSystem?: unknown;
  chrome?: { webview?: unknown };
  location?: { hostname?: string; protocol?: string };
  navigator?: { userAgent?: string };
  Hisense_GetModelName?: unknown;
  Hisense_GetDeviceID?: unknown;
  DeviceInfo?: WhaleDeviceInfo;
  TitanSDK?: unknown;
  document?: Document;
}

export interface PlayerHostLoaders {
  loadWhaleDeviceInfo?: () => Promise<WhaleDeviceInfo | null>;
  loadTitanSdk?: () => Promise<boolean>;
}

let resolvedPlayerHost: SupportedPlayerHost | null = null;

function hostUserAgent(hostWindow: PlayerHostWindow): string {
  return hostWindow.navigator?.userAgent
    ?? (typeof navigator !== "undefined" ? navigator.userAgent : "");
}

function isFunction(value: unknown): boolean {
  return typeof value === "function";
}

function isKnownDeviceValue(value: string | undefined): boolean {
  return Boolean(value && value.trim() && value.trim().toLowerCase() !== "unknown");
}

export function isWhaleUserAgent(userAgent: string): boolean {
  return userAgent.includes("WhaleTV/") || userAgent.includes("SmartTvA/");
}

export function isRealWhaleDevice(info: WhaleDeviceInfo | null | undefined): boolean {
  return isKnownDeviceValue(info?.Channel?.appStore) || isKnownDeviceValue(info?.Product?.platform);
}

export function detectSupportedPlayerHost(
  hostWindow: PlayerHostWindow = window as PlayerHostWindow,
): SupportedPlayerHost | null {
  if (hostWindow.tizen || hostWindow.webapis?.avplay) return "tizen";
  if (hostWindow.webOSSystem || hostWindow.PalmSystem) return "webos";
  const hostname = hostWindow.location?.hostname?.toLowerCase() ?? "";
  if (hostWindow.chrome?.webview && hostname === "drift.local") return "windows";
  if (isFunction(hostWindow.Hisense_GetModelName) || isFunction(hostWindow.Hisense_GetDeviceID)) {
    return "vidaa";
  }
  if (isRealWhaleDevice(hostWindow.DeviceInfo)) return "whale";
  if (hostWindow.TitanSDK) return "titan";
  return null;
}

export function getResolvedPlayerHost(): SupportedPlayerHost | null {
  return resolvedPlayerHost;
}

async function loadScript(documentRef: Document, src: string): Promise<void> {
  await new Promise<void>((resolve, reject) => {
    const script = documentRef.createElement("script");
    script.src = src;
    script.async = true;
    script.onload = () => resolve();
    script.onerror = () => reject(new Error(`Could not load ${src}`));
    documentRef.head.append(script);
  });
}

async function defaultLoadWhaleDeviceInfo(hostWindow: PlayerHostWindow): Promise<WhaleDeviceInfo | null> {
  if (hostWindow.DeviceInfo) return hostWindow.DeviceInfo;
  const documentRef = hostWindow.document ?? (typeof document !== "undefined" ? document : null);
  if (!documentRef) return null;
  try {
    await loadScript(documentRef, "https://cache.zeasn.tv/webstatic/homepage_web/deviceinfo/zeasn_deviceInfo_sdk.js");
  } catch {
    return null;
  }
  const started = Date.now();
  while (Date.now() - started < 4_000) {
    if (hostWindow.DeviceInfo) return hostWindow.DeviceInfo;
    await new Promise((resolve) => setTimeout(resolve, 50));
  }
  return hostWindow.DeviceInfo ?? null;
}

async function defaultLoadTitanSdk(hostWindow: PlayerHostWindow): Promise<boolean> {
  if (hostWindow.TitanSDK) return true;
  try {
    const module = await import("@titan-os/sdk");
    const sdk = module.getTitanSDK();
    await sdk.isReady;
    const info = await sdk.deviceInfo.getDeviceInfo();
    return Boolean(info);
  } catch {
    const documentRef = hostWindow.document ?? (typeof document !== "undefined" ? document : null);
    if (!documentRef) return false;
    try {
      await loadScript(documentRef, "https://sdk.titanos.tv/sdk/sdk.js");
      const titanGlobal = (hostWindow as PlayerHostWindow & {
        TitanSDK?: { getTitanSDK?: () => { isReady: Promise<unknown>; deviceInfo: { getDeviceInfo: () => Promise<unknown> } } };
      }).TitanSDK;
      const sdk = titanGlobal?.getTitanSDK?.();
      if (!sdk) return false;
      await sdk.isReady;
      return Boolean(await sdk.deviceInfo.getDeviceInfo());
    } catch {
      return false;
    }
  }
}

export async function resolveSupportedPlayerHost(
  hostWindow: PlayerHostWindow = window as PlayerHostWindow,
  loaders: PlayerHostLoaders = {},
): Promise<SupportedPlayerHost | null> {
  const immediate = detectSupportedPlayerHost(hostWindow);
  if (immediate) {
    resolvedPlayerHost = immediate;
    return immediate;
  }

  const userAgent = hostUserAgent(hostWindow);
  if (isWhaleUserAgent(userAgent)) {
    const info = await (loaders.loadWhaleDeviceInfo ?? (() => defaultLoadWhaleDeviceInfo(hostWindow)))();
    if (isRealWhaleDevice(info)) {
      resolvedPlayerHost = "whale";
      return "whale";
    }
  }
  if (userAgent.includes("TitanOS/")) {
    const ready = await (loaders.loadTitanSdk ?? (() => defaultLoadTitanSdk(hostWindow)))();
    if (ready) {
      resolvedPlayerHost = "titan";
      return "titan";
    }
  }
  resolvedPlayerHost = null;
  return null;
}

export function showUnsupportedPlayerHost(documentRef: Document = document): void {
  documentRef.title = "DRIFT IPTV Player";
  documentRef.body.replaceChildren();
  const main = documentRef.createElement("main");
  main.setAttribute("style", "max-width:42rem;margin:12vh auto;padding:2rem;font-family:sans-serif;color:#e8eefc;background:#080b18;min-height:100vh");
  const heading = documentRef.createElement("h1");
  heading.textContent = "DRIFT IPTV Player";
  const message = documentRef.createElement("p");
  const language = hostGateLanguage();
  message.textContent = uiText(language, "installedAppOnlyTv");
  const detail = documentRef.createElement("p");
  detail.textContent = uiText(language, "installedAppOnlyDetail");
  main.append(heading, message, detail);
  documentRef.body.append(main);
}
