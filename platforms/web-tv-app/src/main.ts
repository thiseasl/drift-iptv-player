import {
  buildXtreamAccountUrl,
  buildXtreamApiUrl,
  buildXtreamStreamUrl,
  parseM3u,
  parseXtreamAccountStatus,
  parseXtreamSeriesEpisodes,
  parseXtreamVodInfo,
  stableJavaHashHex,
  parseXmltvNowNext,
  parseXmltvSchedule,
  xtreamAccountError,
  filterAdultContent,
  isAdultContent,
  buildProfileLibraryKey,
  createParentalPinRecord,
  createProfileId,
  DEFAULT_PROFILE,
  isKidsProfile,
  isValidParentalPin,
  MAX_PROFILES,
  migrateLegacyProfiles,
  parseParentalPinRecord,
  parseProfileList,
  parseSavedSources,
  parseSourceBackup,
  serializeProfileList,
  serializeSavedSources,
  serializeSourceBackup,
  upsertSavedSource,
  UI_LANGUAGE_STORAGE_KEY,
  normalizeUiLanguage,
  uiText,
  validatedProfileName,
  validatedSourceName,
  verifyParentalPin,
  canRetryPlayback,
  playbackRetryDelayMs,
  shouldRetryPlayback,
  playbackAllowed,
  type SavedSourceRecord,
  type TvProfile,
  type XmltvNowNext,
  type XmltvProgramme,
  type PlaylistChannel,
  type XtreamCredentials,
} from "../../web-tv-core/src/index.js";
import { createMediaEngine } from "./media-engine.js";
import { resolveSupportedPlayerHost, showUnsupportedPlayerHost, type SupportedPlayerHost } from "./host-gate.js";
import { createTizenLicensingStorage, readTizenSecret, tizenSecureStorageAvailable, writeTizenSecret, deleteTizenSecret } from "./tizen-secure-storage.js";
import { createEncryptedLocalLicensingStorage, readEncryptedLocalSecret, writeEncryptedLocalSecret } from "./encrypted-local-storage.js";
import { DriftLicensingClient, type DriftLicensingStorage } from "../../web-tv-core/src/licensing.js";
import { createQrMatrix } from "../../shared-js/qr-matrix.js";
import { resolveDisplayMac, resolvePlatformMac } from "./device-mac.js";
import "./styles.css";

type DriftRuntimeConfig = { supabaseUrl?: string; supabaseAnonKey?: string };
type DriftWindowsSecureStorage = {
  Read(key: string): Promise<string | null>;
  Save(key: string, value: string): Promise<void>;
  Delete(key: string): Promise<void>;
};

declare global {
  interface Window {
    tizen?: {
      tvinputdevice?: {
        registerKeyBatch?: (keys: string[]) => void;
        registerKey?: (key: string) => void;
      };
    };
    DRIFT_RUNTIME_CONFIG?: DriftRuntimeConfig;
    chrome?: {
      webview?: {
        hostObjects?: { driftSecureStorage?: DriftWindowsSecureStorage };
        postMessage?: (message: string) => void;
        addEventListener?: (type: "message", listener: (event: MessageEvent) => void) => void;
        removeEventListener?: (type: "message", listener: (event: MessageEvent) => void) => void;
      };
    };
  }
}

void bootDriftApp();

async function bootDriftApp(): Promise<void> {
  const supportedPlayerHost = await resolveSupportedPlayerHost();
  if (!supportedPlayerHost) {
    showUnsupportedPlayerHost();
    throw new Error(uiText(normalizeUiLanguage(localStorage.getItem(UI_LANGUAGE_STORAGE_KEY)), "installedAppOnly"));
  }
  document.getElementById("app")?.removeAttribute("hidden");
  await startDriftApp(supportedPlayerHost);
}

async function startDriftApp(supportedPlayerHost: SupportedPlayerHost): Promise<void> {

const MAX_PLAYLIST_BYTES = 25 * 1024 * 1024;
const PLAYLIST_DOWNLOAD_TIMEOUT_MS = 30_000;

const XTREAM_REQUEST_TIMEOUT_MS = 20_000;

/** Bound every provider API request so a stalled Xtream server cannot leave
 * setup, catalogue loading or episode navigation spinning indefinitely. */
async function fetchWithTimeout(
  input: RequestInfo | URL,
  init: RequestInit = {},
  timeoutMs = XTREAM_REQUEST_TIMEOUT_MS,
): Promise<Response> {
  if (typeof AbortController === "undefined") return fetch(input, init);
  const controller = new AbortController();
  const timeout = window.setTimeout(() => controller.abort(), timeoutMs);
  try {
    const response = await fetch(input, { ...init, signal: controller.signal });
    return response;
  } catch (error) {
    if (controller.signal.aborted) {
      throw new Error(`The provider request timed out after ${Math.round(timeoutMs / 1000)} seconds.`);
    }
    throw error;
  } finally {
    window.clearTimeout(timeout);
  }
}

function formatByteSize(bytes: number): string {
  if (!Number.isFinite(bytes) || bytes < 0) return "";
  if (bytes < 1024) return `${Math.round(bytes)} B`;
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`;
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`;
}

function formatClock(seconds: number): string {
  if (!Number.isFinite(seconds) || seconds < 0) return "00:00";
  const total = Math.floor(seconds);
  const hours = Math.floor(total / 3600);
  const minutes = Math.floor((total % 3600) / 60);
  const remaining = total % 60;
  return hours > 0
    ? `${hours}:${String(minutes).padStart(2, "0")}:${String(remaining).padStart(2, "0")}`
    : `${String(minutes).padStart(2, "0")}:${String(remaining).padStart(2, "0")}`;
}

function resumeCandidate(channelId: string): number {
  const seconds = watchProgress[channelId];
  return typeof seconds === "number" && seconds > 30 ? seconds : 0;
}

async function readBoundedPlaylist(response: Response): Promise<string> {
  const contentLength = Number(response.headers.get("content-length"));
  if (Number.isFinite(contentLength) && contentLength > MAX_PLAYLIST_BYTES) {
    throw new Error(uiText(uiLanguage, "playlistTooLarge"));
  }
  if (Number.isFinite(contentLength) && contentLength > 0) {
    setLoadingProgress(0, contentLength, 0);
  }

  if (!response.body || typeof response.body.getReader !== "function" || typeof TextDecoder === "undefined") {
    const text = await response.text();
    if (new Blob([text]).size > MAX_PLAYLIST_BYTES) {
      throw new Error(uiText(uiLanguage, "playlistTooLarge"));
    }
    setLoadingProgress(100, contentLength > 0 ? contentLength : new Blob([text]).size, new Blob([text]).size);
    return text;
  }

  const reader = response.body.getReader();
  const decoder = new TextDecoder();
  const chunks: string[] = [];
  let receivedBytes = 0;
  try {
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      receivedBytes += value.byteLength;
      if (receivedBytes > MAX_PLAYLIST_BYTES) {
        await reader.cancel();
        throw new Error(uiText(uiLanguage, "playlistTooLarge"));
      }
      const percent = Number.isFinite(contentLength) && contentLength > 0
        ? Math.min(99, Math.round((receivedBytes / contentLength) * 100))
        : null;
      setLoadingProgress(percent, contentLength > 0 ? contentLength : null, receivedBytes);
      chunks.push(decoder.decode(value, { stream: true }));
    }
    chunks.push(decoder.decode());
    setLoadingProgress(100, contentLength > 0 ? contentLength : receivedBytes, receivedBytes);
    return chunks.join("");
  } catch (error) {
    await reader.cancel().catch(() => undefined);
    throw error;
  }
}

async function downloadPlaylist(url: string): Promise<string> {
  const controller = typeof AbortController === "undefined" ? null : new AbortController();
  const timeout = controller
    ? window.setTimeout(() => controller.abort(), PLAYLIST_DOWNLOAD_TIMEOUT_MS)
    : null;
  try {
    const response = await fetch(url, controller ? { signal: controller.signal } : undefined);
    if (!response.ok) throw new Error(uiText(uiLanguage, "playlistHttpFailed", { status: response.status }));
    return await readBoundedPlaylist(response);
  } catch (error) {
    if (controller?.signal.aborted) {
      throw new Error(uiText(uiLanguage, "playlistTimedOut"));
    }
    throw error;
  } finally {
    if (timeout !== null) window.clearTimeout(timeout);
  }
}

interface XtreamLiveCategory {
  category_id: number | string;
  category_name: string;
}

interface XtreamLiveStream {
  stream_id: number | string;
  name: string;
  stream_icon?: string | null;
  category_name?: string | null;
  category_id?: number | string | null;
  epg_channel_id?: string | null;
  container_extension?: string | null;
}

interface XtreamVodStream {
  stream_id: number | string;
  name: string;
  stream_icon?: string | null;
  category_id?: number | string | null;
  container_extension?: string | null;
}

interface XtreamSeriesRow {
  series_id: number | string;
  name: string;
  cover?: string | null;
  category_id?: number | string | null;
}

const element = <T extends HTMLElement>(id: string): T => {
  const found = document.getElementById(id);
  if (!found) throw new Error(`Missing app element: ${id}`);
  return found as T;
};

const sourceForm = element<HTMLFormElement>("source-form");
const savedSourceSelect = element<HTMLSelectElement>("saved-source-select");
const sourceNameInput = element<HTMLInputElement>("source-name");
const forgetSavedSourceButton = element<HTMLButtonElement>("forget-saved-source");
const sourceMode = element<HTMLSelectElement>("source-mode");
const m3uFields = element<HTMLDivElement>("m3u-fields");
const xtreamFields = element<HTMLDivElement>("xtream-fields");
const playlistUrlInput = element<HTMLInputElement>("playlist-url");
const serverInput = element<HTMLInputElement>("server-url");
const usernameInput = element<HTMLInputElement>("username");
const passwordInput = element<HTMLInputElement>("password");
const xmltvUrlInput = element<HTMLInputElement>("xmltv-url");
const connectButton = element<HTMLButtonElement>("connect-button");
const formError = element<HTMLDivElement>("form-error");
const forgetWindowsCredentialsButton = element<HTMLButtonElement>("forget-windows-credentials");
const setupPanel = element<HTMLElement>("setup-panel");
const emptySetupPanel = element<HTMLElement>("empty-setup-panel");
const homePanel = element<HTMLElement>("home-panel");
const cataloguePanel = element<HTMLElement>("catalogue-panel");
const homeSourceName = element<HTMLElement>("home-source-name");
const categoryRail = element<HTMLElement>("category-rail");
const backHomeButton = element<HTMLButtonElement>("back-home");
const appRoot = element<HTMLElement>("app");
const previewArt = element<HTMLElement>("preview-art");
const previewTitle = element<HTMLElement>("preview-title");
const previewGroup = element<HTMLElement>("preview-group");
const previewNow = element<HTMLElement>("preview-now");
const previewNext = element<HTMLElement>("preview-next");
const previewPlay = element<HTMLButtonElement>("preview-play");
let radiosOnly = false;
let catalogueSection: "live" | "movies" | "series" | "radios" = "live";
let previewChannel: PlaylistChannel | null = null;
const catalogueCount = element<HTMLParagraphElement>("catalogue-count");
const searchInput = element<HTMLInputElement>("search");
const categoryFilter = element<HTMLSelectElement>("category-filter");
const favoritesFilterButton = element<HTMLButtonElement>("favorites-filter");
const recentFilterButton = element<HTMLButtonElement>("recent-filter");
const continueFilterButton = element<HTMLButtonElement>("continue-filter");
const profileSelect = element<HTMLSelectElement>("profile-select");
const profileNameInput = element<HTMLInputElement>("profile-name");
const addProfileButton = element<HTMLButtonElement>("add-profile");
const renameProfileButton = element<HTMLButtonElement>("rename-profile");
const deleteProfileButton = element<HTMLButtonElement>("delete-profile");
const toggleKidsModeButton = element<HTMLButtonElement>("toggle-kids-mode");
const setKidsPinButton = element<HTMLButtonElement>("set-kids-pin");
const kidsPinInput = element<HTMLInputElement>("kids-pin");
const kidsPinSubmitButton = element<HTMLButtonElement>("kids-pin-submit");
let pendingKidsUnlockProfile: string | null = null;
let pendingKidsModeDisable = false;
let pendingKidsProfileDelete = false;
let changingExistingKidsPin = false;
let profiles: TvProfile[] = loadStoredProfiles();
persistProfiles();
const loadMoviesButton = element<HTMLButtonElement>("load-movies");
const loadSeriesButton = element<HTMLButtonElement>("load-series");
const seriesModal = element<HTMLDivElement>("series-modal");
const seriesTitle = element<HTMLHeadingElement>("series-title");
const seriesEpisodes = element<HTMLDivElement>("series-episodes");
const seriesError = element<HTMLParagraphElement>("series-error");
const closeSeriesButton = element<HTMLButtonElement>("close-series");
const channelGrid = element<HTMLDivElement>("channel-grid");
const catalogueError = element<HTMLDivElement>("catalogue-error");
const changeSourceButton = element<HTMLButtonElement>("change-source");
const playerModal = element<HTMLDivElement>("player-modal");
const playerTitle = element<HTMLHeadingElement>("player-title");
const videoPlayer = element<HTMLVideoElement>("video-player");
const closePlayerButton = element<HTMLButtonElement>("close-player");
const togglePlaybackButton = element<HTMLButtonElement>("toggle-playback");
const seekBackButton = element<HTMLButtonElement>("seek-back");
const seekForwardButton = element<HTMLButtonElement>("seek-forward");
const playerError = element<HTMLParagraphElement>("player-error");
const playerStatus = element<HTMLParagraphElement>("player-status");
const avPlaySurface = element<HTMLElement>("av-player");
const audioTrackSelect = element<HTMLSelectElement>("audio-track");
const subtitleTrackSelect = element<HTMLSelectElement>("subtitle-track");
const aspectRatioSelect = element<HTMLSelectElement>("aspect-ratio");
const playbackSpeedSelect = element<HTMLSelectElement>("playback-speed");
const previousChannelButton = element<HTMLButtonElement>("previous-channel");
const nextChannelButton = element<HTMLButtonElement>("next-channel");
const restartPlaybackButton = element<HTMLButtonElement>("restart-playback");
const playerProgramme = element<HTMLParagraphElement>("player-programme");
const testConnectionButton = element<HTMLButtonElement>("test-connection");
const renameSavedSourceButton = element<HTMLButtonElement>("rename-saved-source");
const refreshCatalogueButton = element<HTMLButtonElement>("refresh-catalogue");
const refreshGuideButton = element<HTMLButtonElement>("refresh-guide");
const openGuideButton = element<HTMLButtonElement>("open-guide");
const closeGuideButton = element<HTMLButtonElement>("close-guide");
const guidePanel = element<HTMLElement>("guide-panel");
const guideGrid = element<HTMLDivElement>("guide-grid");
const openSettingsButton = element<HTMLButtonElement>("open-settings");
const closeSettingsButton = element<HTMLButtonElement>("close-settings");
const settingsPanel = element<HTMLElement>("settings-panel");
const toggleAutoRefreshButton = element<HTMLButtonElement>("toggle-auto-refresh");
const searchHistorySelect = element<HTMLSelectElement>("search-history");
const exportSourcesButton = element<HTMLButtonElement>("export-sources");
const importSourcesButton = element<HTMLButtonElement>("import-sources");
const importSourcesFile = element<HTMLInputElement>("import-sources-file");
const sourceBackupText = element<HTMLTextAreaElement>("source-backup-text");
const uiLanguageSelect = element<HTMLSelectElement>("ui-language");
const helpCopy = element<HTMLParagraphElement>("help-copy");
const loadSubtitleFileButton = element<HTMLButtonElement>("load-subtitle-file");
const subtitleFileInput = element<HTMLInputElement>("subtitle-file");
let uiLanguage = normalizeUiLanguage(localStorage.getItem(UI_LANGUAGE_STORAGE_KEY));
const mediaEngine = createMediaEngine(videoPlayer, avPlaySurface, (message) => {
  playerError.textContent = message;
  playerStatus.textContent = "";
}, (status) => {
  playerStatus.textContent = status === "buffering"
    ? uiText(uiLanguage, "buffering")
    : status === "completed"
      ? uiText(uiLanguage, "playbackCompleted")
      : "";
});

