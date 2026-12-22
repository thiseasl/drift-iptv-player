import type { DriftLicensingStorage } from "../../web-tv-core/src/licensing.js";
import { UI_LANGUAGE_STORAGE_KEY, normalizeUiLanguage, uiText } from "../../web-tv-core/dist/ui-language.js";

function storageLanguage(): string {
  try {
    return normalizeUiLanguage(globalThis.localStorage?.getItem(UI_LANGUAGE_STORAGE_KEY));
  } catch {
    return "en";
  }
}

interface TizenKeyManagerAlias {
  name?: string;
}

interface TizenKeyManager {
  saveData(
    name: string,
    rawData: string,
    password: string | null,
    successCallback?: () => void,
    errorCallback?: (error: unknown) => void,
  ): void;
  getData(alias: TizenKeyManagerAlias | string, password?: string | null): string;
  removeData(alias: TizenKeyManagerAlias | string): void;
  getDataAliasList(): TizenKeyManagerAlias[];
}

interface TizenWindow {
  tizen?: { keymanager?: TizenKeyManager };
}

function keyManager(hostWindow: TizenWindow = window as TizenWindow): TizenKeyManager | null {
  return hostWindow.tizen?.keymanager ?? null;
}

function findAlias(manager: TizenKeyManager, name: string): TizenKeyManagerAlias | null {
  try {
    return manager.getDataAliasList().find((alias) => alias.name === name) ?? null;
  } catch {
    return null;
  }
}

export function tizenSecureStorageAvailable(hostWindow: TizenWindow = window as TizenWindow): boolean {
  return Boolean(keyManager(hostWindow));
}

export async function readTizenSecret(name: string, hostWindow: TizenWindow = window as TizenWindow): Promise<string | null> {
  const manager = keyManager(hostWindow);
  if (!manager) return null;
  const alias = findAlias(manager, name);
  if (!alias) return null;
  try {
    return manager.getData(alias);
  } catch {
    return null;
  }
}

export async function writeTizenSecret(
  name: string,
  value: string,
  hostWindow: TizenWindow = window as TizenWindow,
): Promise<void> {
  const manager = keyManager(hostWindow);
  if (!manager) throw new Error(uiText(storageLanguage(), "tizenKeyManagerUnavailable"));
  const existing = findAlias(manager, name);
  if (existing) {
    try { manager.removeData(existing); } catch { /* Replace the previous value below. */ }
  }
  await new Promise<void>((resolve, reject) => {
    manager.saveData(name, value, null, () => resolve(), (error) => {
      reject(error instanceof Error ? error : new Error("Tizen Key Manager rejected the write."));
    });
  });
}

export async function deleteTizenSecret(name: string, hostWindow: TizenWindow = window as TizenWindow): Promise<void> {
  const manager = keyManager(hostWindow);
  if (!manager) return;
  const alias = findAlias(manager, name);
  if (!alias) return;
  manager.removeData(alias);
}

export function createTizenLicensingStorage(
  hostWindow: TizenWindow = window as TizenWindow,
  fallback: Storage | null = typeof localStorage === "undefined" ? null : localStorage,
): DriftLicensingStorage {
  return {
    async getItem(key: string): Promise<string | null> {
      if (tizenSecureStorageAvailable(hostWindow)) {
        const secured = await readTizenSecret(key, hostWindow);
        if (secured !== null) return secured;
        const legacy = fallback?.getItem(key) ?? null;
        if (legacy) {
          await writeTizenSecret(key, legacy, hostWindow);
          fallback?.removeItem(key);
        }
        return legacy;
      }
      return fallback?.getItem(key) ?? null;
    },
    async setItem(key: string, value: string): Promise<void> {
      if (tizenSecureStorageAvailable(hostWindow)) {
        if (!value) {
          await deleteTizenSecret(key, hostWindow);
          fallback?.removeItem(key);
          return;
        }
        await writeTizenSecret(key, value, hostWindow);
        fallback?.removeItem(key);
        return;
      }
      fallback?.setItem(key, value);
    },
  };
}