let channels: PlaylistChannel[] = [];
let activeCredentials: XtreamCredentials | null = null;
let loading = false;
const loadingOverlay = document.getElementById("loading-overlay");
const loadingCopy = document.getElementById("loading-copy");
const loadingSection = document.getElementById("loading-section");
const loadingPercent = document.getElementById("loading-percent");
const loadingSize = document.getElementById("loading-size");
const loadingProgress = document.querySelector<HTMLElement>(".loading-progress");
const loadingProgressBar = document.getElementById("loading-progress-bar");
let loadingSectionName = "LIVE";
function currentLoadingSection(): string {
  if (radiosOnly || catalogueSection === "radios") return "RADIO";
  if (catalogueSection === "movies") return "MOVIES";
  if (catalogueSection === "series") return "SERIES";
  return "LIVE";
}
function setLoadingProgress(percent: number | null, totalBytes: number | null, receivedBytes: number): void {
  if (loadingPercent) {
    loadingPercent.textContent = percent == null ? "Working…" : `Reading ${percent}%`;
  }
  if (loadingSize) {
    if (receivedBytes > 0) {
      loadingSize.hidden = false;
      loadingSize.textContent = totalBytes && totalBytes > 0
        ? `${formatByteSize(receivedBytes)} / ${formatByteSize(totalBytes)}`
        : formatByteSize(receivedBytes);
    } else {
      loadingSize.hidden = true;
      loadingSize.textContent = "";
    }
  }
  if (loadingProgress && loadingProgressBar) {
    if (percent == null) {
      loadingProgress.classList.remove("determinate");
      loadingProgressBar.style.width = "";
    } else {
      loadingProgress.classList.add("determinate");
      loadingProgressBar.style.width = `${Math.max(0, Math.min(100, percent))}%`;
    }
  }
}
function setLoadingOverlay(active: boolean, copy = "Downloading the list …", section = currentLoadingSection()): void {
  loading = active;
  loadingSectionName = section;
  if (loadingOverlay) loadingOverlay.hidden = !active;
  if (loadingCopy) loadingCopy.textContent = copy;
  if (loadingSection) loadingSection.textContent = section;
  if (active) setLoadingProgress(null, null, 0);
  refreshDeviceChrome();
}
document.getElementById("loading-cancel")?.addEventListener("click", () => setLoadingOverlay(false));
let activeSourceScope = "";
let activeProfileId = readActiveProfile();
let favoriteIds = new Set<string>();
let recentIds: string[] = [];
let favoritesOnly = false;
let recentlyWatchedOnly = false;
let continueWatchingOnly = false;
let watchProgress: Record<string, number> = {};
let activePlayingChannelId = "";
let progressTimer: number | null = null;
let playbackGeneration = 0;
let playbackRetryAttempt = 0;
let activePlayingChannel: PlaylistChannel | null = null;
let savedSources: SavedSourceRecord[] = loadSavedSources();
let epgNowNext = new Map<string, XmltvNowNext>();
let epgSchedule = new Map<string, XmltvProgramme[]>();
let epgRequestGeneration = 0;
let searchHistory: string[] = loadSearchHistory();
let autoRefreshEnabled = localStorage.getItem("drift:auto-refresh") === "on";
let autoRefreshTimer: number | null = null;

sourceMode.addEventListener("change", () => {
  const isXtream = sourceMode.value === "xtream";
  m3uFields.hidden = isXtream;
  xtreamFields.hidden = !isXtream;
  formError.textContent = "";
});

sourceForm.addEventListener("submit", (event) => {
  event.preventDefault();
  void connectSource();
});

forgetWindowsCredentialsButton.hidden = !window.chrome?.webview;
forgetWindowsCredentialsButton.addEventListener("click", () => {
  void (async () => {
    forgetWindowsCredentialsButton.disabled = true;
    formError.textContent = "";
    try {
      const keys = new Set<string>();
      const raw = localStorage.getItem("drift:windows:last-xtream-source");
      if (raw) {
        const saved = JSON.parse(raw) as { accountKey?: string };
        if (saved.accountKey) keys.add(saved.accountKey);
      }
      for (const source of savedSources) {
        if (source.accountKey) keys.add(source.accountKey);
      }
      for (const accountKey of keys) {
        await requestWindowsCredential("delete", { accountKey });
      }
      savedSources = savedSources.map((source) => ({ ...source, accountKey: undefined }));
      persistSavedSources();
      localStorage.removeItem("drift:windows:last-xtream-source");
      passwordInput.value = "";
      usernameInput.value = "";
      serverInput.value = "";
      formError.textContent = uiText(uiLanguage, "windowsCredsRemoved");
    } catch {
      formError.textContent = uiText(uiLanguage, "windowsCredsRemoveFailed");
    } finally {
      forgetWindowsCredentialsButton.disabled = false;
    }
  })();
});

searchInput.addEventListener("input", renderCatalogue);
searchInput.addEventListener("change", rememberSearchQuery);
searchHistorySelect.addEventListener("change", () => {
  if (!searchHistorySelect.value) return;
  searchInput.value = searchHistorySelect.value;
  renderCatalogue();
});
categoryFilter.addEventListener("change", renderCatalogue);
favoritesFilterButton.addEventListener("click", () => {
  favoritesOnly = !favoritesOnly;
  favoritesFilterButton.textContent = favoritesOnly ? uiText(uiLanguage, "favouritesOn") : uiText(uiLanguage, "favouritesOff");
  favoritesFilterButton.setAttribute("aria-pressed", String(favoritesOnly));
  renderCatalogue();
});
recentFilterButton.addEventListener("click", () => {
  recentlyWatchedOnly = !recentlyWatchedOnly;
  if (recentlyWatchedOnly) { favoritesOnly = false; continueWatchingOnly = false; }
  recentFilterButton.textContent = recentlyWatchedOnly ? uiText(uiLanguage, "recentOn") : uiText(uiLanguage, "recentOff");
  recentFilterButton.setAttribute("aria-pressed", String(recentlyWatchedOnly));
  favoritesFilterButton.textContent = uiText(uiLanguage, "favouritesOff");
  favoritesFilterButton.setAttribute("aria-pressed", "false");
  continueFilterButton.textContent = uiText(uiLanguage, "continueOff");
  continueFilterButton.setAttribute("aria-pressed", "false");
  renderCatalogue();
});
continueFilterButton.addEventListener("click", () => {
  continueWatchingOnly = !continueWatchingOnly;
  if (continueWatchingOnly) { favoritesOnly = false; recentlyWatchedOnly = false; }
  continueFilterButton.textContent = continueWatchingOnly ? uiText(uiLanguage, "continueOn") : uiText(uiLanguage, "continueOff");
  continueFilterButton.setAttribute("aria-pressed", String(continueWatchingOnly));
  favoritesFilterButton.textContent = uiText(uiLanguage, "favouritesOff");
  favoritesFilterButton.setAttribute("aria-pressed", "false");
  recentFilterButton.textContent = uiText(uiLanguage, "recentOff");
  recentFilterButton.setAttribute("aria-pressed", "false");
  renderCatalogue();
});
profileSelect.addEventListener("change", () => {
  const nextProfile = profileSelect.value;
  if (!profiles.some((profile) => profile.id === nextProfile) || nextProfile === activeProfileId) {
    profileSelect.value = activeProfileId;
    return;
  }
  if (isActiveKidsProfile() && !isKidsProfile(profiles, nextProfile)) {
    profileSelect.value = activeProfileId;
    requestKidsUnlock(nextProfile);
    return;
  }
  applyProfile(nextProfile);
});
addProfileButton.addEventListener("click", () => addProfile());
renameProfileButton.addEventListener("click", () => renameActiveProfile());
deleteProfileButton.addEventListener("click", () => deleteActiveProfile());
toggleKidsModeButton.addEventListener("click", () => toggleActiveKidsMode());
setKidsPinButton.addEventListener("click", () => {
  kidsPinInput.hidden = false;
  kidsPinSubmitButton.hidden = false;
  kidsPinSubmitButton.textContent = uiText(uiLanguage, "saveKidsPin");
  pendingKidsUnlockProfile = null;
  kidsPinInput.value = "";
  kidsPinInput.focus();
});
kidsPinSubmitButton.addEventListener("click", () => void submitKidsPin());
renderProfileControls();
loadMoviesButton.addEventListener("click", () => void loadXtreamMovies());
loadSeriesButton.addEventListener("click", () => void loadXtreamSeries());
closeSeriesButton.addEventListener("click", () => { seriesModal.hidden = true; });
const choosePlaylistPanel = document.getElementById("choose-playlist-panel");
const infoModal = document.getElementById("info-modal");
const languageModal = element<HTMLElement>("language-modal");
const exitModal = element<HTMLElement>("exit-modal");
let searchWithinCategory = localStorage.getItem("drift:search-within-category") !== "off";

function drawDeviceQr(canvasId: string, value: string): void {
  const canvas = document.getElementById(canvasId) as HTMLCanvasElement | null;
  if (!canvas || !value) return;
  const matrix = createQrMatrix(value);
  const quietZone = 4;
  const size = matrix.length + quietZone * 2;
  canvas.width = size;
  canvas.height = size;
  const context = canvas.getContext("2d");
  if (!context) return;
  context.fillStyle = "#ffffff";
  context.fillRect(0, 0, size, size);
  context.fillStyle = "#000000";
  matrix.forEach((line, row) => line.forEach((dark, column) => {
    if (dark) context.fillRect(column + quietZone, row + quietZone, 1, 1);
  }));
}

let displayedMacAddress = "";
let displayedMacSource: "platform" | "app" | "" = "";

function identityFooter(id: string, version: string): string {
  const mac = displayedMacAddress || "Resolving…";
  return `Device ID ${id}  ·  MAC ${mac}  ·  Version ${version}  ·  © DRIFT`;
}

async function refreshDisplayedMac(deviceId: string): Promise<void> {
  const resolved = await resolveDisplayMac(deviceId);
  displayedMacAddress = resolved.mac;
  displayedMacSource = resolved.source;
  refreshDeviceChrome();
}

async function refreshPlatformMacIfAvailable(): Promise<void> {
  const platformMac = await resolvePlatformMac();
  if (!platformMac) return;
  displayedMacAddress = platformMac;
  displayedMacSource = "platform";
  refreshDeviceChrome();
}

function refreshDeviceChrome(): void {
  const id = registeredDriftDeviceId;
  const emptyDevice = document.getElementById("empty-device-id");
  const emptyFooter = document.getElementById("empty-footer");
  const chooseFooter = document.getElementById("choose-footer");
  const homeDevice = document.getElementById("home-device");
  const infoDevice = document.getElementById("info-device-id");
  const infoMac = document.getElementById("info-mac");
  const settingsDevice = document.getElementById("settings-device-id");
  const settingsMac = document.getElementById("settings-mac");
  const settingsFooter = document.getElementById("settings-footer");
  const languageDevice = document.getElementById("language-device");
  const exitDevice = document.getElementById("exit-device");
  const loadingDevice = document.getElementById("loading-device");
  const premiumMac = document.getElementById("premium-mac");
  const timezone = document.getElementById("settings-timezone");
  const stamp = new Date().toLocaleString();
  const version = "0.1.0";
  const macLabel = displayedMacAddress
    ? `MAC ${displayedMacAddress}${displayedMacSource === "app" ? " (app)" : ""}`
    : "MAC Resolving…";
  if (timezone) {
    const offsetMinutes = -new Date().getTimezoneOffset();
    const sign = offsetMinutes >= 0 ? "+" : "-";
    const abs = Math.abs(offsetMinutes);
    timezone.textContent = `Auto · UTC${sign}${String(Math.floor(abs / 60)).padStart(2, "0")}:${String(abs % 60).padStart(2, "0")}`;
  }
  if (infoMac) infoMac.textContent = macLabel;
  if (settingsMac) settingsMac.textContent = macLabel;
  if (premiumMac) premiumMac.textContent = macLabel;
  if (id) {
    if (emptyDevice) emptyDevice.textContent = `Your Device ID: ${id}  ·  ${macLabel}`;
    if (emptyFooter) emptyFooter.textContent = `Your Device ID: ${id}  ·  ${macLabel}  |  Date: ${stamp}`;
    if (chooseFooter) chooseFooter.textContent = `Your Device ID: ${id}  ·  ${macLabel}  |  Date: ${stamp}`;
    if (homeDevice) homeDevice.textContent = identityFooter(id, version);
    if (infoDevice) infoDevice.textContent = id;
    if (settingsDevice) settingsDevice.textContent = `Device ID ${id}`;
    const footer = identityFooter(id, version);
    if (settingsFooter) settingsFooter.textContent = footer;
    if (languageDevice) languageDevice.textContent = footer;
    if (exitDevice) exitDevice.textContent = footer;
    if (loadingDevice) loadingDevice.textContent = footer;
    drawDeviceQr("empty-qr", id);
    drawDeviceQr("info-qr", id);
    drawDeviceQr("settings-playlist-qr", id);
  } else {
    const pending = `Device ID  ·  ${macLabel}  ·  Version ${version}  ·  © DRIFT`;
    if (homeDevice) homeDevice.textContent = pending;
    if (emptyFooter) emptyFooter.textContent = pending;
    if (chooseFooter) chooseFooter.textContent = pending;
    if (settingsFooter) settingsFooter.textContent = pending;
    if (languageDevice) languageDevice.textContent = pending;
    if (exitDevice) exitDevice.textContent = pending;
    if (loadingDevice) loadingDevice.textContent = pending;
  }
}

function refreshHomeLocalBadges(): void {
  const live = channels.some((channel) => channel.type === "TV");
  const movies = channels.some((channel) => channel.type === "MOVIE");
  const series = channels.some((channel) => channel.type === "SERIES");
  const radios = channels.some((channel) => `${channel.name} ${channel.groupTitle ?? ""}`.toLowerCase().includes("radio"));
  const setBadge = (id: string, visible: boolean) => {
    const badge = document.getElementById(id);
    if (badge) badge.hidden = !visible;
  };
  setBadge("home-local-live", live);
  setBadge("home-local-movies", movies);
  setBadge("home-local-series", series);
  setBadge("home-local-radio", radios);
}

function showChoosePlaylistPanel(): void {
  emptySetupPanel.hidden = true;
  setupPanel.hidden = true;
  cataloguePanel.hidden = true;
  homePanel.hidden = true;
  if (choosePlaylistPanel) choosePlaylistPanel.hidden = false;
  appRoot.classList.add("home-mode");
  const circles = document.getElementById("playlist-circles");
  if (circles) {
    circles.replaceChildren();
    for (const source of savedSources) {
      const button = document.createElement("button");
      button.type = "button";
      button.textContent = source.name;
      button.addEventListener("click", () => {
        savedSourceSelect.value = source.id;
        void applySavedSourceSelection().then(() => connectSource());
      });
      circles.append(button);
    }
  }
  refreshDeviceChrome();
}

function showHomePanel(): void {
  emptySetupPanel.hidden = true;
  setupPanel.hidden = true;
  cataloguePanel.hidden = true;
  if (choosePlaylistPanel) choosePlaylistPanel.hidden = true;
  homePanel.hidden = false;
  appRoot.classList.add("home-mode");
  homeSourceName.textContent = sourceNameInput.value.trim() || "DRIFT";
  refreshHomeLocalBadges();
  refreshDeviceChrome();
}

function startPreviewPlayback(channel: PlaylistChannel): void {
  const video = document.getElementById("preview-video") as HTMLVideoElement | null;
  if (!video || !channel.streamUrl) return;
  void ensurePlaybackEntitlement().then((allowed) => {
    if (!allowed) return;
    startPreviewPlaybackNow(channel);
  });
}

function startPreviewPlaybackNow(channel: PlaylistChannel): void {
  const video = document.getElementById("preview-video") as HTMLVideoElement | null;
  if (!video || !channel.streamUrl) return;
  previewArt.hidden = true;
  video.hidden = false;
  if (video.src !== channel.streamUrl) {
    video.src = channel.streamUrl;
  }
  void video.play().catch(() => undefined);
  const playing = document.getElementById("preview-playing");
  if (playing) playing.hidden = false;
}

function updatePreview(channel: PlaylistChannel | null): void {
  previewChannel = channel;
  const previewVideo = document.getElementById("preview-video") as HTMLVideoElement | null;
  const playing = document.getElementById("preview-playing");
  const previewNumber = document.getElementById("preview-number");
  if (!channel) {
    previewArt.hidden = false;
    previewArt.style.backgroundImage = "";
    previewArt.textContent = "DRIFT";
    previewTitle.textContent = "Select a channel";
    previewGroup.textContent = "";
    previewNow.hidden = true;
    previewNext.textContent = "";
    previewPlay.disabled = true;
    if (playing) playing.hidden = true;
    if (previewNumber) previewNumber.hidden = true;
    if (previewVideo) {
      previewVideo.pause();
      previewVideo.hidden = true;
    }
    return;
  }
  previewPlay.disabled = false;
  previewTitle.textContent = channel.name;
  previewGroup.textContent = channel.groupTitle || uiText(uiLanguage, "uncategorised");
  if (previewNumber) {
    const visibleIndex = [...channelGrid.querySelectorAll(".channel-card")].findIndex((card) => card.classList.contains("active"));
    previewNumber.hidden = false;
    previewNumber.textContent = String(Math.max(visibleIndex, 0) + 1);
  }
  if (playing) playing.hidden = previewVideo?.hidden !== false;
  if (channel.logoUrl) {
    previewArt.textContent = "";
    previewArt.style.backgroundImage = `url("${channel.logoUrl}")`;
  } else {
    previewArt.style.backgroundImage = "";
    previewArt.textContent = channel.name.slice(0, 1).toUpperCase();
  }
  const schedule = channel.epgChannelId ? epgNowNext.get(channel.epgChannelId) : undefined;
  if (schedule?.now) {
    previewNow.hidden = false;
    const start = schedule.now.start ? new Date(schedule.now.start).toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" }) : "";
    previewNow.textContent = start ? `${start}  ${schedule.now.title}` : schedule.now.title;
  } else {
    previewNow.hidden = true;
    previewNow.textContent = "";
  }
  previewNext.textContent = schedule?.next
    ? `${schedule.next.start ? new Date(schedule.next.start).toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" }) + "  " : ""}${uiText(uiLanguage, "nextPrefix", { title: schedule.next.title })}`
    : "";
}

function languageLabel(code: string): string {
  return code === "el" ? "Ελληνικά · EL" : code === "es" ? "Español · ES" : code === "fr" ? "Français · FR" : code === "de" ? "Deutsch · DE" : "English · EN";
}

function refreshLanguageChrome(): void {
  const homeLanguage = document.getElementById("home-language");
  const settingsLanguage = document.getElementById("settings-language");
  const label = languageLabel(uiLanguage);
  if (homeLanguage) homeLanguage.textContent = `Language (${uiLanguage.toUpperCase()})`;
  if (settingsLanguage) settingsLanguage.textContent = label;
  document.querySelectorAll<HTMLButtonElement>(".language-choice").forEach((button) => {
    button.classList.toggle("active", button.dataset.language === uiLanguage);
  });
}

function maybePlayLastChannel(): void {
  if (localStorage.getItem("drift:play-last-channel") !== "on") return;
  const lastId = recentIds[0];
  const channel = channels.find((item) => item.id === lastId && item.type === "TV");
  if (channel) void startPlayback(channel);
}

function requestAppExit(): void {
  const bridge = window.chrome?.webview;
  if (bridge?.postMessage) {
    bridge.postMessage(JSON.stringify({ requestId: "drift-exit", operation: "exit" }));
    return;
  }
  window.close();
}

function isRadioChannel(channel: PlaylistChannel): boolean {
  const haystack = `${channel.name} ${channel.groupTitle ?? ""}`.toLocaleLowerCase();
  return haystack.includes("radio") || haystack.includes("ραδι") || haystack.includes("radyo");
}

function matchesCatalogueSection(channel: PlaylistChannel): boolean {
  if (catalogueSection === "radios") return isRadioChannel(channel);
  if (catalogueSection === "movies") return channel.type === "MOVIE";
  if (catalogueSection === "series") return channel.type === "SERIES";
  return channel.type === "TV" && !isRadioChannel(channel);
}

function openHomeSection(section: "live" | "movies" | "series" | "radios"): void {
  catalogueSection = section;
  radiosOnly = section === "radios";
  homePanel.hidden = true;
  appRoot.classList.remove("home-mode");
  cataloguePanel.hidden = false;
  cataloguePanel.classList.toggle("live-tv-layout", section === "live" || section === "radios");
  if (section === "movies") {
    if (!loadMoviesButton.hidden) void loadXtreamMovies();
    else {
      cataloguePanel.querySelector("h1")!.textContent = uiText(uiLanguage, "movies");
      populateCategories();
      renderCatalogue();
    }
    return;
  }
  if (section === "series") {
    if (!loadSeriesButton.hidden) void loadXtreamSeries();
    else {
      cataloguePanel.querySelector("h1")!.textContent = uiText(uiLanguage, "series");
      populateCategories();
      renderCatalogue();
    }
    return;
  }
  cataloguePanel.querySelector("h1")!.textContent = uiText(uiLanguage, section === "radios" ? "radios" : "liveTv");
  populateCategories();
  renderCatalogue();
}

changeSourceButton.addEventListener("click", () => {
  epgRequestGeneration += 1;
  epgNowNext.clear();
  epgSchedule = new Map();
  stopPlayback();
  cataloguePanel.hidden = true;
  homePanel.hidden = true;
  appRoot.classList.remove("home-mode");
  guidePanel.hidden = true;
  settingsPanel.hidden = true;
  appRoot.classList.remove("settings-open");
  emptySetupPanel.hidden = true;
  setupPanel.hidden = false;
});
backHomeButton.addEventListener("click", () => showHomePanel());
element<HTMLButtonElement>("home-live").addEventListener("click", () => openHomeSection("live"));
element<HTMLButtonElement>("home-movies").addEventListener("click", () => openHomeSection("movies"));
element<HTMLButtonElement>("home-series").addEventListener("click", () => openHomeSection("series"));
element<HTMLButtonElement>("home-radios").addEventListener("click", () => openHomeSection("radios"));
element<HTMLButtonElement>("home-refresh").addEventListener("click", () => { void connectSource(); });
element<HTMLButtonElement>("home-change-source").addEventListener("click", () => changeSourceButton.click());
previewPlay.addEventListener("click", () => {
  if (!previewChannel) return;
  if (previewChannel.type === "SERIES") void openSeries(previewChannel);
  else if (previewChannel.type === "MOVIE") void openMovieDetails(previewChannel);
  else void startPlayback(previewChannel);
});
element<HTMLButtonElement>("preview-mini").addEventListener("click", () => {
  if (!previewChannel || previewChannel.type === "SERIES") return;
  startPreviewPlayback(previewChannel);
});
element<HTMLButtonElement>("preview-back").addEventListener("click", () => {
  const video = document.getElementById("preview-video") as HTMLVideoElement | null;
  if (video) {
    video.pause();
    video.hidden = true;
  }
  previewArt.hidden = false;
  showHomePanel();
});
closePlayerButton.addEventListener("click", stopPlayback);
function videoSizeLabel(): string {
  if (aspectRatioSelect.value === "fill") return "FILL";
  if (aspectRatioSelect.value === "auto") return "FULL SCREEN";
  return "FIT";
}
function showPlayerRailTip(action: string | undefined): void {
  const tip = document.getElementById("player-rail-tip");
  if (!tip) return;
  const labels: Record<string, string> = {
    return: "Return",
    channels: "Channels",
    favourite: "Favourites",
    size: "Video size",
    subtitles: "Subtitles",
    replay: "Replay",
  };
  if (!action || !labels[action]) {
    tip.hidden = true;
    return;
  }
  tip.hidden = false;
  tip.replaceChildren();
  tip.append(labels[action] ?? action);
  if (action === "size") {
    const value = document.createElement("strong");
    value.textContent = videoSizeLabel();
    tip.append(value);
  }
  document.querySelectorAll<HTMLButtonElement>("#player-rail [data-player-rail]").forEach((button) => {
    button.classList.toggle("active", button.dataset.playerRail === action);
  });
}
document.querySelectorAll<HTMLButtonElement>("#player-rail [data-player-rail]").forEach((button) => {
  button.addEventListener("focus", () => showPlayerRailTip(button.dataset.playerRail));
  button.addEventListener("mouseenter", () => showPlayerRailTip(button.dataset.playerRail));
  button.addEventListener("click", () => {
    const action = button.dataset.playerRail;
    if (action === "return" || action === "channels") stopPlayback();
    else if (action === "favourite") {
      const channel = activePlayingChannel ?? previewChannel;
      if (channel) toggleFavorite(channel);
    }
    else if (action === "size") {
      const aspect = element<HTMLSelectElement>("aspect-ratio");
      aspect.value = aspect.value === "fit" ? "fill" : aspect.value === "fill" ? "auto" : "fit";
      aspect.dispatchEvent(new Event("change"));
    } else if (action === "subtitles") element<HTMLSelectElement>("subtitle-track").focus();
    else if (action === "replay") restartPlaybackButton.click();
    showPlayerRailTip(action);
  });
});
togglePlaybackButton.addEventListener("click", () => void togglePlayback());
seekBackButton.addEventListener("click", () => seekPlayback(-10));
seekForwardButton.addEventListener("click", () => seekPlayback(10));
savedSourceSelect.addEventListener("change", () => { void applySavedSourceSelection(); });
forgetSavedSourceButton.addEventListener("click", () => { void forgetSelectedSavedSource(); });
renameSavedSourceButton.addEventListener("click", renameSelectedSavedSource);
testConnectionButton.addEventListener("click", () => { void testSourceConnection(); });
refreshCatalogueButton.addEventListener("click", () => { void connectSource(); });
refreshGuideButton.addEventListener("click", () => { void loadXmltvGuide(++epgRequestGeneration); });
openGuideButton.addEventListener("click", renderGuidePanel);
closeGuideButton.addEventListener("click", () => { guidePanel.hidden = true; });
function openSettingsPanel(): void {
  settingsPanel.hidden = false;
  appRoot.classList.add("settings-open");
}
function closeSettingsPanel(): void {
  settingsPanel.hidden = true;
  appRoot.classList.remove("settings-open");
}
openSettingsButton.addEventListener("click", openSettingsPanel);
closeSettingsButton.addEventListener("click", closeSettingsPanel);
element<HTMLButtonElement>("home-settings").addEventListener("click", openSettingsPanel);
element<HTMLButtonElement>("home-language").addEventListener("click", () => { languageModal.hidden = false; refreshLanguageChrome(); refreshDeviceChrome(); });
element<HTMLButtonElement>("home-info").addEventListener("click", () => {
  const infoName = document.getElementById("info-playlist-name");
  if (infoName) infoName.textContent = sourceNameInput.value.trim() || "DRIFT";
  if (infoModal) infoModal.hidden = false;
  refreshDeviceChrome();
});
element<HTMLButtonElement>("home-exit").addEventListener("click", () => { exitModal.hidden = false; refreshDeviceChrome(); });
element<HTMLButtonElement>("choose-refresh")?.addEventListener("click", () => { void connectSource(); });
element<HTMLButtonElement>("choose-language")?.addEventListener("click", () => { languageModal.hidden = false; });
element<HTMLButtonElement>("choose-info")?.addEventListener("click", () => { if (infoModal) infoModal.hidden = false; refreshDeviceChrome(); });
element<HTMLButtonElement>("choose-exit")?.addEventListener("click", () => { exitModal.hidden = false; });
element<HTMLButtonElement>("close-info")?.addEventListener("click", () => { if (infoModal) infoModal.hidden = true; });
element<HTMLInputElement>("search-within-category")?.addEventListener("change", (event) => {
  searchWithinCategory = (event.target as HTMLInputElement).checked;
  localStorage.setItem("drift:search-within-category", searchWithinCategory ? "on" : "off");
  renderCatalogue();
});
element<HTMLButtonElement>("settings-kids-pin")?.addEventListener("click", () => setKidsPinButton.click());
element<HTMLButtonElement>("settings-language")?.addEventListener("click", () => { languageModal.hidden = false; refreshLanguageChrome(); });
const playLastChannelToggle = document.getElementById("play-last-channel") as HTMLInputElement | null;
if (playLastChannelToggle) {
  playLastChannelToggle.checked = localStorage.getItem("drift:play-last-channel") === "on";
  playLastChannelToggle.addEventListener("change", () => {
    localStorage.setItem("drift:play-last-channel", playLastChannelToggle.checked ? "on" : "off");
  });
}
document.querySelectorAll<HTMLButtonElement>("#icon-rail [data-rail]").forEach((button) => {
  button.addEventListener("click", () => {
    const action = button.dataset.rail;
    if (action === "movies") openHomeSection("movies");
    else if (action === "series") openHomeSection("series");
    else if (action === "live") openHomeSection("live");
    else if (action === "guide") renderGuidePanel();
    else if (action === "favourites") favoritesFilterButton.click();
    else if (action === "lock") toggleKidsModeButton.click();
    else if (action === "search") searchInput.focus();
    else if (action === "reload") void connectSource();
    else if (action === "settings") openSettingsPanel();
    else if (action === "home") showHomePanel();
    else if (action === "language") languageModal.hidden = false;
    else if (action === "info") {
      if (infoModal) infoModal.hidden = false;
      refreshDeviceChrome();
    } else if (action === "power") exitModal.hidden = false;
  });
});
toggleAutoRefreshButton.addEventListener("click", toggleAutoRefresh);
exportSourcesButton.addEventListener("click", exportSavedSources);
importSourcesButton.addEventListener("click", () => {
  sourceBackupText.hidden = false;
  sourceBackupText.focus();
  importSourcesFile.click();
});
importSourcesFile.addEventListener("change", () => { void importSavedSourcesFromFile(); });
sourceBackupText.addEventListener("change", importSavedSourcesFromText);
uiLanguageSelect.value = uiLanguage;
uiLanguageSelect.addEventListener("change", () => {
  uiLanguage = normalizeUiLanguage(uiLanguageSelect.value);
  localStorage.setItem(UI_LANGUAGE_STORAGE_KEY, uiLanguage);
  applyUiLanguage();
});
loadSubtitleFileButton.addEventListener("click", () => subtitleFileInput.click());
subtitleFileInput.addEventListener("change", () => { void loadExternalSubtitleFile(); });
applyUiLanguage();
element<HTMLButtonElement>("empty-upload").addEventListener("click", () => {
  emptySetupPanel.hidden = true;
  setupPanel.hidden = false;
});
element<HTMLButtonElement>("empty-refresh").addEventListener("click", () => { void connectSource(); });
element<HTMLButtonElement>("empty-language").addEventListener("click", () => { languageModal.hidden = false; });
element<HTMLButtonElement>("empty-settings").addEventListener("click", () => { settingsPanel.hidden = false; });
element<HTMLButtonElement>("empty-exit").addEventListener("click", () => { exitModal.hidden = false; });
element<HTMLButtonElement>("close-language").addEventListener("click", () => { languageModal.hidden = true; });
document.querySelectorAll<HTMLButtonElement>(".language-choice").forEach((button) => {
  button.addEventListener("click", () => {
    uiLanguage = normalizeUiLanguage(button.dataset.language);
    localStorage.setItem(UI_LANGUAGE_STORAGE_KEY, uiLanguage);
    uiLanguageSelect.value = uiLanguage;
    applyUiLanguage();
    refreshLanguageChrome();
    languageModal.hidden = true;
  });
});
element<HTMLButtonElement>("stay-in-app").addEventListener("click", () => { exitModal.hidden = true; });
element<HTMLButtonElement>("confirm-exit").addEventListener("click", () => { requestAppExit(); });
previousChannelButton.addEventListener("click", () => { void stepLiveChannel(-1); });
nextChannelButton.addEventListener("click", () => { void stepLiveChannel(1); });
restartPlaybackButton.addEventListener("click", restartPlayback);
playbackSpeedSelect.addEventListener("change", () => {
  mediaEngine.setPlaybackRate(Number(playbackSpeedSelect.value) || 1);
});
renderSearchHistory();
syncAutoRefreshButton();
scheduleAutoRefresh();
renderSavedSources();
void restoreLastSavedSource();
void refreshPlatformMacIfAvailable();
void initializePremiumPanel();
audioTrackSelect.addEventListener("change", () => selectTrack("AUDIO", audioTrackSelect.value));
subtitleTrackSelect.addEventListener("change", () => selectTrack("TEXT", subtitleTrackSelect.value));
aspectRatioSelect.addEventListener("change", () => mediaEngine.setAspectRatio(aspectRatioSelect.value as "fit" | "fill" | "auto"));
videoPlayer.addEventListener("error", () => {
  if (playerModal.hidden || !activePlayingChannel) return;
  if (shouldRetryPlayback(new Error("network")) && canRetryPlayback(playbackRetryAttempt)) {
    const channel = activePlayingChannel;
    const generation = playbackGeneration;
    playbackRetryAttempt += 1;
    playerStatus.textContent = uiText(uiLanguage, "retryingPlaybackTv", { attempt: playbackRetryAttempt });
    window.setTimeout(() => {
      if (generation !== playbackGeneration || playerModal.hidden) return;
      void startPlaybackAttempt(channel, generation);
    }, playbackRetryDelayMs(playbackRetryAttempt));
    return;
  }
  playerError.textContent = uiText(uiLanguage, "unsupportedFormatTv");
});

async function connectSource(): Promise<void> {
  if (loading) return;
  setLoadingOverlay(true, sourceMode.value === "xtream" ? "Getting categories …" : "Downloading the list …", "LIVE");
  connectButton.disabled = true;
  connectButton.textContent = uiText(uiLanguage, "connecting");
  formError.textContent = "";
  channels = [];
  activeCredentials = null;
  epgNowNext = new Map();
  const guideGeneration = ++epgRequestGeneration;
  let sourceIdentity = "";

  try {
    cataloguePanel.querySelector("h1")!.textContent = uiText(uiLanguage, "liveTv");
    searchInput.placeholder = uiText(uiLanguage, "search");
    loadMoviesButton.hidden = true;
    loadSeriesButton.hidden = true;
    if (sourceMode.value === "xtream") {
      const credentials: XtreamCredentials = {
        host: serverInput.value.trim(),
        username: usernameInput.value.trim(),
        password: passwordInput.value,
      };
      if (!credentials.host || !credentials.username || !credentials.password) {
        throw new Error(uiText(uiLanguage, "needXtreamFields"));
      }

      sourceIdentity = `xtream|${credentials.host.toLocaleLowerCase()}|${credentials.username}`;
      const accountResponse = await fetchWithTimeout(buildXtreamAccountUrl(credentials));
      if (!accountResponse.ok) throw new Error(uiText(uiLanguage, "requestFailed", { operation: uiText(uiLanguage, "providerRequest"), status: accountResponse.status }));
      const accountError = xtreamAccountError(parseXtreamAccountStatus(await accountResponse.json()));
      if (accountError) throw new Error(accountError);
      setLoadingOverlay(true, "Downloading the list …", "LIVE");
      const [response, categoriesResponse] = await Promise.all([
        fetchWithTimeout(buildXtreamApiUrl(credentials, "get_live_streams")),
        fetchWithTimeout(buildXtreamApiUrl(credentials, "get_live_categories")),
      ]);
      if (!response.ok) throw new Error(uiText(uiLanguage, "requestFailed", { operation: uiText(uiLanguage, "providerRequest"), status: response.status }));
      setLoadingOverlay(true, "Reading the list …", "LIVE");
      const rows = await response.json() as XtreamLiveStream[];
      const categories = categoriesResponse.ok
        ? await categoriesResponse.json() as XtreamLiveCategory[]
        : [];
      const categoryNames = new Map(
        categories.map((category) => [String(category.category_id), category.category_name]),
      );
      setLoadingOverlay(true, "Organising the list…", "LIVE");
      channels = rows.map((row) => {
        const id = String(row.stream_id);
        const extension = row.container_extension?.trim() || "ts";
        return {
          id: `xt-live:${id}`,
          name: row.name || uiText(uiLanguage, "unnamedChannel", { id }),
          logoUrl: row.stream_icon || null,
          groupTitle: row.category_name || (row.category_id == null ? null : categoryNames.get(String(row.category_id))) || null,
          streamUrl: buildXtreamStreamUrl(credentials, "live", `${id}.${extension}`),
          epgChannelId: row.epg_channel_id || null,
          type: "TV" as const,
        };
      });
      activeCredentials = credentials;
      let accountKey: string | undefined;
      try {
        const existing = savedSources.find((source) => source.type === "xtream"
          && source.host?.toLocaleLowerCase() === credentials.host.toLocaleLowerCase()
          && source.username === credentials.username);
        const previous = JSON.parse(localStorage.getItem("drift:windows:last-xtream-source") || "null") as {
          host?: string; username?: string; accountKey?: string;
        } | null;
        const sameAccount = previous?.host?.toLocaleLowerCase() === credentials.host.toLocaleLowerCase()
          && previous.username === credentials.username && previous.accountKey;
        accountKey = existing?.accountKey || (sameAccount ? previous.accountKey : undefined) || crypto.randomUUID();
        if (window.chrome?.webview) {
          await requestWindowsCredential("save", { accountKey, username: credentials.username, password: credentials.password });
        } else if (tizenSecureStorageAvailable()) {
          await writeTizenSecret(`drift.xtream.${accountKey}`, JSON.stringify({
            username: credentials.username,
            password: credentials.password,
          }));
        } else {
          await writeEncryptedLocalSecret(localStorage, `drift.xtream.${accountKey}`, JSON.stringify({
            username: credentials.username,
            password: credentials.password,
          }));
        }
        localStorage.setItem("drift:windows:last-xtream-source", JSON.stringify({
          host: credentials.host, username: credentials.username, accountKey,
        }));
      } catch {
        catalogueError.textContent = uiText(uiLanguage, "xtreamPasswordSaveFailed");
      }
      rememberSavedSource({
        type: "xtream",
        host: credentials.host,
        username: credentials.username,
        accountKey,
      });
      loadMoviesButton.hidden = false;
      loadSeriesButton.hidden = false;
    } else {
      loadMoviesButton.hidden = true;
      loadSeriesButton.hidden = true;
      const url = playlistUrlInput.value.trim();
      if (!isHttpUrl(url)) throw new Error(uiText(uiLanguage, "invalidPlaylistUrl"));
      sourceIdentity = `m3u|${url}`;
      const playlistText = await downloadPlaylist(url);
      setLoadingOverlay(true, "Organising the list…", "LIVE");
      channels = parseM3u(playlistText);
      rememberSavedSource({ type: "m3u", playlistUrl: url });
    }

    if (channels.length === 0) throw new Error(uiText(uiLanguage, "noChannelsInSource"));
    activeSourceScope = stableJavaHashHex(sourceIdentity) + stableJavaHashHex([...sourceIdentity].reverse().join(""));
    loadProfileLibrary();
    favoritesOnly = false;
    recentlyWatchedOnly = false;
    continueWatchingOnly = false;
    favoritesFilterButton.textContent = uiText(uiLanguage, "favouritesOff");
    recentFilterButton.textContent = uiText(uiLanguage, "recentOff");
    favoritesFilterButton.setAttribute("aria-pressed", "false");
    recentFilterButton.setAttribute("aria-pressed", "false");
    continueFilterButton.textContent = uiText(uiLanguage, "continueOff");
    continueFilterButton.setAttribute("aria-pressed", "false");
    populateCategories();
    emptySetupPanel.hidden = true;
    setupPanel.hidden = true;
    cataloguePanel.hidden = true;
    homePanel.hidden = false;
    appRoot.classList.add("home-mode");
    homeSourceName.textContent = sourceNameInput.value.trim() || "DRIFT";
    radiosOnly = false;
    catalogueSection = "live";
    searchInput.value = "";
    categoryFilter.value = "";
    refreshHomeLocalBadges();
    refreshDeviceChrome();
    renderCatalogue();
    void loadXmltvGuide(guideGeneration);
    maybePlayLastChannel();
  } catch (error) {
    const message = error instanceof TypeError
      ? uiText(uiLanguage, "corsBlocked")
      : error instanceof Error ? error.message : uiText(uiLanguage, "sourceLoadFailed");
    formError.textContent = message;
  } finally {
    setLoadingOverlay(false);
    connectButton.disabled = false;
    connectButton.textContent = uiText(uiLanguage, "saveAndConnect");
  }
}

async function loadXmltvGuide(generation: number): Promise<void> {
  const url = xmltvUrlInput.value.trim();
  if (!url) return;
  if (!isHttpUrl(url)) {
    catalogueError.textContent = uiText(uiLanguage, "xmltvUrlInvalid");
    return;
  }

  try {
    const xml = await downloadPlaylist(url);
    const parsed = parseXmltvNowNext(xml);
    const schedule = parseXmltvSchedule(xml);
    if (generation !== epgRequestGeneration) return;
    epgNowNext = parsed;
    epgSchedule = schedule;
    if (parsed.size === 0) {
      catalogueError.textContent = uiText(uiLanguage, "guideNoProgrammes");
    }
    renderCatalogue();
  } catch (error) {
    if (generation !== epgRequestGeneration) return;
    catalogueError.textContent = error instanceof Error
      ? uiText(uiLanguage, "guideUnavailableDetail", { detail: error.message })
      : uiText(uiLanguage, "guideUnavailable");
  }
}

async function loadXtreamMovies(): Promise<void> {
  if (!activeCredentials || loading) return;
  catalogueSection = "movies";
  setLoadingOverlay(true, "Getting categories…", "MOVIES");
  loadMoviesButton.disabled = true;
  loadMoviesButton.textContent = uiText(uiLanguage, "loadingMovies");
  catalogueError.textContent = "";
  try {
    setLoadingOverlay(true, "Downloading the list …", "MOVIES");
    const [streamsResponse, categoriesResponse] = await Promise.all([
      fetchWithTimeout(buildXtreamApiUrl(activeCredentials, "get_vod_streams")),
      fetchWithTimeout(buildXtreamApiUrl(activeCredentials, "get_vod_categories")),
    ]);
    if (!streamsResponse.ok) throw new Error(uiText(uiLanguage, "requestFailed", { operation: uiText(uiLanguage, "movieRequest"), status: streamsResponse.status }));
    const rows = await streamsResponse.json() as XtreamVodStream[];
    const categories = categoriesResponse.ok
      ? await categoriesResponse.json() as XtreamLiveCategory[]
      : [];
    const categoryNames = new Map(
      categories.map((category) => [String(category.category_id), category.category_name]),
    );
    const movies: PlaylistChannel[] = rows.map((row) => {
      const id = String(row.stream_id);
      const extension = row.container_extension?.trim() || "mp4";
      return {
        id: `xt-movie:${id}`,
        name: row.name || uiText(uiLanguage, "unnamedMovie", { id }),
        logoUrl: row.stream_icon || null,
        groupTitle: row.category_id == null ? null : categoryNames.get(String(row.category_id)) || null,
        streamUrl: buildXtreamStreamUrl(activeCredentials!, "movie", `${id}.${extension}`),
        epgChannelId: null,
        type: "MOVIE" as const,
      };
    });
    if (movies.length === 0) throw new Error(uiText(uiLanguage, "noMovies"));
    setLoadingOverlay(true, "Organising the list…", "MOVIES");
    channels = movies;
    populateCategories();
    searchInput.value = "";
    categoryFilter.value = "";
    renderCatalogue();
    cataloguePanel.querySelector("h1")!.textContent = uiText(uiLanguage, "movies");
    searchInput.placeholder = uiText(uiLanguage, "search");
  } catch (error) {
    catalogueError.textContent = error instanceof Error ? error.message : uiText(uiLanguage, "catalogueLoadFailed");
  } finally {
    setLoadingOverlay(false);
    loadMoviesButton.disabled = false;
    loadMoviesButton.textContent = uiText(uiLanguage, "loadMovies");
  }
}

async function loadXtreamSeries(): Promise<void> {
  if (!activeCredentials || loading) return;
  catalogueSection = "series";
  setLoadingOverlay(true, "Getting categories…", "SERIES");
  loadSeriesButton.disabled = true;
  loadSeriesButton.textContent = uiText(uiLanguage, "loadingSeries");
  catalogueError.textContent = "";
  try {
    setLoadingOverlay(true, "Downloading the list …", "SERIES");
    const [streamsResponse, categoriesResponse] = await Promise.all([
      fetchWithTimeout(buildXtreamApiUrl(activeCredentials, "get_series")),
      fetchWithTimeout(buildXtreamApiUrl(activeCredentials, "get_series_categories")),
    ]);
    if (!streamsResponse.ok) throw new Error(uiText(uiLanguage, "requestFailed", { operation: uiText(uiLanguage, "seriesRequest"), status: streamsResponse.status }));
    const rows = await streamsResponse.json() as XtreamSeriesRow[];
    const categories = categoriesResponse.ok
      ? await categoriesResponse.json() as XtreamLiveCategory[]
      : [];
    const categoryNames = new Map(
      categories.map((category) => [String(category.category_id), category.category_name]),
    );
    const series: PlaylistChannel[] = rows.map((row) => {
      const id = String(row.series_id);
      return {
        id: `xt-series:${id}`,
        name: row.name || uiText(uiLanguage, "unnamedSeries", { id }),
        logoUrl: row.cover || null,
        groupTitle: row.category_id == null ? null : categoryNames.get(String(row.category_id)) || null,
        streamUrl: "",
        epgChannelId: null,
        type: "SERIES" as const,
      };
    });
    if (series.length === 0) throw new Error(uiText(uiLanguage, "noSeries"));
    setLoadingOverlay(true, "Organising the list…", "SERIES");
    channels = series;
    populateCategories();
    searchInput.value = "";
    categoryFilter.value = "";
    renderCatalogue();
    cataloguePanel.querySelector("h1")!.textContent = uiText(uiLanguage, "series");
    searchInput.placeholder = uiText(uiLanguage, "search");
  } catch (error) {
    catalogueError.textContent = error instanceof Error ? error.message : uiText(uiLanguage, "catalogueLoadFailed");
  } finally {
    setLoadingOverlay(false);
    loadSeriesButton.disabled = false;
    loadSeriesButton.textContent = uiText(uiLanguage, "loadSeries");
  }
}

async function openSeries(series: PlaylistChannel): Promise<void> {
  if (!activeCredentials) {
    if (series.streamUrl) {
      void startPlayback({ ...series, type: "MOVIE" });
      return;
    }
    seriesError.textContent = uiText(uiLanguage, "episodesLoadFailed");
    seriesModal.hidden = false;
    return;
  }
  if (isActiveKidsProfile() && isAdultContent(series.name, series.groupTitle)) {
    seriesError.textContent = uiText(uiLanguage, "seriesKidsHidden");
    seriesModal.hidden = false;
    return;
  }
  seriesTitle.textContent = series.name;
  seriesEpisodes.replaceChildren();
  seriesError.textContent = "";
  const seriesPoster = document.getElementById("series-poster");
  const seriesMeta = document.getElementById("series-meta");
  if (seriesPoster) {
    seriesPoster.replaceChildren();
    if (series.logoUrl) {
      seriesPoster.style.backgroundImage = `url("${series.logoUrl}")`;
      seriesPoster.textContent = "";
    } else {
      seriesPoster.style.backgroundImage = "";
      seriesPoster.textContent = series.name.slice(0, 1).toUpperCase();
    }
  }
  if (seriesMeta) seriesMeta.textContent = series.groupTitle || uiText(uiLanguage, "uncategorised");
  seriesModal.hidden = false;
  try {
    const response = await fetchWithTimeout(buildXtreamApiUrl(activeCredentials, "get_series_info", {
      series_id: series.id.replace("xt-series:", ""),
    }));
    if (!response.ok) throw new Error(uiText(uiLanguage, "requestFailed", { operation: uiText(uiLanguage, "episodeRequest"), status: response.status }));
    const payload: unknown = await response.json();
    const seriesInfo = parseXtreamVodInfo(payload);
    if (seriesMeta && seriesInfo.plot) seriesMeta.textContent = [series.groupTitle, seriesInfo.genre].filter(Boolean).join(" · ");
    if (seriesPoster && seriesInfo.coverUrl) {
      seriesPoster.style.backgroundImage = `url("${seriesInfo.coverUrl}")`;
      seriesPoster.textContent = "";
    }
    const episodes = filterAdultContent(
      parseXtreamSeriesEpisodes(payload),
      isActiveKidsProfile(),
      (episode) => episode.title,
      () => series.name,
    );
    if (episodes.length === 0) {
      throw new Error(isActiveKidsProfile()
        ? uiText(uiLanguage, "noKidsEpisodes")
        : uiText(uiLanguage, "noEpisodes"));
    }
    let renderedSeason: string | null = null;
    for (const episode of episodes) {
      if (episode.season !== renderedSeason) {
        renderedSeason = episode.season;
        const heading = document.createElement("div");
        heading.className = "series-season-heading";
        heading.textContent = uiText(uiLanguage, "seasonLabel", { season: episode.season });
        seriesEpisodes.append(heading);
      }
      const episodeId = episode.id;
      const extension = episode.containerExtension;
      const card = document.createElement("article");
      card.className = "channel-card";
      const details = document.createElement("div");
      details.className = "channel-details";
      const name = document.createElement("h3");
      name.textContent = episode.title;
      const subtitle = document.createElement("p");
      subtitle.textContent = uiText(uiLanguage, "seasonEpisode", { season: episode.season, episode: episode.episodeNumber || "—" });
      details.append(name, subtitle);
      const episodeChannel: PlaylistChannel = {
        id: `xt-episode:${episodeId}`,
        name: name.textContent || uiText(uiLanguage, "episodeFallback"),
        logoUrl: series.logoUrl,
        groupTitle: series.name,
        streamUrl: buildXtreamStreamUrl(activeCredentials!, "series", `${episodeId}.${extension}`),
        epgChannelId: null,
        type: "MOVIE",
      };
      if (resumeCandidate(episodeChannel.id) > 0 || (watchProgress[episodeChannel.id] ?? 0) > 0) {
        const watched = document.createElement("span");
        watched.className = "series-episode-watched";
        watched.textContent = "✓";
        name.append(watched);
      }
      const play = document.createElement("button");
      play.className = "play-button";
      play.type = "button";
      play.textContent = uiText(uiLanguage, "play");
      play.addEventListener("click", () => {
        seriesModal.hidden = true;
        openContinueOrPlay(episodeChannel);
      });
      card.append(details, play);
      seriesEpisodes.append(card);
    }
    if (seriesEpisodes.childElementCount === 0) throw new Error(uiText(uiLanguage, "noEpisodeIds"));
  } catch (error) {
    seriesError.textContent = error instanceof Error ? error.message : uiText(uiLanguage, "episodesLoadFailed");
  }
}

let detailsChannel: PlaylistChannel | null = null;
let detailsTrailerUrl: string | null = null;
let continueChannel: PlaylistChannel | null = null;

function setPosterArt(target: HTMLElement | null, url: string | null | undefined, fallback: string): void {
  if (!target) return;
  target.replaceChildren();
  if (url) {
    target.style.backgroundImage = `url("${url}")`;
    target.textContent = "";
  } else {
    target.style.backgroundImage = "";
    target.textContent = fallback.slice(0, 1).toUpperCase();
  }
}

async function openMovieDetails(channel: PlaylistChannel): Promise<void> {
  detailsChannel = channel;
  detailsTrailerUrl = null;
  const modal = document.getElementById("details-modal");
  const title = document.getElementById("details-title");
  const meta = document.getElementById("details-meta");
  const plot = document.getElementById("details-plot");
  const progress = document.getElementById("details-progress");
  const continueButton = document.getElementById("details-continue") as HTMLButtonElement | null;
  const trailerButton = document.getElementById("details-trailer") as HTMLButtonElement | null;
  const favouriteButton = document.getElementById("details-favourite");
  if (!modal || !title || !meta || !plot || !progress || !continueButton || !trailerButton || !favouriteButton) {
    void startPlayback(channel);
    return;
  }
  title.textContent = channel.name;
  meta.textContent = channel.groupTitle || uiText(uiLanguage, "uncategorised");
  plot.textContent = "";
  setPosterArt(document.getElementById("details-poster"), channel.logoUrl, channel.name);
  const resumeSeconds = resumeCandidate(channel.id);
  continueButton.hidden = resumeSeconds <= 0;
  progress.hidden = resumeSeconds <= 0;
  progress.textContent = resumeSeconds > 0 ? `Watched ${formatClock(resumeSeconds)}` : "";
  trailerButton.hidden = true;
  favouriteButton.textContent = favoriteIds.has(channel.id) ? "Remove favourite" : "Favourite";
  modal.hidden = false;
  continueButton.focus();

  if (!activeCredentials || !channel.id.startsWith("xt-movie:")) return;
  try {
    const response = await fetchWithTimeout(buildXtreamApiUrl(activeCredentials, "get_vod_info", {
      vod_id: channel.id.replace("xt-movie:", ""),
    }));
    if (!response.ok) return;
    const info = parseXtreamVodInfo(await response.json());
    if (detailsChannel?.id !== channel.id) return;
    const bits = [channel.groupTitle, info.genre, info.duration, info.rating ? `Rating ${info.rating}` : null].filter(Boolean);
    meta.textContent = bits.join(" · ") || uiText(uiLanguage, "uncategorised");
    plot.textContent = info.plot ?? "";
    if (info.coverUrl) setPosterArt(document.getElementById("details-poster"), info.coverUrl, channel.name);
    detailsTrailerUrl = info.trailerUrl;
    trailerButton.hidden = !detailsTrailerUrl;
  } catch {
    // Details still work from catalogue metadata when the provider info call fails.
  }
}

function openContinueOrPlay(channel: PlaylistChannel): void {
  if (resumeCandidate(channel.id) <= 0) {
    void startPlayback(channel);
    return;
  }
  continueChannel = channel;
  const modal = document.getElementById("continue-modal");
  const title = document.getElementById("continue-title");
  const progress = document.getElementById("continue-progress");
  if (!modal || !title || !progress) {
    void startPlayback(channel);
    return;
  }
  title.textContent = channel.name;
  progress.textContent = `Watched ${formatClock(resumeCandidate(channel.id))}`;
  modal.hidden = false;
  document.getElementById("continue-resume")?.focus();
}

function updatePlayerSeekChrome(channel: PlaylistChannel): void {
  const seek = document.getElementById("player-seek");
  if (!seek) return;
  seek.hidden = channel.type === "TV";
}

function refreshPlayerSeek(): void {
  const seek = document.getElementById("player-seek");
  const bar = document.getElementById("player-seek-bar") as HTMLInputElement | null;
  const elapsed = document.getElementById("player-elapsed");
  const remaining = document.getElementById("player-remaining");
  const resolution = document.getElementById("player-resolution");
  if (!seek || seek.hidden || !bar || !elapsed || !remaining) return;
  const position = mediaEngine.getPositionSeconds();
  const duration = mediaEngine.getDurationSeconds();
  elapsed.textContent = formatClock(position);
  remaining.textContent = duration > 0 ? `-${formatClock(Math.max(0, duration - position))}` : "00:00";
  if (duration > 0) bar.value = String(Math.round((position / duration) * 1000));
  if (resolution) {
    resolution.textContent = videoPlayer.videoWidth > 0 ? `${videoPlayer.videoWidth}x${videoPlayer.videoHeight}` : "";
  }
}

document.getElementById("details-continue")?.addEventListener("click", () => {
  const channel = detailsChannel;
  const modal = document.getElementById("details-modal");
  if (modal) modal.hidden = true;
  if (channel) void startPlayback(channel);
});
document.getElementById("details-beginning")?.addEventListener("click", () => {
  const channel = detailsChannel;
  const modal = document.getElementById("details-modal");
  if (modal) modal.hidden = true;
  if (channel) void startPlayback(channel, true);
});
document.getElementById("details-trailer")?.addEventListener("click", () => {
  if (!detailsTrailerUrl) return;
  window.open(detailsTrailerUrl, "_blank", "noopener");
});
document.getElementById("details-favourite")?.addEventListener("click", () => {
  if (!detailsChannel) return;
  toggleFavorite(detailsChannel);
  const favouriteButton = document.getElementById("details-favourite");
  if (favouriteButton) favouriteButton.textContent = favoriteIds.has(detailsChannel.id) ? "Remove favourite" : "Favourite";
});
document.getElementById("details-back")?.addEventListener("click", () => {
  const modal = document.getElementById("details-modal");
  if (modal) modal.hidden = true;
});
document.getElementById("continue-resume")?.addEventListener("click", () => {
  const channel = continueChannel;
  const modal = document.getElementById("continue-modal");
  if (modal) modal.hidden = true;
  if (channel) void startPlayback(channel);
});
document.getElementById("continue-beginning")?.addEventListener("click", () => {
  const channel = continueChannel;
  const modal = document.getElementById("continue-modal");
  if (modal) modal.hidden = true;
  if (channel) void startPlayback(channel, true);
});
document.getElementById("continue-close")?.addEventListener("click", () => {
  const modal = document.getElementById("continue-modal");
  if (modal) modal.hidden = true;
});
document.getElementById("player-seek-bar")?.addEventListener("change", (event) => {
  const duration = mediaEngine.getDurationSeconds();
  if (duration <= 0) return;
  const value = Number((event.target as HTMLInputElement).value);
  mediaEngine.seekTo((value / 1000) * duration);
});
window.setInterval(() => {
  if (!playerModal.hidden) refreshPlayerSeek();
}, 1000);

function isActiveKidsProfile(): boolean {
  return isKidsProfile(profiles, activeProfileId);
}

function loadStoredProfiles(): TvProfile[] {
  try {
    return migrateLegacyProfiles(
      localStorage.getItem("drift:active-profile"),
      parseProfileList(localStorage.getItem("drift:profiles")),
    );
  } catch {
    return [DEFAULT_PROFILE];
  }
}

function persistProfiles(): void {
  try { localStorage.setItem("drift:profiles", serializeProfileList(profiles)); } catch { /* Optional browser storage. */ }
}

function renderProfileControls(): void {
  profileSelect.replaceChildren();
  for (const profile of profiles) {
    profileSelect.add(new Option(profile.kids ? `${profile.name} · ${uiText(uiLanguage, "kidsSuffix")}` : profile.name, profile.id));
  }
  if (!profiles.some((profile) => profile.id === activeProfileId)) {
    activeProfileId = DEFAULT_PROFILE.id;
  }
  profileSelect.value = activeProfileId;
  profileNameInput.value = profiles.find((profile) => profile.id === activeProfileId)?.name ?? "";
  const kidsEnabled = isActiveKidsProfile();
  toggleKidsModeButton.textContent = kidsEnabled ? uiText(uiLanguage, "kidsModeOn") : uiText(uiLanguage, "kidsModeOff");
  toggleKidsModeButton.setAttribute("aria-pressed", String(kidsEnabled));
  deleteProfileButton.disabled = activeProfileId === DEFAULT_PROFILE.id;
  addProfileButton.disabled = profiles.length >= MAX_PROFILES;
}

function addProfile(): void {
  if (profiles.length >= MAX_PROFILES) {
    catalogueError.textContent = uiText(uiLanguage, "profileLimit");
    return;
  }
  const name = validatedProfileName(profileNameInput.value);
  if (!name) {
    catalogueError.textContent = uiText(uiLanguage, "profileNameInvalid");
    return;
  }
  try {
    const profile: TvProfile = { id: createProfileId(), name, kids: false };
    profiles = [...profiles, profile];
    persistProfiles();
    applyProfile(profile.id);
    catalogueError.textContent = "";
  } catch (error) {
    catalogueError.textContent = error instanceof Error ? error.message : uiText(uiLanguage, "profileCreateFailed");
  }
}

function renameActiveProfile(): void {
  const name = validatedProfileName(profileNameInput.value);
  if (!name) {
    catalogueError.textContent = uiText(uiLanguage, "profileNameInvalid");
    return;
  }
  profiles = profiles.map((profile) => profile.id === activeProfileId ? { ...profile, name } : profile);
  persistProfiles();
  renderProfileControls();
  catalogueError.textContent = "";
}

function deleteActiveProfile(): void {
  if (activeProfileId === DEFAULT_PROFILE.id) {
    catalogueError.textContent = uiText(uiLanguage, "defaultProfileLocked");
    return;
  }
  if (isActiveKidsProfile()) {
    pendingKidsProfileDelete = true;
    requestKidsUnlock(DEFAULT_PROFILE.id);
    return;
  }
  const removed = activeProfileId;
  profiles = profiles.filter((profile) => profile.id !== removed);
  persistProfiles();
  try {
    localStorage.removeItem(libraryStorageKey("favourites"));
    localStorage.removeItem(libraryStorageKey("recent"));
    localStorage.removeItem(libraryStorageKey("progress"));
  } catch { /* Optional browser storage. */ }
  applyProfile(DEFAULT_PROFILE.id);
}

function toggleActiveKidsMode(): void {
  if (isActiveKidsProfile()) {
    pendingKidsModeDisable = true;
    requestKidsUnlock(activeProfileId);
    return;
  }
  profiles = profiles.map((profile) => profile.id === activeProfileId ? { ...profile, kids: true } : profile);
  persistProfiles();
  loadProfileLibrary();
  categoryFilter.value = "";
  populateCategories();
  renderProfileControls();
  renderCatalogue();
}

function applyProfile(nextProfile: string): void {
  stopPlayback();
  seriesModal.hidden = true;
  activeProfileId = nextProfile;
  try { localStorage.setItem("drift:active-profile", activeProfileId); } catch { /* Optional browser storage. */ }
  loadProfileLibrary();
  categoryFilter.value = "";
  populateCategories();
  renderProfileControls();
  renderCatalogue();
}

function requestKidsUnlock(nextProfile: string): void {
  const record = readKidsPinRecord();
  if (!record) {
    catalogueError.textContent = uiText(uiLanguage, "kidsPinRequiredLeave");
    kidsPinInput.hidden = false;
    kidsPinSubmitButton.hidden = false;
    kidsPinSubmitButton.textContent = uiText(uiLanguage, "saveKidsPin");
    pendingKidsUnlockProfile = null;
    kidsPinInput.focus();
    return;
  }
  pendingKidsUnlockProfile = nextProfile;
  kidsPinInput.hidden = false;
  kidsPinSubmitButton.hidden = false;
  kidsPinSubmitButton.textContent = uiText(uiLanguage, "unlockKids");
  kidsPinInput.value = "";
  kidsPinInput.focus();
}

function readKidsPinRecord() {
  try {
    return parseParentalPinRecord(localStorage.getItem("drift:kids-pin"));
  } catch {
    return null;
  }
}

async function submitKidsPin(): Promise<void> {
  const pin = kidsPinInput.value.trim();
  if (pendingKidsUnlockProfile) {
    if (!(await verifyParentalPin(pin, readKidsPinRecord()))) {
      catalogueError.textContent = uiText(uiLanguage, "pinIncorrect");
      return;
    }
    const next = pendingKidsUnlockProfile;
    const disableKids = pendingKidsModeDisable;
    const deleteKidsProfile = pendingKidsProfileDelete;
    pendingKidsUnlockProfile = null;
    pendingKidsModeDisable = false;
    pendingKidsProfileDelete = false;
    kidsPinInput.value = "";
    kidsPinInput.hidden = true;
    kidsPinSubmitButton.hidden = true;
    catalogueError.textContent = "";
    if (disableKids) {
      profiles = profiles.map((profile) => profile.id === activeProfileId ? { ...profile, kids: false } : profile);
      persistProfiles();
      loadProfileLibrary();
      categoryFilter.value = "";
      populateCategories();
      renderProfileControls();
      renderCatalogue();
      return;
    }
    if (deleteKidsProfile) {
      const removed = activeProfileId;
      profiles = profiles.filter((profile) => profile.id !== removed);
      persistProfiles();
      applyProfile(DEFAULT_PROFILE.id);
      return;
    }
    applyProfile(next);
    return;
  }
  const existing = readKidsPinRecord();
  if (existing && !changingExistingKidsPin) {
    if (!(await verifyParentalPin(pin, existing))) {
      catalogueError.textContent = uiText(uiLanguage, "needCurrentPin");
      return;
    }
    changingExistingKidsPin = true;
    kidsPinInput.value = "";
    kidsPinSubmitButton.textContent = uiText(uiLanguage, "saveNewKidsPin");
    catalogueError.textContent = uiText(uiLanguage, "needNewPin");
    return;
  }
  if (!isValidParentalPin(pin)) {
    catalogueError.textContent = uiText(uiLanguage, "pinInvalid");
    return;
  }
  try {
    const record = await createParentalPinRecord(pin);
    localStorage.setItem("drift:kids-pin", JSON.stringify(record));
    changingExistingKidsPin = false;
    kidsPinInput.value = "";
    kidsPinInput.hidden = true;
    kidsPinSubmitButton.hidden = true;
    catalogueError.textContent = "";
    setKidsPinButton.textContent = uiText(uiLanguage, "changeKidsPin");
  } catch (error) {
    catalogueError.textContent = error instanceof Error ? error.message : uiText(uiLanguage, "kidsPinSaveFailed");
  }
}

function readActiveProfile(): string {
  try {
    const stored = localStorage.getItem("drift:active-profile");
    if (stored && profiles.some((profile) => profile.id === stored)) return stored;
  } catch { /* Optional browser storage. */ }
  return DEFAULT_PROFILE.id;
}

function libraryStorageKey(kind: "favourites" | "recent" | "progress"): string {
  return buildProfileLibraryKey(kind, activeSourceScope, activeProfileId);
}

function loadProfileLibrary(): void {
  if (!activeSourceScope) return;
  const loadIds = (kind: "favourites" | "recent"): Set<string> => {
    const key = libraryStorageKey(kind);
    try {
      if (localStorage.getItem(key) !== null) return readStoredIds(key);
      if (activeProfileId === "default") {
        const legacyKey = `drift:${kind}:${activeSourceScope}`;
        const legacy = readStoredIds(legacyKey);
        if (legacy.size) localStorage.setItem(key, JSON.stringify([...legacy]));
        return legacy;
      }
    } catch { /* Optional browser storage. */ }
    return new Set();
  };
  favoriteIds = loadIds("favourites");
  recentIds = [...loadIds("recent")].slice(0, 50);
  const progressKey = libraryStorageKey("progress");
  try {
    if (localStorage.getItem(progressKey) !== null) {
      watchProgress = readStoredProgress(progressKey);
    } else if (activeProfileId === "default") {
      const legacyKey = `drift:progress:${activeSourceScope}`;
      watchProgress = readStoredProgress(legacyKey);
      if (Object.keys(watchProgress).length) {
        localStorage.setItem(progressKey, JSON.stringify(watchProgress));
      }
    } else {
      watchProgress = {};
    }
  } catch {
    watchProgress = {};
  }
}

function readStoredIds(key: string): Set<string> {
  try {
    const parsed: unknown = JSON.parse(localStorage.getItem(key) || "[]");
    return new Set(Array.isArray(parsed) ? parsed.filter((value): value is string => typeof value === "string") : []);
  } catch {
    return new Set();
  }
}

function readStoredProgress(key: string): Record<string, number> {
  try {
    const parsed: unknown = JSON.parse(localStorage.getItem(key) || "{}");
    if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) return {};
    return Object.fromEntries(Object.entries(parsed).filter((entry): entry is [string, number] =>
      typeof entry[1] === "number" && Number.isFinite(entry[1]) && entry[1] > 0,
    ));
  } catch { return {}; }
}

function persistWatchProgress(): void {
  if (!activeSourceScope) return;
  try { localStorage.setItem(libraryStorageKey("progress"), JSON.stringify(watchProgress)); }
  catch { /* Storage can be disabled or full; playback remains available in this session. */ }
}

function saveCurrentWatchProgress(): void {
  if (!activePlayingChannelId) return;
  const position = mediaEngine.getPositionSeconds();
  const duration = mediaEngine.getDurationSeconds();
  if (!Number.isFinite(position) || position < 30) return;
  if (Number.isFinite(duration) && duration > 0 && duration - position <= 60) {
    delete watchProgress[activePlayingChannelId];
  } else {
    watchProgress[activePlayingChannelId] = position;
  }
  persistWatchProgress();
}

function persistLibraryState(): void {
  if (!activeSourceScope) return;
  try {
    localStorage.setItem(libraryStorageKey("favourites"), JSON.stringify([...favoriteIds]));
    localStorage.setItem(libraryStorageKey("recent"), JSON.stringify(recentIds.slice(0, 50)));
  } catch {
    // Storage can be disabled or full on TV browsers; current-session state still works.
  }
}

function toggleFavorite(channel: PlaylistChannel): void {
  if (favoriteIds.has(channel.id)) favoriteIds.delete(channel.id);
  else favoriteIds.add(channel.id);
  persistLibraryState();
  renderCatalogue();
}

function isHttpUrl(value: string): boolean {
  try {
    const url = new URL(value);
    return (url.protocol === "http:" || url.protocol === "https:") && Boolean(url.hostname);
  } catch {
    return false;
  }
}

function populateCategories(): void {
  const visibleChannels = filterAdultContent(
    channels,
    isActiveKidsProfile(),
    (channel) => channel.name,
    (channel) => channel.groupTitle,
  ).filter(matchesCatalogueSection);
  const categories = [...new Set(visibleChannels.map((channel) => channel.groupTitle).filter((value): value is string => Boolean(value)))].sort();
  categoryFilter.replaceChildren(new Option(uiText(uiLanguage, "allCategories"), ""));
  for (const category of categories) categoryFilter.add(new Option(category, category));
  categoryRail.replaceChildren();
  const allButton = document.createElement("button");
  allButton.type = "button";
  allButton.innerHTML = `<strong>${uiText(uiLanguage, "allCategories")}</strong><span>Total: ${visibleChannels.length}</span>`;
  allButton.className = categoryFilter.value ? "" : "active";
  allButton.addEventListener("click", () => {
    categoryFilter.value = "";
    populateCategories();
    renderCatalogue();
  });
  categoryRail.append(allButton);
  for (const category of categories) {
    const button = document.createElement("button");
    button.type = "button";
    const total = visibleChannels.filter((channel) => channel.groupTitle === category).length;
    button.innerHTML = `<strong>${category}</strong><span>Total: ${total}</span>`;
    button.className = categoryFilter.value === category ? "active" : "";
    button.addEventListener("click", () => {
      categoryFilter.value = category;
      populateCategories();
      renderCatalogue();
    });
    categoryRail.append(button);
  }
}

function renderCatalogue(): void {
  const query = searchInput.value.trim().toLocaleLowerCase();
  const category = categoryFilter.value;
  const visibleChannels = filterAdultContent(
    channels,
    isActiveKidsProfile(),
    (channel) => channel.name,
    (channel) => channel.groupTitle,
  ).filter(matchesCatalogueSection);
  const filtered = visibleChannels.filter((channel) =>
    (!query ||
      channel.name.toLocaleLowerCase().includes(query) ||
      (!searchWithinCategory && (channel.groupTitle?.toLocaleLowerCase().includes(query) ?? false)) ||
      (searchWithinCategory && (!category || channel.groupTitle === category) && (channel.groupTitle?.toLocaleLowerCase().includes(query) ?? false))) &&
    (!category || channel.groupTitle === category) &&
    (!favoritesOnly || favoriteIds.has(channel.id)) &&
    (!recentlyWatchedOnly || recentIds.includes(channel.id)) &&
    (!continueWatchingOnly || watchProgress[channel.id] !== undefined),
  );

  const itemLabel = channels[0]?.type === "MOVIE" ? uiText(uiLanguage, "moviesWord") : channels[0]?.type === "SERIES" ? uiText(uiLanguage, "seriesWord") : uiText(uiLanguage, "channelsWord");
  catalogueCount.textContent = uiText(uiLanguage, "catalogueCount", { filtered: filtered.length, total: channels.length, kind: itemLabel });
  channelGrid.replaceChildren();

  if (filtered.length === 0) {
    const empty = document.createElement("p");
    empty.className = "empty-state";
    empty.textContent = uiText(uiLanguage, "noSearchMatches");
    channelGrid.append(empty);
    updatePreview(null);
    return;
  }

  if (!previewChannel || !filtered.some((channel) => channel.id === previewChannel?.id)) {
    updatePreview(filtered[0] ?? null);
  } else {
    updatePreview(previewChannel);
  }

  const posterMode = !cataloguePanel.classList.contains("live-tv-layout");
  filtered.forEach((channel, index) => {
    const card = document.createElement("article");
    card.className = `${previewChannel?.id === channel.id ? "channel-card active" : "channel-card"}${posterMode ? " poster-card" : ""}`;
    card.addEventListener("click", (event) => {
      if ((event.target as HTMLElement).closest("button")) return;
      updatePreview(channel);
      if (channel.type === "MOVIE") void openMovieDetails(channel);
      else if (channel.type !== "SERIES") startPreviewPlayback(channel);
      renderCatalogue();
    });

    const logo = document.createElement("div");
    logo.className = "channel-logo";
    if (channel.logoUrl) {
      const image = document.createElement("img");
      image.src = channel.logoUrl;
      image.alt = "";
      image.loading = "lazy";
      image.onerror = () => { image.remove(); logo.textContent = channel.name.slice(0, 1).toUpperCase(); };
      logo.append(image);
    } else {
      logo.textContent = channel.name.slice(0, 1).toUpperCase();
    }

    const details = document.createElement("div");
    details.className = "channel-details";
    const name = document.createElement("h3");
    name.textContent = channel.name;
    const group = document.createElement("p");
    group.textContent = channel.groupTitle || uiText(uiLanguage, "uncategorised");
    details.append(name, group);
    if (channel.epgChannelId) {
      const schedule = epgNowNext.get(channel.epgChannelId);
      if (schedule?.now) {
        const nowLabel = document.createElement("p");
        nowLabel.className = "programme-now";
        nowLabel.textContent = uiText(uiLanguage, "nowPrefix", { title: schedule.now.title });
        details.append(nowLabel);
        if (schedule.now.description) {
          const nowDescription = document.createElement("p");
          nowDescription.className = "programme-description";
          nowDescription.textContent = schedule.now.description;
          details.append(nowDescription);
        }
      }
      if (schedule?.next) {
        const nextLabel = document.createElement("p");
        nextLabel.className = "programme-next";
        nextLabel.textContent = uiText(uiLanguage, "nextPrefix", { title: schedule.next.title });
        details.append(nextLabel);
      }
    }

    const favorite = document.createElement("button");
    favorite.className = "favorite-button";
    favorite.type = "button";
    favorite.textContent = favoriteIds.has(channel.id) ? "★" : "☆";
    favorite.setAttribute("aria-label", favoriteIds.has(channel.id) ? `Remove ${channel.name} from favourites` : `Add ${channel.name} to favourites`);
    favorite.setAttribute("aria-pressed", String(favoriteIds.has(channel.id)));
    favorite.addEventListener("click", () => toggleFavorite(channel));

    const play = document.createElement("button");
    play.className = "play-button";
    play.type = "button";
    play.textContent = channel.type === "SERIES" ? uiText(uiLanguage, "episodes") : uiText(uiLanguage, "play");
    play.addEventListener("click", () => {
      if (channel.type === "SERIES") void openSeries(channel);
      else if (channel.type === "MOVIE") void openMovieDetails(channel);
      else void startPlayback(channel);
    });

    const number = document.createElement("span");
    number.className = "channel-number";
    number.textContent = String(index + 1);
    if (posterMode) card.append(logo, details, favorite);
    else card.append(logo, details, favorite, number, play);
    channelGrid.append(card);
  });
}

function resetTrackControls(): void {
  audioTrackSelect.replaceChildren(new Option(uiText(uiLanguage, "defaultTrack"), ""));
  subtitleTrackSelect.replaceChildren(new Option(uiText(uiLanguage, "off"), "-1"));
  audioTrackSelect.disabled = true;
  subtitleTrackSelect.disabled = true;
}

function populateTrackControls(): void {
  const tracks = mediaEngine.getTracks();
  const audio = tracks.filter((track) => track.kind === "AUDIO");
  const subtitles = tracks.filter((track) => track.kind === "TEXT");
  audioTrackSelect.replaceChildren(new Option(audio.length ? uiText(uiLanguage, "selectAudio") : uiText(uiLanguage, "defaultTrack"), ""));
  subtitleTrackSelect.replaceChildren(new Option(uiText(uiLanguage, "off"), "-1"));
  for (const track of audio) audioTrackSelect.add(new Option(track.label, String(track.index)));
  for (const track of subtitles) subtitleTrackSelect.add(new Option(track.label, String(track.index)));
  audioTrackSelect.disabled = audio.length === 0;
  subtitleTrackSelect.disabled = subtitles.length === 0;
}

function selectTrack(kind: "AUDIO" | "TEXT", value: string): void {
  if (!value && kind === "AUDIO") return;
  const index = value === "-1" ? -1 : Number(value);
  if (!Number.isInteger(index)) return;
  try {
    mediaEngine.selectTrack(kind, index);
    playerError.textContent = "";
  } catch {
    playerError.textContent = uiText(uiLanguage, "trackChangeFailed", { kind: kind === "AUDIO" ? uiText(uiLanguage, "audioKind") : uiText(uiLanguage, "subtitleKind") });
  }
}

async function ensurePlaybackEntitlement(): Promise<boolean> {
  if (!licensingClient?.isConfigured) return true;
  try {
    await licensingClient.refreshEntitlement();
  } catch {
    // Keep the last verified snapshot if the refresh cannot complete.
  }
  const allowed = playbackAllowed({
    licensingConfigured: true,
    entitlement: await licensingClient.cachedEntitlement(),
  });
  if (!allowed) {
    catalogueError.textContent = "Your DRIFT trial or licence has ended. Activate Premium to play. Saved playlists stay on this device.";
    if (premiumPanel) premiumPanel.hidden = false;
    void initializePremiumPanel();
  }
  return allowed;
}

let playbackFromBeginning = false;

async function startPlayback(channel: PlaylistChannel, fromBeginning = false): Promise<void> {
  if (isActiveKidsProfile() && isAdultContent(channel.name, channel.groupTitle)) {
    catalogueError.textContent = uiText(uiLanguage, "kidsHidden");
    return;
  }
  if (!(await ensurePlaybackEntitlement())) return;
  playbackFromBeginning = fromBeginning;
  if (fromBeginning && channel.type !== "TV") {
    delete watchProgress[channel.id];
    persistLibraryState();
  }
  const generation = ++playbackGeneration;
  saveCurrentWatchProgress();
  if (progressTimer !== null) window.clearInterval(progressTimer);
  progressTimer = null;
  activePlayingChannelId = "";
  activePlayingChannel = channel;
  playbackRetryAttempt = 0;
  mediaEngine.stop();
  playerTitle.textContent = channel.name;
  playerStatus.textContent = "";
  playerError.textContent = "";
  resetTrackControls();
  playerError.textContent = "";
  playerModal.hidden = false;
  togglePlaybackButton.textContent = uiText(uiLanguage, "pause");
  togglePlaybackButton.disabled = true;
  showPlayerRailTip("return");
  updatePlayerSeekChrome(channel);
  await startPlaybackAttempt(channel, generation);
}

async function startPlaybackAttempt(channel: PlaylistChannel, generation: number): Promise<void> {
  if (!(await ensurePlaybackEntitlement())) return;
  try {
    const resumeSeconds = channel.type === "TV" || playbackFromBeginning ? 0 : (watchProgress[channel.id] ?? 0);
    await mediaEngine.play(channel.streamUrl, resumeSeconds);
    // Closing or replacing the player while a native/browser start is pending invalidates
    // this continuation; never resurrect a stopped session or its progress timer.
    if (generation !== playbackGeneration || playerModal.hidden) return;
    togglePlaybackButton.disabled = false;
    playbackRetryAttempt = 0;
    // Live TV is not seekable watch progress; only VOD and episodes enter Continue Watching.
    activePlayingChannelId = channel.type === "TV" ? "" : channel.id;
    if (activePlayingChannelId) progressTimer = window.setInterval(saveCurrentWatchProgress, 10_000);
    if (channel.type !== "SERIES" && activeSourceScope) {
      recentIds = [channel.id, ...recentIds.filter((id) => id !== channel.id)].slice(0, 50);
      persistLibraryState();
    }
    populateTrackControls();
    mediaEngine.setAspectRatio(aspectRatioSelect.value as "fit" | "fill" | "auto");
    mediaEngine.setPlaybackRate(Number(playbackSpeedSelect.value) || 1);
    updatePlayerProgramme(channel);
  } catch (error) {
    if (generation !== playbackGeneration) return;
    if (shouldRetryPlayback(error) && canRetryPlayback(playbackRetryAttempt)) {
      playbackRetryAttempt += 1;
      playerStatus.textContent = uiText(uiLanguage, "retryingPlaybackTv", { attempt: playbackRetryAttempt });
      await new Promise((resolve) => window.setTimeout(resolve, playbackRetryDelayMs(playbackRetryAttempt)));
      if (generation !== playbackGeneration || playerModal.hidden) return;
      await startPlaybackAttempt(channel, generation);
      return;
    }
    togglePlaybackButton.disabled = false;
    togglePlaybackButton.textContent = uiText(uiLanguage, "play");
    playerError.textContent = uiText(uiLanguage, "playbackStartFailedTv");
  }
}

function seekPlayback(deltaSeconds: number): void {
  if (playerModal.hidden) return;
  try {
    mediaEngine.seekBy(deltaSeconds);
    playerError.textContent = "";
  } catch {
    playerError.textContent = uiText(uiLanguage, "cannotSeekTv");
  }
}

async function togglePlayback(): Promise<void> {
  if (playerModal.hidden) return;
  if (togglePlaybackButton.textContent === uiText(uiLanguage, "pause")) {
    mediaEngine.pause();
    togglePlaybackButton.textContent = uiText(uiLanguage, "play");
    return;
  }
  try {
    await mediaEngine.resume();
    togglePlaybackButton.textContent = uiText(uiLanguage, "pause");
    playerError.textContent = "";
  } catch {
    playerError.textContent = uiText(uiLanguage, "cannotResumeTv");
  }
}

function stopPlayback(): void {
  playbackGeneration += 1;
  saveCurrentWatchProgress();
  if (progressTimer !== null) window.clearInterval(progressTimer);
  progressTimer = null;
  activePlayingChannelId = "";
  activePlayingChannel = null;
  playbackRetryAttempt = 0;
  mediaEngine.stop();
  resetTrackControls();
  togglePlaybackButton.disabled = false;
  togglePlaybackButton.textContent = uiText(uiLanguage, "pause");
  playerModal.hidden = true;
  playerError.textContent = "";
  playerStatus.textContent = "";
  const seek = document.getElementById("player-seek");
  const tip = document.getElementById("player-rail-tip");
  if (seek) seek.hidden = true;
  if (tip) tip.hidden = true;
}

// TV remotes commonly emit arrow keys, Enter and Escape/Back. Keep native input
// editing and video controls untouched; move focus among visible controls elsewhere.
document.addEventListener("keydown", (event) => {
  if (event.key === "F11") {
    event.preventDefault();
    if (document.fullscreenElement) void document.exitFullscreen();
    else void document.documentElement.requestFullscreen();
    return;
  }
  if (event.key === "MediaPlayPause") {
    event.preventDefault();
    void togglePlayback();
    return;
  }
  if (event.key === "MediaPause") {
    event.preventDefault();
    mediaEngine.pause();
    togglePlaybackButton.textContent = uiText(uiLanguage, "play");
    return;
  }
  if (event.key === "MediaPlay") {
    if (playerModal.hidden) return;
    event.preventDefault();
    void mediaEngine.resume().then(() => { togglePlaybackButton.textContent = uiText(uiLanguage, "pause"); });
    return;
  }
  if (event.key === "MediaStop" && !playerModal.hidden) {
    event.preventDefault();
    stopPlayback();
    return;
  }
  if ((event.key === "MediaRewind" || event.key === "MediaFastForward") && !playerModal.hidden) {
    event.preventDefault();
    seekPlayback(event.key === "MediaRewind" ? -10 : 10);
    return;
  }
  // LG webOS Back is keyCode 461; Samsung Tizen Back is keyCode 10009; VIDAA/Whale/Titan Back is 461 or Backspace.
  if (event.key === "Escape" || event.key === "Backspace" || event.keyCode === 461 || event.keyCode === 10009 || event.keyCode === 8) {
    if (loadingOverlay && !loadingOverlay.hidden) {
      event.preventDefault();
      setLoadingOverlay(false);
      return;
    }
    if (!exitModal.hidden) {
      event.preventDefault();
      exitModal.hidden = true;
      return;
    }
    if (!languageModal.hidden) {
      event.preventDefault();
      languageModal.hidden = true;
      return;
    }
    if (!settingsPanel.hidden) {
      event.preventDefault();
      closeSettingsPanel();
      return;
    }
    if (infoModal && !infoModal.hidden) {
      event.preventDefault();
      infoModal.hidden = true;
      return;
    }
    if (!playerModal.hidden) {
      event.preventDefault();
      stopPlayback();
      return;
    }
    const detailsModal = document.getElementById("details-modal");
    if (detailsModal && !detailsModal.hidden) {
      event.preventDefault();
      detailsModal.hidden = true;
      return;
    }
    const continueModal = document.getElementById("continue-modal");
    if (continueModal && !continueModal.hidden) {
      event.preventDefault();
      continueModal.hidden = true;
      return;
    }
    if (!seriesModal.hidden) {
      event.preventDefault();
      seriesModal.hidden = true;
      return;
    }
    if (!guidePanel.hidden) {
      event.preventDefault();
      guidePanel.hidden = true;
      return;
    }
    if (!cataloguePanel.hidden) {
      event.preventDefault();
      showHomePanel();
      return;
    }
    if (!homePanel.hidden) {
      event.preventDefault();
      exitModal.hidden = false;
      refreshDeviceChrome();
      return;
    }
  }

  const target = event.target;
  if (target instanceof HTMLInputElement || target instanceof HTMLSelectElement || target instanceof HTMLVideoElement) return;
  if (!["ArrowDown", "ArrowUp", "ArrowLeft", "ArrowRight"].includes(event.key)) return;

  const focusable = [...document.querySelectorAll<HTMLElement>(
    'button:not([disabled]):not([hidden]), input:not([disabled]):not([hidden]), select:not([disabled]):not([hidden])',
  )].filter((node) => node.offsetParent !== null);
  if (focusable.length === 0) return;

  const currentIndex = focusable.indexOf(document.activeElement as HTMLElement);
  const direction = event.key === "ArrowDown" || event.key === "ArrowRight" ? 1 : -1;
  const nextIndex = currentIndex < 0
    ? 0
    : Math.max(0, Math.min(focusable.length - 1, currentIndex + direction));
  event.preventDefault();
  focusable[nextIndex]?.focus();
});

function registerTizenMediaKeys(): void {
  const input = window.tizen?.tvinputdevice;
  if (!input) return;
  const keys = ["MediaPlay", "MediaPause", "MediaPlayPause", "MediaStop"];
  try {
    if (input.registerKeyBatch) input.registerKeyBatch(keys);
    else keys.forEach((key) => { try { input.registerKey?.(key); } catch { /* Key may be reserved. */ } });
  } catch {
    // Registration is best-effort; standard keyboard/remote events remain available.
  }
}

registerTizenMediaKeys();

document.addEventListener("visibilitychange", () => {
  // TV platforms may suspend an app without unloading its document.
  if (document.hidden && !playerModal.hidden) stopPlayback();
});

window.addEventListener("pagehide", () => {
  // pagehide also fires when a TV runtime suspends or navigates away without
  // dispatching beforeunload; invalidate pending starts and release native AVPlay resources.
  playbackGeneration += 1;
  saveCurrentWatchProgress();
  if (progressTimer !== null) window.clearInterval(progressTimer);
  progressTimer = null;
  activePlayingChannelId = "";
  activePlayingChannel = null;
  playbackRetryAttempt = 0;
  mediaEngine.stop();
  activeCredentials = null;
});

window.addEventListener("beforeunload", () => {
  mediaEngine.stop();
  activeCredentials = null;
});

/** Windows WebView2 credential operations are request-scoped and use the native allow-listed bridge. */
async function requestWindowsCredential(
  operation: "save" | "read" | "delete",
  values: { accountKey: string; username?: string; password?: string },
): Promise<{ username?: string; password?: string }> {
  const bridge = window.chrome?.webview;
  if (!bridge?.postMessage || !bridge.addEventListener || !bridge.removeEventListener) {
    throw new Error(uiText(uiLanguage, "nativeStorageUnavailable"));
  }
  const requestId = "drift-" + Date.now() + "-" + Math.random().toString(16).slice(2);
  return await new Promise((resolve, reject) => {
    const timeout = window.setTimeout(() => {
      bridge.removeEventListener!("message", onMessage);
      reject(new Error(uiText(uiLanguage, "windowsStorageTimeout")));
    }, 5000);
    const onMessage = (event: MessageEvent) => {
      let response: unknown;
      try { response = typeof event.data === "string" ? JSON.parse(event.data) : event.data; }
      catch { return; }
      if (!response || typeof response !== "object" || !("requestId" in response)
        || response.requestId !== requestId) return;
      window.clearTimeout(timeout);
      bridge.removeEventListener!("message", onMessage);
      const result = response as { ok?: boolean; username?: string; password?: string };
      if (!result.ok) reject(new Error(uiText(uiLanguage, "windowsCredsRejected")));
      else resolve({ username: result.username, password: result.password });
    };
    bridge.addEventListener!("message", onMessage);
    bridge.postMessage!(JSON.stringify({ requestId, operation, ...values }));
  });
}

async function restoreWindowsXtreamCredentials(): Promise<void> {
  const bridge = window.chrome?.webview;
  if (!bridge) return;
  try {
    const raw = localStorage.getItem("drift:windows:last-xtream-source");
    if (!raw) return;
    const saved = JSON.parse(raw) as { host?: string; username?: string; accountKey?: string };
    if (!saved.host || !saved.username || !saved.accountKey) return;
    const matching = savedSources.find((source) => source.type === "xtream"
      && source.host?.toLocaleLowerCase() === saved.host!.toLocaleLowerCase()
      && source.username === saved.username);
    if (matching && !matching.accountKey) {
      matching.accountKey = saved.accountKey;
      persistSavedSources();
    }
    if (savedSources.length > 0) {
      await applySavedSourceSelection();
      return;
    }
    const result = await requestWindowsCredential("read", { accountKey: saved.accountKey });
    if (!result.password) return;
    sourceMode.value = "xtream";
    sourceMode.dispatchEvent(new Event("change"));
    serverInput.value = saved.host;
    usernameInput.value = saved.username;
    passwordInput.value = result.password;
  } catch {
    // The source form remains usable; users can re-enter credentials if the vault is unavailable.
  }
}
void restoreWindowsXtreamCredentials();

const premiumButton = document.getElementById("premium-button") as HTMLButtonElement | null;
const premiumPanel = document.getElementById("premium-panel") as HTMLElement | null;
const premiumClose = document.getElementById("premium-close") as HTMLButtonElement | null;
const premiumDevice = document.getElementById("premium-device") as HTMLParagraphElement | null;
const premiumStatus = document.getElementById("premium-status") as HTMLParagraphElement | null;
const premiumCopy = document.getElementById("copy-device-id") as HTMLButtonElement | null;
const premiumRefresh = document.getElementById("refresh-licence") as HTMLButtonElement | null;
const premiumPair = document.getElementById("create-pairing") as HTMLButtonElement | null;
const premiumLink = document.getElementById("premium-activation-link") as HTMLAnchorElement | null;
const premiumQr = document.getElementById("premium-qr") as HTMLCanvasElement | null;
const licensingConfig = window.DRIFT_RUNTIME_CONFIG;
const licensingPlatform = supportedPlayerHost;
const windowsSecureStorage = window.chrome?.webview?.hostObjects?.driftSecureStorage;
const licensingStorage: DriftLicensingStorage = supportedPlayerHost === "windows"
  ? windowsSecureStorage
    ? {
      getItem: (key) => windowsSecureStorage.Read(key),
      setItem: (key, value) => windowsSecureStorage.Save(key, value),
    }
    : {
      getItem: async () => { throw new Error(uiText(uiLanguage, "windowsBridgeUnavailable")); },
      setItem: async () => { throw new Error(uiText(uiLanguage, "windowsBridgeUnavailable")); },
    }
  : supportedPlayerHost === "tizen"
    ? createTizenLicensingStorage()
    : createEncryptedLocalLicensingStorage();
const licensingClient = licensingConfig?.supabaseUrl && licensingConfig.supabaseAnonKey
  ? new DriftLicensingClient({
    supabaseUrl: licensingConfig.supabaseUrl,
    anonKey: licensingConfig.supabaseAnonKey,
    platform: licensingPlatform,
    deviceName: navigator.userAgent.slice(0, 100),
  }, licensingStorage)
  : null;
let registeredDriftDeviceId = "";

function setPremiumStatus(message: string): void {
  if (premiumStatus) premiumStatus.textContent = message;
}

async function initializePremiumPanel(): Promise<void> {
  if (!premiumDevice || !licensingClient) {
    setPremiumStatus(uiText(uiLanguage, "activationNotConfigured"));
    await refreshDisplayedMac(registeredDriftDeviceId || "DRIFT");
    return;
  }
  setPremiumStatus(uiText(uiLanguage, "registeringSecurely"));
  try {
    const device = await licensingClient.initialize();
    registeredDriftDeviceId = device.deviceId;
    premiumDevice.textContent = device.deviceId;
    const emptyDevice = document.getElementById("empty-device-id");
    if (emptyDevice) emptyDevice.textContent = `Your Device ID: ${device.deviceId}`;
    await refreshDisplayedMac(device.deviceId);
    refreshDeviceChrome();
    if (premiumCopy) premiumCopy.disabled = false;
    if (premiumRefresh) premiumRefresh.disabled = false;
    if (premiumPair) premiumPair.disabled = false;
    await refreshPremiumEntitlement();
  } catch (reason) {
    setPremiumStatus(reason instanceof Error ? reason.message : uiText(uiLanguage, "deviceRegisterFailed"));
    await refreshDisplayedMac(registeredDriftDeviceId || "DRIFT");
  }
}

async function refreshPremiumEntitlement(): Promise<void> {
  if (!licensingClient) return;
  if (premiumRefresh) premiumRefresh.disabled = true;
  try {
    const entitlement = await licensingClient.refreshEntitlement();
    setPremiumStatus(entitlement.active && entitlement.type === "FREE_TRIAL"
      ? uiText(uiLanguage, "trialActive")
      : entitlement.active
      ? uiText(uiLanguage, "premiumActive", { type: entitlement.type })
      : uiText(uiLanguage, "freeTier"));
  } catch (reason) {
    setPremiumStatus(reason instanceof Error ? reason.message : uiText(uiLanguage, "licenceRefreshFailed"));
  } finally {
    if (premiumRefresh) premiumRefresh.disabled = false;
  }
}

premiumButton?.addEventListener("click", () => {
  if (premiumPanel) premiumPanel.hidden = false;
  void initializePremiumPanel();
});
premiumClose?.addEventListener("click", () => {
  if (premiumPanel) premiumPanel.hidden = true;
});
premiumCopy?.addEventListener("click", async () => {
  if (!registeredDriftDeviceId) return;
  try {
    await navigator.clipboard.writeText(registeredDriftDeviceId);
    setPremiumStatus(uiText(uiLanguage, "deviceIdCopied"));
  } catch {
    setPremiumStatus(uiText(uiLanguage, "deviceIdIs", { id: registeredDriftDeviceId }));
  }
});
premiumRefresh?.addEventListener("click", () => void refreshPremiumEntitlement());
premiumPair?.addEventListener("click", async () => {
  if (!licensingClient || !premiumLink) return;
  premiumPair.disabled = true;
  setPremiumStatus(uiText(uiLanguage, "creatingActivation"));
  try {
    const pairing = await licensingClient.createPairing();
    premiumLink.href = pairing.activationUrl;
    premiumLink.hidden = false;
    if (premiumQr) {
      const matrix = createQrMatrix(pairing.activationUrl);
      const quietZone = 4;
      const size = matrix.length + quietZone * 2;
      premiumQr.width = size;
      premiumQr.height = size;
      const context = premiumQr.getContext("2d");
      if (context) {
        context.fillStyle = "#ffffff";
        context.fillRect(0, 0, size, size);
        context.fillStyle = "#000000";
        matrix.forEach((line, row) => line.forEach((dark, column) => {
          if (dark) context.fillRect(column + quietZone, row + quietZone, 1, 1);
        }));
        premiumQr.hidden = false;
      }
    }
    setPremiumStatus(uiText(uiLanguage, "scanQrCheckout"));
  } catch (reason) {
    setPremiumStatus(reason instanceof Error ? reason.message : uiText(uiLanguage, "activationLinkFailed"));
  } finally {
    premiumPair.disabled = false;
  }
});

const SAVED_SOURCES_KEY = "drift:saved-sources";

function loadSavedSources(): SavedSourceRecord[] {
  try {
    return parseSavedSources(localStorage.getItem(SAVED_SOURCES_KEY));
  } catch {
    return [];
  }
}

function persistSavedSources(): void {
  try {
    localStorage.setItem(SAVED_SOURCES_KEY, serializeSavedSources(savedSources));
  } catch {
    formError.textContent = uiText(uiLanguage, "sourceListSaveFailed");
  }
}

function renderSavedSources(): void {
  const selected = savedSourceSelect.value;
  savedSourceSelect.replaceChildren(new Option(uiText(uiLanguage, "newSource"), ""));
  for (const source of savedSources) {
    savedSourceSelect.add(new Option(source.name, source.id));
  }
  if (savedSources.some((source) => source.id === selected)) savedSourceSelect.value = selected;
}

function createSavedSourceId(): string {
  if (typeof crypto.randomUUID === "function") return crypto.randomUUID();
  return `s${Date.now().toString(16)}${Math.random().toString(16).slice(2, 10)}`;
}

function defaultSourceName(input: { type: "m3u" | "xtream"; playlistUrl?: string; host?: string; username?: string }): string {
  const typed = validatedSourceName(sourceNameInput.value);
  if (typed) return typed;
  if (input.type === "m3u" && input.playlistUrl) {
    try {
      return validatedSourceName(new URL(input.playlistUrl).hostname) ?? uiText(uiLanguage, "playlistFallback");
    } catch {
      return uiText(uiLanguage, "playlistFallback");
    }
  }
  return validatedSourceName(input.username || input.host || uiText(uiLanguage, "xtreamFallback")) ?? uiText(uiLanguage, "xtreamFallback");
}

function rememberSavedSource(input: { type: "m3u" | "xtream"; playlistUrl?: string; host?: string; username?: string; accountKey?: string }): void {
  const existing = savedSources.find((source) => {
    if (input.type === "m3u") return source.type === "m3u" && source.playlistUrl === input.playlistUrl;
    return source.type === "xtream"
      && source.host?.toLocaleLowerCase() === input.host?.toLocaleLowerCase()
      && source.username === input.username;
  });
  const record: SavedSourceRecord = {
    id: existing?.id ?? createSavedSourceId(),
    name: defaultSourceName(input),
    type: input.type,
    playlistUrl: input.playlistUrl,
    host: input.host,
    username: input.username,
    xmltvUrl: xmltvUrlInput.value.trim() || undefined,
    accountKey: input.accountKey ?? existing?.accountKey,
  };
  savedSources = upsertSavedSource(savedSources, record);
  persistSavedSources();
  renderSavedSources();
  savedSourceSelect.value = record.id;
  sourceNameInput.value = record.name;
}

async function applySavedSourceSelection(): Promise<void> {
  const source = savedSources.find((item) => item.id === savedSourceSelect.value);
  if (!source) {
    sourceNameInput.value = "";
    return;
  }
  sourceNameInput.value = source.name;
  sourceMode.value = source.type;
  const isXtream = source.type === "xtream";
  m3uFields.hidden = isXtream;
  xtreamFields.hidden = !isXtream;
  if (source.type === "m3u") {
    playlistUrlInput.value = source.playlistUrl ?? "";
  } else {
    serverInput.value = source.host ?? "";
    usernameInput.value = source.username ?? "";
    passwordInput.value = "";
    if (source.accountKey && window.chrome?.webview) {
      try {
        const result = await requestWindowsCredential("read", { accountKey: source.accountKey });
        if (result.password) passwordInput.value = result.password;
      } catch {
        formError.textContent = uiText(uiLanguage, "windowsPasswordRestore");
      }
    } else if (source.accountKey && tizenSecureStorageAvailable()) {
      try {
        const raw = await readTizenSecret(`drift.xtream.${source.accountKey}`);
        const saved = raw ? JSON.parse(raw) as { password?: string } : null;
        if (saved?.password) passwordInput.value = saved.password;
      } catch {
        formError.textContent = uiText(uiLanguage, "tizenPasswordRestore");
      }
    } else if (source.accountKey) {
      try {
        const raw = await readEncryptedLocalSecret(localStorage, `drift.xtream.${source.accountKey}`);
        const saved = raw ? JSON.parse(raw) as { password?: string } : null;
        if (saved?.password) passwordInput.value = saved.password;
      } catch {
        formError.textContent = uiText(uiLanguage, "xtreamPasswordRestoreFailed");
      }
    }
  }
  xmltvUrlInput.value = source.xmltvUrl ?? "";
}

async function forgetSelectedSavedSource(): Promise<void> {
  const selectedId = savedSourceSelect.value;
  if (!selectedId) return;
  const selected = savedSources.find((source) => source.id === selectedId);
  if (selected?.accountKey && window.chrome?.webview) {
    try {
      await requestWindowsCredential("delete", { accountKey: selected.accountKey });
    } catch {
      formError.textContent = uiText(uiLanguage, "windowsRemoveFailed");
      return;
    }
  } else if (selected?.accountKey && tizenSecureStorageAvailable()) {
    try {
      await deleteTizenSecret(`drift.xtream.${selected.accountKey}`);
    } catch {
      formError.textContent = uiText(uiLanguage, "tizenRemoveFailed");
      return;
    }
  } else if (selected?.accountKey) {
    localStorage.removeItem(`drift.xtream.${selected.accountKey}`);
  }
  savedSources = savedSources.filter((source) => source.id !== selectedId);
  persistSavedSources();
  renderSavedSources();
  savedSourceSelect.value = "";
  sourceNameInput.value = "";
}

async function restoreLastSavedSource(): Promise<void> {
  const source = savedSources[0];
  if (!source) return;
  savedSourceSelect.value = source.id;
  await applySavedSourceSelection();
}

function loadSearchHistory(): string[] {
  try {
    const parsed = JSON.parse(localStorage.getItem("drift:search-history") || "[]") as unknown;
    return Array.isArray(parsed) ? parsed.filter((item): item is string => typeof item === "string" && item.trim().length > 0).slice(0, 8) : [];
  } catch {
    return [];
  }
}

function renderSearchHistory(): void {
  searchHistorySelect.replaceChildren(new Option(uiText(uiLanguage, "recentSearches"), ""));
  for (const query of searchHistory) searchHistorySelect.add(new Option(query, query));
}

function rememberSearchQuery(): void {
  const query = searchInput.value.trim();
  if (!query) return;
  searchHistory = [query, ...searchHistory.filter((item) => item.toLocaleLowerCase() !== query.toLocaleLowerCase())].slice(0, 8);
  localStorage.setItem("drift:search-history", JSON.stringify(searchHistory));
  renderSearchHistory();
}

function renameSelectedSavedSource(): void {
  const selected = savedSources.find((source) => source.id === savedSourceSelect.value);
  const name = validatedSourceName(sourceNameInput.value);
  if (!selected) {
    formError.textContent = uiText(uiLanguage, "selectSavedSource");
    return;
  }
  if (!name) {
    formError.textContent = uiText(uiLanguage, "sourceNameLength");
    return;
  }
  savedSources = savedSources.map((source) => source.id === selected.id ? { ...source, name } : source);
  persistSavedSources();
  renderSavedSources();
  savedSourceSelect.value = selected.id;
  formError.textContent = "";
}

async function testSourceConnection(): Promise<void> {
  formError.textContent = "";
  testConnectionButton.disabled = true;
  testConnectionButton.textContent = uiText(uiLanguage, "testing");
  try {
    if (sourceMode.value === "xtream") {
      const credentials: XtreamCredentials = {
        host: serverInput.value.trim(),
        username: usernameInput.value.trim(),
        password: passwordInput.value,
      };
      if (!credentials.host || !credentials.username || !credentials.password) {
        throw new Error(uiText(uiLanguage, "needXtreamFields"));
      }
      const response = await fetchWithTimeout(buildXtreamAccountUrl(credentials));
      if (!response.ok) throw new Error(uiText(uiLanguage, "requestFailed", { operation: uiText(uiLanguage, "providerRequest"), status: response.status }));
      const accountError = xtreamAccountError(parseXtreamAccountStatus(await response.json()));
      if (accountError) throw new Error(accountError);
      formError.textContent = uiText(uiLanguage, "connectionSucceededXtream");
    } else {
      const url = playlistUrlInput.value.trim();
      if (!isHttpUrl(url)) throw new Error(uiText(uiLanguage, "invalidPlaylistUrl"));
      const parsed = parseM3u(await downloadPlaylist(url));
      if (parsed.length === 0) throw new Error(uiText(uiLanguage, "playlistDownloadedEmpty"));
      formError.textContent = uiText(uiLanguage, "connectionSucceededChannels", { count: parsed.length });
    }
  } catch (error) {
    formError.textContent = error instanceof Error ? error.message : uiText(uiLanguage, "connectionTestFailed");
  } finally {
    testConnectionButton.disabled = false;
    testConnectionButton.textContent = uiText(uiLanguage, "testConnection");
  }
}

function renderGuidePanel(): void {
  guideGrid.replaceChildren();
  const liveChannels = filterAdultContent(channels, isActiveKidsProfile(), (channel) => channel.name, (channel) => channel.groupTitle)
    .filter((channel) => channel.type === "TV");
  if (liveChannels.length === 0) {
    const empty = document.createElement("p");
    empty.className = "empty-state";
    empty.textContent = uiText(uiLanguage, "noGuideSchedule");
    guideGrid.append(empty);
  }
  for (const channel of liveChannels.slice(0, 80)) {
    const card = document.createElement("article");
    card.className = "channel-card";
    const details = document.createElement("div");
    details.className = "channel-details";
    const name = document.createElement("h3");
    name.textContent = channel.name;
    details.append(name);
    const programmes = channel.epgChannelId ? epgSchedule.get(channel.epgChannelId) ?? [] : [];
    const upcoming = programmes.filter((programme) => programme.stop > Date.now()).slice(0, 6);
    if (upcoming.length === 0) {
      const missing = document.createElement("p");
      missing.textContent = uiText(uiLanguage, "noGuideData");
      details.append(missing);
    }
    for (const programme of upcoming) {
      const line = document.createElement("p");
      const start = new Date(programme.start).toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" });
      line.textContent = `${start}  ${programme.title}${programme.description ? ` — ${programme.description}` : ""}`;
      details.append(line);
    }
    card.append(details);
    guideGrid.append(card);
  }
  guidePanel.hidden = false;
}

function updatePlayerProgramme(channel: PlaylistChannel): void {
  const schedule = channel.epgChannelId ? epgNowNext.get(channel.epgChannelId) : undefined;
  playerProgramme.textContent = schedule?.now
    ? `${uiText(uiLanguage, "nowPrefix", { title: schedule.now.title })}${schedule.now.description ? ` — ${schedule.now.description}` : ""}`
    : "";
}

async function stepLiveChannel(delta: number): Promise<void> {
  if (!activePlayingChannel || activePlayingChannel.type !== "TV") return;
  const live = filterAdultContent(channels, isActiveKidsProfile(), (channel) => channel.name, (channel) => channel.groupTitle)
    .filter((channel) => channel.type === "TV");
  const index = live.findIndex((channel) => channel.id === activePlayingChannel?.id);
  if (index < 0 || live.length === 0) return;
  const next = live[(index + delta + live.length) % live.length];
  if (next) await startPlayback(next);
}

function restartPlayback(): void {
  if (playerModal.hidden) return;
  try {
    mediaEngine.seekTo(0);
    void mediaEngine.resume();
    togglePlaybackButton.textContent = uiText(uiLanguage, "pause");
    playerError.textContent = "";
  } catch {
    playerError.textContent = uiText(uiLanguage, "cannotRestartTv");
  }
}

function syncAutoRefreshButton(): void {
  toggleAutoRefreshButton.textContent = autoRefreshEnabled ? uiText(uiLanguage, "autoRefreshOn") : uiText(uiLanguage, "autoRefreshOff");
  toggleAutoRefreshButton.setAttribute("aria-pressed", String(autoRefreshEnabled));
}

function toggleAutoRefresh(): void {
  autoRefreshEnabled = !autoRefreshEnabled;
  localStorage.setItem("drift:auto-refresh", autoRefreshEnabled ? "on" : "off");
  syncAutoRefreshButton();
  scheduleAutoRefresh();
}

function applyUiLanguage(): void {
  document.documentElement.lang = uiLanguage;
  document.querySelectorAll<HTMLElement>("[data-i18n]").forEach((node) => {
    const key = node.dataset.i18n;
    if (key) node.textContent = uiText(uiLanguage, key);
  });
  document.querySelectorAll<HTMLInputElement>("[data-i18n-placeholder]").forEach((node) => {
    const key = node.dataset.i18nPlaceholder;
    if (key) node.placeholder = uiText(uiLanguage, key);
  });
  helpCopy.textContent = uiText(uiLanguage, "helpBody");
  exportSourcesButton.textContent = uiText(uiLanguage, "exportSources");
  importSourcesButton.textContent = uiText(uiLanguage, "importSources");
  testConnectionButton.textContent = uiText(uiLanguage, "testConnection");
  loadSubtitleFileButton.textContent = uiText(uiLanguage, "loadSubtitle");
  openSettingsButton.textContent = uiText(uiLanguage, "settings");
  closeSettingsButton.textContent = uiText(uiLanguage, "close");
  syncAutoRefreshButton();
  favoritesFilterButton.textContent = favoritesOnly ? uiText(uiLanguage, "favouritesOn") : uiText(uiLanguage, "favouritesOff");
  recentFilterButton.textContent = recentlyWatchedOnly ? uiText(uiLanguage, "recentOn") : uiText(uiLanguage, "recentOff");
  continueFilterButton.textContent = continueWatchingOnly ? uiText(uiLanguage, "continueOn") : uiText(uiLanguage, "continueOff");
  toggleKidsModeButton.textContent = isActiveKidsProfile() ? uiText(uiLanguage, "kidsModeOn") : uiText(uiLanguage, "kidsModeOff");
  refreshLanguageChrome();
}

function exportSavedSources(): void {
  const backup = serializeSourceBackup(savedSources);
  sourceBackupText.hidden = false;
  sourceBackupText.value = backup;
  sourceBackupText.select();
  try {
    const blob = new Blob([backup], { type: "application/json" });
    const url = URL.createObjectURL(blob);
    const link = document.createElement("a");
    link.href = url;
    link.download = "drift-source-backup.json";
    link.click();
    URL.revokeObjectURL(url);
  } catch {
    formError.textContent = uiText(uiLanguage, "exportHint");
  }
}

async function importSavedSourcesFromFile(): Promise<void> {
  const file = importSourcesFile.files?.[0];
  importSourcesFile.value = "";
  if (!file) return;
  sourceBackupText.value = await file.text();
  importSavedSourcesFromText();
}

function importSavedSourcesFromText(): void {
  const imported = parseSourceBackup(sourceBackupText.value);
  if (imported.length === 0) {
    formError.textContent = uiText(uiLanguage, "importFailed");
    return;
  }
  for (const source of imported) {
    const record: SavedSourceRecord = {
      id: createSavedSourceId(),
      name: source.name,
      type: source.type,
      playlistUrl: source.playlistUrl,
      host: source.host,
      username: source.username,
      xmltvUrl: source.xmltvUrl,
    };
    savedSources = upsertSavedSource(savedSources, record);
  }
  persistSavedSources();
  renderSavedSources();
  formError.textContent = uiText(uiLanguage, "importSucceeded", { count: imported.length });
}

async function loadExternalSubtitleFile(): Promise<void> {
  const file = subtitleFileInput.files?.[0];
  subtitleFileInput.value = "";
  if (!file) return;
  try {
    mediaEngine.addExternalSubtitle(file.name, await file.text());
    playerStatus.textContent = uiText(uiLanguage, "subtitleLoaded");
    playerError.textContent = "";
  } catch (error) {
    playerError.textContent = error instanceof Error ? error.message : uiText(uiLanguage, "subtitleFailed");
  }
}

function scheduleAutoRefresh(): void {
  if (autoRefreshTimer !== null) window.clearInterval(autoRefreshTimer);
  autoRefreshTimer = null;
  if (!autoRefreshEnabled) return;
  autoRefreshTimer = window.setInterval(() => {
    if ((!cataloguePanel.hidden || !homePanel.hidden) && !loading) void connectSource();
  }, 6 * 60 * 60 * 1000);
}
}
);
  }, 6 * 60 * 60 * 1000);
}
}
