import React, { useCallback, useEffect, useMemo, useRef, useState } from "react";
import AsyncStorage from "@amazon-devices/react-native-async-storage__async-storage";
import {
  ActivityIndicator,
  AppState,
  BackHandler,
  FlatList,
  Image,
  Linking,
  Pressable,
  SafeAreaView,
  StyleSheet,
  Text,
  TextInput,
  View,
} from "react-native";
import {
  KeplerCaptionsView,
  KeplerVideoSurfaceView,
  KeplerVideoView,
  VideoPlayer,
} from "@amazon-devices/react-native-w3cmedia";
import { ShakaPlayer, type ShakaPlayerSettings } from "./shakaplayer/ShakaPlayer";
import { getAdaptiveStreamType, resolveAdaptiveStreamType, type AdaptiveStreamType } from "./adaptive-playback";
import { validateM3uSourceUrl, validateXtreamServerUrl } from "./source-validation";
import { VegaLicensingClient } from "./licensing";
import { readProtectedSecret, removeProtectedSecret, writeProtectedSecret } from "./vega-keyvault";
import type { VegaSecretStore } from "./vega-secure-storage";
import { RequestGeneration } from "./request-generation";
import { exceedsPlaylistByteLimit, MAX_PLAYLIST_BYTES } from "./playlist-limits";
import { createQrMatrix } from "../../shared-js/qr-matrix";
import { resolveDisplayMac } from "./device-mac";
import {
  buildXtreamAccountUrl,
  buildXtreamApiUrl,
  buildXtreamStreamUrl,
  parseM3u,
  parseXtreamAccountStatus,
  parseXtreamSeriesEpisodes,
  parseXtreamVodInfo,
  xtreamAccountError,
  parseXmltvNowNext,
  parseXmltvSchedule,
  filterAdultContent,
  isAdultContent,
  buildProfileLibraryKey,
  createParentalPinRecord,
  createProfileId,
  DEFAULT_PROFILE,
  isKidsProfile as profileIsKids,
  isValidParentalPin,
  MAX_PROFILES,
  migrateLegacyProfiles,
  parseParentalPinRecord,
  parseProfileList,
  parseSavedSources,
  parseSourceBackup,
  serializeSourceBackup,
  serializeProfileList,
  UI_LANGUAGE_STORAGE_KEY,
  normalizeUiLanguage,
  uiText,
  serializeSavedSources,
  upsertSavedSource,
  validatedProfileName,
  validatedSourceName,
  verifyParentalPin,
  canRetryPlayback,
  playbackRetryDelayMs,
  shouldRetryPlayback,
  playbackAllowed,
  type SavedSourceRecord,
  type ProfileId,
  type TvProfile,
  type PlaylistChannel,
  type XmltvNowNext,
  type XmltvProgramme,
  type XtreamCredentials,
} from "@drift/web-tv-core";

interface XtreamLiveStream {
  stream_id: number | string;
  name: string;
  stream_icon?: string | null;
  category_name?: string | null;
  category_id?: number | string | null;
  epg_channel_id?: string | null;
  container_extension?: string | null;
}

interface XtreamVodStream { stream_id: number | string; name: string; stream_icon?: string | null; category_id?: number | string | null; container_extension?: string | null; }
interface XtreamSeriesRow { series_id: number | string; name: string; cover?: string | null; category_id?: number | string | null; }
interface XtreamCategory { category_id: number | string; category_name: string; }
type SourceMode = "m3u" | "xtream";
const PLAYLIST_DOWNLOAD_TIMEOUT_MS = 30_000;
const PROVIDER_REQUEST_TIMEOUT_MS = 30_000;

/** Bound provider API requests, including response-body parsing, on unreliable TV networks. */
async function fetchProviderJson<T>(url: string, operation: string, language: string): Promise<T> {
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), PROVIDER_REQUEST_TIMEOUT_MS);
  try {
    const response = await fetch(url, { signal: controller.signal });
    if (!response.ok) {
      throw new Error(uiText(language, "requestFailed", { operation, status: response.status }));
    }
    return await response.json() as T;
  } catch (reason) {
    if (reason instanceof Error && reason.name === "AbortError") {
      throw new Error(uiText(language, "requestTimedOut", { operation }));
    }
    throw reason;
  } finally {
    clearTimeout(timeout);
  }
}

function downloadPlaylistText(
  url: string,
  language: string,
  onProgress?: (loaded: number, total: number) => void,
  registerAbort?: (abort: () => void) => void,
): Promise<string> {
  return new Promise((resolve, reject) => {
    const request = new XMLHttpRequest();
    let settled = false;
    registerAbort?.(() => request.abort());

    const fail = (message: string) => {
      if (settled) return;
      settled = true;
      request.abort();
      reject(new Error(message));
    };

    request.open("GET", url, true);
    request.timeout = PLAYLIST_DOWNLOAD_TIMEOUT_MS;
    request.onprogress = (event) => {
      if (event.loaded > MAX_PLAYLIST_BYTES) {
        fail(uiText(language, "playlistTooLarge"));
        return;
      }
      onProgress?.(event.loaded, event.lengthComputable ? event.total : 0);
    };
    request.onload = () => {
      if (settled) return;
      if (request.status < 200 || request.status >= 300) {
        settled = true;
        reject(new Error(uiText(language, "playlistHttpFailed", { status: request.status })));
        return;
      }
      const text = request.responseText || "";
      if (exceedsPlaylistByteLimit(text)) {
        settled = true;
        reject(new Error(uiText(language, "playlistTooLarge")));
        return;
      }
      settled = true;
      resolve(text);
    };
    request.onerror = () => {
      if (settled) return;
      settled = true;
      reject(new Error(uiText(language, "playlistDownloadFailed")));
    };
    request.ontimeout = () => {
      if (settled) return;
      settled = true;
      reject(new Error(uiText(language, "playlistTimedOut")));
    };
    request.onabort = () => {
      if (settled) return;
      settled = true;
      reject(new Error(uiText(language, "playlistCancelled")));
    };
    request.send();
  });
}

type CatalogueMode = "TV" | "MOVIE" | "SERIES";

function parseSubtitleTimestamp(raw: string): number | null {
  const cleaned = raw.trim().replace(",", ".").split(" ")[0] ?? "";
  const parts = cleaned.split(":");
  if (parts.length !== 2 && parts.length !== 3) return null;
  const seconds = Number(parts[parts.length - 1]);
  const minutes = Number(parts[parts.length - 2]);
  const hours = parts.length === 3 ? Number(parts[0]) : 0;
  if (![seconds, minutes, hours].every((value) => Number.isFinite(value) && value >= 0)) return null;
  return hours * 3600 + minutes * 60 + seconds;
}

function parseSubtitleCues(raw: string): Array<{ start: number; end: number; text: string }> {
  const blocks = raw.replace(/\r/g, "").split(/\n\s*\n/);
  const cues: Array<{ start: number; end: number; text: string }> = [];
  for (const block of blocks) {
    const lines = block.split("\n").map((line) => line.trim()).filter(Boolean);
    const timeIndex = lines.findIndex((line) => line.includes("-->"));
    if (timeIndex < 0) continue;
    const [startRaw, endRaw] = (lines[timeIndex] ?? "").split("-->");
    const start = parseSubtitleTimestamp(startRaw ?? "");
    const end = parseSubtitleTimestamp(endRaw ?? "");
    const text = lines.filter((_, index) => index !== timeIndex && !/^\d+$/.test(lines[index] ?? "") && lines[index] !== "WEBVTT").join("\n");
    if (start === null || end === null || end <= start || !text) continue;
    cues.push({ start, end, text });
  }
  return cues;
}

function formatPlaybackTime(seconds: number): string {
  if (!Number.isFinite(seconds) || seconds < 0) return "00:00";
  const total = Math.floor(seconds);
  const hours = Math.floor(total / 3600);
  const minutes = Math.floor((total % 3600) / 60);
  const remaining = total % 60;
  return hours > 0
    ? `${hours}:${String(minutes).padStart(2, "0")}:${String(remaining).padStart(2, "0")}`
    : `${String(minutes).padStart(2, "0")}:${String(remaining).padStart(2, "0")}`;
}
type LibraryFilter = "ALL" | "FAVOURITES" | "RECENT" | "CONTINUE";
type PendingAdaptivePlayback = {
  channel: PlaylistChannel;
  generation: number;
  resumeSeconds: number;
  type: AdaptiveStreamType;
  started: boolean;
};

function makeSourceScope(identity: string): string {
  let first = 0x811c9dc5;
  let second = 0x9e3779b9;
  for (let index = 0; index < identity.length; index += 1) {
    const code = identity.charCodeAt(index);
    first = Math.imul(first ^ code, 0x01000193);
    second = Math.imul(second ^ code, 0x85ebca6b);
  }
  return (first >>> 0).toString(16) + (second >>> 0).toString(16);
}

function parseStoredIds(value: string | null): string[] {
  if (!value) return [];
  try {
    const parsed: unknown = JSON.parse(value);
    return Array.isArray(parsed)
      ? parsed.filter((item): item is string => typeof item === "string").slice(0, 1000)
      : [];
  } catch { return []; }
}

function parseStoredProgress(value: string | null): Record<string, number> {
  if (!value) return {};
  try {
    const parsed: unknown = JSON.parse(value);
    if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) return {};
    return Object.fromEntries(Object.entries(parsed).filter((entry): entry is [string, number] =>
      typeof entry[1] === "number" && Number.isFinite(entry[1]) && entry[1] > 0,
    ));
  } catch { return {}; }
}

const vegaSecretStore: VegaSecretStore = {
  getItem: (key) => AsyncStorage.getItem(key),
  setItem: (key, value) => AsyncStorage.setItem(key, value),
  removeItem: (key) => AsyncStorage.removeItem(key),
};

async function writeVegaXtreamPassword(accountKey: string, username: string, password: string): Promise<void> {
  await writeProtectedSecret(
    vegaSecretStore,
    `drift:xtream:${accountKey}`,
    JSON.stringify({ username, password }),
  );
}

async function restoreVegaXtreamPassword(accountKey: string): Promise<string | null> {
  const raw = await readProtectedSecret(vegaSecretStore, `drift:xtream:${accountKey}`);
  if (!raw) return null;
  const saved = JSON.parse(raw) as { password?: string };
  return saved.password ?? null;
}

async function deleteVegaXtreamPassword(accountKey: string): Promise<void> {
  await removeProtectedSecret(vegaSecretStore, `drift:xtream:${accountKey}`);
}

export default function App() {
  const [mode, setMode] = useState<SourceMode>("m3u");
  const [playlistUrl, setPlaylistUrl] = useState("");
  const [xmltvUrl, setXmltvUrl] = useState("");
  const [server, setServer] = useState("");
  const [username, setUsername] = useState("");
  const [password, setPassword] = useState("");
  const [channels, setChannels] = useState<PlaylistChannel[]>([]);
  const [guideByChannel, setGuideByChannel] = useState<Map<string, XmltvNowNext>>(new Map());
  const [scheduleByChannel, setScheduleByChannel] = useState<Map<string, XmltvProgramme[]>>(new Map());
  const [guideChannelId, setGuideChannelId] = useState<string | null>(null);
  const [searchHistory, setSearchHistory] = useState<string[]>([]);
  const [autoRefreshEnabled, setAutoRefreshEnabled] = useState(false);
  const [subtitleCues, setSubtitleCues] = useState<Array<{ start: number; end: number; text: string }>>([]);
  const [credentials, setCredentials] = useState<XtreamCredentials | null>(null);
  const [catalogueMode, setCatalogueMode] = useState<CatalogueMode>("TV");
  const [showHome, setShowHome] = useState(true);
  const [showSourceForm, setShowSourceForm] = useState(false);
  const [radiosOnly, setRadiosOnly] = useState(false);
  const [selectedSeries, setSelectedSeries] = useState<PlaylistChannel | null>(null);
  const [seriesEpisodes, setSeriesEpisodes] = useState<PlaylistChannel[]>([]);
  const [query, setQuery] = useState("");
  const [selectedCategory, setSelectedCategory] = useState("All");
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState("");
  const [selectedChannel, setSelectedChannel] = useState<PlaylistChannel | null>(null);
  const [previewPlayback, setPreviewPlayback] = useState(false);
  const [playerReady, setPlayerReady] = useState(false);
  const [focusedChannelId, setFocusedChannelId] = useState<string | null>(null);
  const [isPaused, setIsPaused] = useState(false);
  const [playbackRate, setPlaybackRate] = useState(1);
  const [playbackPosition, setPlaybackPosition] = useState(0);
  const [playbackDuration, setPlaybackDuration] = useState(0);
  const [favoriteIds, setFavoriteIds] = useState<string[]>([]);
  const [recentIds, setRecentIds] = useState<string[]>([]);
  const [watchProgress, setWatchProgress] = useState<Record<string, number>>({});
  const [profiles, setProfiles] = useState<TvProfile[]>([DEFAULT_PROFILE]);
  const [profileName, setProfileName] = useState("");
  const [activeProfileId, setActiveProfileId] = useState<ProfileId>("default");
  const [profileReady, setProfileReady] = useState(false);
  const [kidsPin, setKidsPin] = useState("");
  const [kidsPinVisible, setKidsPinVisible] = useState(false);
  const [pendingKidsProfile, setPendingKidsProfile] = useState<ProfileId | null>(null);
  const [pendingKidsDisable, setPendingKidsDisable] = useState(false);
  const [pendingKidsDelete, setPendingKidsDelete] = useState(false);
  const [savingKidsPin, setSavingKidsPin] = useState(false);
  const [savedSources, setSavedSources] = useState<SavedSourceRecord[]>([]);
  const [sourceName, setSourceName] = useState("");
  const [selectedSavedSourceId, setSelectedSavedSourceId] = useState("");
  const [libraryFilter, setLibraryFilter] = useState<LibraryFilter>("ALL");
  const [videoScalingMode, setVideoScalingMode] = useState<"fit" | "fill" | "strech">("fit");
  const [audioTrackIndex, setAudioTrackIndex] = useState(0);
  const [subtitleTrackIndex, setSubtitleTrackIndex] = useState(-1);
  const [premiumVisible, setPremiumVisible] = useState(false);
  const [premiumDeviceCode, setPremiumDeviceCode] = useState("");
  const [displayMac, setDisplayMac] = useState("");
  const [premiumStatus, setPremiumStatus] = useState("");
  const [premiumUrl, setPremiumUrl] = useState("");
  const [premiumQrMatrix, setPremiumQrMatrix] = useState<boolean[][]>([]);
  const [premiumBusy, setPremiumBusy] = useState(false);
  const [helpVisible, setHelpVisible] = useState(false);
  const [languageVisible, setLanguageVisible] = useState(false);
  const [exitVisible, setExitVisible] = useState(false);
  const [settingsVisible, setSettingsVisible] = useState(false);
  const [selectedMovie, setSelectedMovie] = useState<PlaylistChannel | null>(null);
  const [moviePlot, setMoviePlot] = useState("");
  const [movieMeta, setMovieMeta] = useState("");
  const [movieTrailer, setMovieTrailer] = useState("");
  const [continueItem, setContinueItem] = useState<PlaylistChannel | null>(null);
  const [playerRailTip, setPlayerRailTip] = useState("");
  const [loadingCopy, setLoadingCopy] = useState("Downloading the list …");
  const [loadingPercent, setLoadingPercent] = useState<number | null>(null);
  const [settingsQrMatrix, setSettingsQrMatrix] = useState<boolean[][]>([]);
  const [playLastChannel, setPlayLastChannel] = useState(false);
  const [backupText, setBackupText] = useState("");
  const [uiLanguage, setUiLanguage] = useState("en");
  const [subtitleUrl, setSubtitleUrl] = useState("");
  const [externalSubtitle, setExternalSubtitle] = useState("");
  const licensingClient = useMemo(() => new VegaLicensingClient(), []);
  const playerRef = useRef<VideoPlayer | null>(null);
  const shakaPlayerRef = useRef<ShakaPlayer | null>(null);
  const adaptiveDestroyPromiseRef = useRef<Promise<void>>(Promise.resolve());
  const pendingAdaptivePlaybackRef = useRef<PendingAdaptivePlayback | null>(null);
  const surfaceViewHandleRef = useRef<string | null>(null);
  const captionViewHandleRef = useRef<string | null>(null);
  const activeSourceScopeRef = useRef("");
  const activeProfileIdRef = useRef<ProfileId>("default");
  const watchProgressRef = useRef<Record<string, number>>({});
  const activePlaybackIdRef = useRef<string | null>(null);
  const playbackGenerationRef = useRef(0);
  const playbackRetryAttemptRef = useRef(0);
  const seriesRequestGenerationRef = useRef(new RequestGeneration());
  const progressTimerRef = useRef<ReturnType<typeof setInterval> | null>(null);
  const profileLoadGenerationRef = useRef(0);
  const catalogueLoadGenerationRef = useRef(0);
  const catalogueAbortRef = useRef<(() => void) | null>(null);

  function beginCatalogueLoad(copy: string): number {
    catalogueLoadGenerationRef.current += 1;
    setLoadingCopy(copy);
    setLoadingPercent(null);
    setLoading(true);
    return catalogueLoadGenerationRef.current;
  }

  function cancelCatalogueLoad() {
    catalogueLoadGenerationRef.current += 1;
    catalogueAbortRef.current?.();
    catalogueAbortRef.current = null;
    setLoading(false);
    setLoadingPercent(null);
  }

  const initializePlayer = useCallback(async () => {
    if (playerRef.current) return;
    const player = new VideoPlayer();
    try {
      await player.initialize();
      playerRef.current = player;
      Object.assign(globalThis as any, { gmedia: player });
      setPlayerReady(true);
    } catch (reason) {
      await player.deinitialize().catch(() => undefined);
      setError(reason instanceof Error ? reason.message : uiText(uiLanguage, "playerInitFailed"));
    }
  }, [uiLanguage]);

  const deinitializePlayer = useCallback(async () => {
    playbackGenerationRef.current += 1;
    pendingAdaptivePlaybackRef.current = null;
    await destroyAdaptivePlayer();
    const player = playerRef.current;
    const surfaceHandle = surfaceViewHandleRef.current;
    if (surfaceHandle) player?.clearSurfaceHandle(surfaceHandle);
    playerRef.current = null;
    surfaceViewHandleRef.current = null;
    captionViewHandleRef.current = null;
    Object.assign(globalThis as any, { gmedia: null });
    setPlayerReady(false);
    if (player) {
      try {
        player.pause();
        await player.deinitialize();
      } catch {
        // Media resources must be released when Vega backgrounds the app.
      }
    }
  }, []);

  useEffect(() => {
    void initializePlayer();
    if (licensingClient.isConfigured) {
      void licensingClient.register().then((device) => {
        setPremiumDeviceCode(device.deviceId);
        void resolveDisplayMac(device.deviceId).then(setDisplayMac).catch(() => undefined);
        void licensingClient.refreshEntitlementSnapshot().catch(() => undefined);
      }).catch(() => {
        void resolveDisplayMac("DRIFT").then(setDisplayMac).catch(() => undefined);
      });
    } else {
      void resolveDisplayMac("DRIFT").then(setDisplayMac).catch(() => undefined);
    }
    void Promise.all([
      AsyncStorage.getItem("drift:active-profile"),
      AsyncStorage.getItem("drift:profiles"),
      AsyncStorage.getItem("drift:saved-sources"),
      AsyncStorage.getItem(UI_LANGUAGE_STORAGE_KEY),
      AsyncStorage.getItem("drift:search-history"),
      AsyncStorage.getItem("drift:auto-refresh"),
      AsyncStorage.getItem("drift:play-last-channel"),
    ])
      .then(([activeValue, storedProfiles, storedSources, storedLanguage, storedHistory, storedRefresh, storedPlayLast]) => {
        setUiLanguage(normalizeUiLanguage(storedLanguage));
        setPlayLastChannel(storedPlayLast === "on");
        try {
          const parsedHistory = storedHistory ? JSON.parse(storedHistory) : [];
          if (Array.isArray(parsedHistory)) setSearchHistory(parsedHistory.filter((item) => typeof item === "string").slice(0, 8));
        } catch {
          setSearchHistory([]);
        }
        setAutoRefreshEnabled(storedRefresh === "on");
        const restoredSources = parseSavedSources(storedSources);
        setSavedSources(restoredSources);
        const lastSource = restoredSources[0];
        if (lastSource) {
          setSelectedSavedSourceId(lastSource.id);
          setSourceName(lastSource.name);
          setMode(lastSource.type);
          if (lastSource.type === "m3u") setPlaylistUrl(lastSource.playlistUrl ?? "");
          else {
            setServer(lastSource.host ?? "");
            setUsername(lastSource.username ?? "");
          }
          if (lastSource.xmltvUrl) setXmltvUrl(lastSource.xmltvUrl);
        }
        const restoredProfiles = migrateLegacyProfiles(activeValue, parseProfileList(storedProfiles));
        const profile: ProfileId = restoredProfiles.some((item) => item.id === activeValue)
          ? (activeValue as string)
          : DEFAULT_PROFILE.id;
        setProfiles(restoredProfiles);
        activeProfileIdRef.current = profile;
        setActiveProfileId(profile);
        void AsyncStorage.setItem("drift:profiles", serializeProfileList(restoredProfiles));
      })
      .catch(() => setError(uiText(uiLanguage, "profileRestoreFailed")))
      .finally(() => setProfileReady(true));
    const subscription = AppState.addEventListener("change", (state) => {
      if (state === "active") {
        void initializePlayer();
      } else {
        stopPlayback();
        seriesRequestGenerationRef.current.invalidate();
        setSelectedSeries(null);
        setSeriesEpisodes([]);
        void deinitializePlayer();
      }
    });
    return () => {
      saveCurrentWatchProgress();
      clearProgressTimer();
      subscription.remove();
      void deinitializePlayer();
    };
  }, [deinitializePlayer, initializePlayer]);

  useEffect(() => {
    if (!selectedChannel || !playerReady) return;
    const timer = setInterval(() => {
      const player = playerRef.current;
      if (!player) return;
      setPlaybackPosition(Number.isFinite(player.currentTime) ? player.currentTime : 0);
      setPlaybackDuration(Number.isFinite(player.duration) ? player.duration : 0);
      setIsPaused(player.paused);
    }, 1000);
    return () => clearInterval(timer);
  }, [selectedChannel?.id, playerReady]);

  useEffect(() => {
    if (!subtitleCues.length) {
      setExternalSubtitle("");
      return;
    }
    const cue = subtitleCues.find((item) => playbackPosition >= item.start && playbackPosition < item.end);
    setExternalSubtitle(cue?.text ?? "");
  }, [playbackPosition, subtitleCues]);

  useEffect(() => {
    if (!autoRefreshEnabled || channels.length === 0) return;
    const timer = setInterval(() => {
      void connectSource();
    }, 6 * 60 * 60 * 1000);
    return () => clearInterval(timer);
  }, [autoRefreshEnabled, channels.length]);

  useEffect(() => {
    const subscription = BackHandler.addEventListener("hardwareBackPress", () => {
      if (selectedChannel) {
        stopPlayback();
        return true;
      }
      if (continueItem) {
        setContinueItem(null);
        return true;
      }
      if (selectedMovie) {
        setSelectedMovie(null);
        return true;
      }
      if (selectedSeries) {
        seriesRequestGenerationRef.current.invalidate();
        setSelectedSeries(null);
        setSeriesEpisodes([]);
        return true;
      }
      if (loading) {
        cancelCatalogueLoad();
        return true;
      }
      if (exitVisible) {
        setExitVisible(false);
        return true;
      }
      if (languageVisible) {
        setLanguageVisible(false);
        return true;
      }
      if (settingsVisible) {
        setSettingsVisible(false);
        return true;
      }
      if (helpVisible) {
        setHelpVisible(false);
        return true;
      }
      if (premiumVisible) {
        setPremiumVisible(false);
        return true;
      }
      if (!showHome && channels.length > 0) {
        setShowHome(true);
        return true;
      }
      if (showHome && channels.length > 0) {
        setExitVisible(true);
        return true;
      }
      return false;
    });
    return () => subscription.remove();
  }, [selectedChannel, selectedSeries, loading, exitVisible, languageVisible, settingsVisible, helpVisible, premiumVisible, showHome, channels.length]);

  const isKidsProfile = profileIsKids(profiles, activeProfileId);

  const categories = useMemo(() => {
    const visible = filterAdultContent(
      channels,
      isKidsProfile,
      (channel) => channel.name,
      (channel) => channel.groupTitle,
    );
    const sectionChannels = visible.filter((channel) => {
      const haystack = `${channel.name} ${channel.groupTitle ?? ""}`.toLocaleLowerCase();
      const radio = haystack.includes("radio") || haystack.includes("ραδι") || haystack.includes("radyo");
      if (radiosOnly) return radio;
      if (catalogueMode === "MOVIE") return channel.type === "MOVIE";
      if (catalogueMode === "SERIES") return channel.type === "SERIES";
      return channel.type === "TV" && !radio;
    });
    return ["All", ...Array.from(new Set(sectionChannels.map((channel) => channel.groupTitle?.trim()).filter((value): value is string => Boolean(value))))].sort((a, b) => a === "All" ? -1 : b === "All" ? 1 : a.localeCompare(b));
  }, [channels, isKidsProfile, catalogueMode, radiosOnly]);

  const visibleChannels = useMemo(() => {
    const normalized = query.trim().toLocaleLowerCase();
    const allowedChannels = filterAdultContent(
      channels,
      isKidsProfile,
      (channel) => channel.name,
      (channel) => channel.groupTitle,
    );
    const filtered = allowedChannels.filter((channel) => {
      const category = channel.groupTitle?.trim() || "";
      const matchesLibrary = libraryFilter === "ALL" ||
        (libraryFilter === "FAVOURITES" && favoriteIds.includes(channel.id)) ||
        (libraryFilter === "RECENT" && recentIds.includes(channel.id)) ||
        (libraryFilter === "CONTINUE" && watchProgress[channel.id] !== undefined);
      const haystack = `${channel.name} ${category}`.toLocaleLowerCase();
      const radio = haystack.includes("radio") || haystack.includes("ραδι") || haystack.includes("radyo");
      const matchesSection = radiosOnly
        ? radio
        : catalogueMode === "MOVIE"
          ? channel.type === "MOVIE"
          : catalogueMode === "SERIES"
            ? channel.type === "SERIES"
            : channel.type === "TV" && !radio;
      return matchesLibrary &&
        matchesSection &&
        (selectedCategory === "All" || category === selectedCategory) &&
        (!normalized ||
          channel.name.toLocaleLowerCase().includes(normalized) ||
          category.toLocaleLowerCase().includes(normalized));
    });
    if (libraryFilter === "RECENT") {
      filtered.sort((left, right) => recentIds.indexOf(left.id) - recentIds.indexOf(right.id));
    }
    return filtered;
  }, [channels, query, selectedCategory, libraryFilter, favoriteIds, recentIds, watchProgress, isKidsProfile, radiosOnly, catalogueMode]);

  async function loadXmltvGuide(): Promise<void> {
    const url = xmltvUrl.trim();
    if (!url) {
      setGuideByChannel(new Map());
      return;
    }
    const validationError = validateM3uSourceUrl(url, uiLanguage);
    if (validationError) {
      setError(uiText(uiLanguage, "guideUrlInvalid", { detail: validationError }));
      return;
    }
    try {
      const xml = await downloadPlaylistText(url, uiLanguage);
      const parsed = parseXmltvNowNext(xml);
      setGuideByChannel(parsed);
      setScheduleByChannel(parseXmltvSchedule(xml));
      if (parsed.size === 0) setError(uiText(uiLanguage, "guideNoProgrammes"));
    } catch (reason) {
      setGuideByChannel(new Map());
      setScheduleByChannel(new Map());
      setError(reason instanceof Error ? uiText(uiLanguage, "guideUnavailableDetail", { detail: reason.message }) : uiText(uiLanguage, "guideUnavailable"));
    }
  }

  async function testSourceConnection(): Promise<void> {
    setError("");
    try {
      if (mode === "m3u") {
        const url = playlistUrl.trim();
        const validationError = validateM3uSourceUrl(url, uiLanguage);
        if (validationError) throw new Error(validationError);
        const parsed = parseM3u(await downloadPlaylistText(url, uiLanguage));
        if (parsed.length === 0) throw new Error(uiText(uiLanguage, "noPlaylistChannels"));
        setError(uiText(uiLanguage, "connectionEntries", { count: parsed.length }));
      } else {
        const credentials: XtreamCredentials = { host: server.trim(), username: username.trim(), password };
        if (!credentials.host || !credentials.username || !credentials.password) {
          throw new Error(uiText(uiLanguage, "needXtreamFields"));
        }
        const validationError = validateXtreamServerUrl(credentials.host, uiLanguage);
        if (validationError) throw new Error(validationError);
        const rows = await fetchProviderJson<unknown[]>(
          buildXtreamApiUrl(credentials, "get_live_streams").toString(),
          uiText(uiLanguage, "liveRequest"),
          uiLanguage,
        );
        setError(uiText(uiLanguage, "connectionLiveCount", { count: rows.length }));
      }
    } catch (reason) {
      setError(reason instanceof Error ? reason.message : uiText(uiLanguage, "connectionTestFailed"));
    }
  }

  function rememberSearch(value: string): void {
    const queryValue = value.trim();
    if (!queryValue) return;
    const next = [queryValue, ...searchHistory.filter((item) => item.toLocaleLowerCase() !== queryValue.toLocaleLowerCase())].slice(0, 8);
    setSearchHistory(next);
    void AsyncStorage.setItem("drift:search-history", JSON.stringify(next));
  }

  function applySavedSource(source: SavedSourceRecord): void {
    setSelectedSavedSourceId(source.id);
    setSourceName(source.name);
    setMode(source.type);
    if (source.type === "m3u") {
      setPlaylistUrl(source.playlistUrl ?? "");
    } else {
      setServer(source.host ?? "");
      setUsername(source.username ?? "");
      setPassword("");
      if (source.accountKey) {
        void restoreVegaXtreamPassword(source.accountKey).then((savedPassword) => {
          if (savedPassword) setPassword(savedPassword);
        }).catch(() => {
          setError(uiText(uiLanguage, "xtreamPasswordRestoreFailed"));
        });
      }
    }
    setXmltvUrl(source.xmltvUrl ?? "");
  }

  async function rememberSavedSource(input: {
    type: "m3u" | "xtream";
    playlistUrl?: string;
    host?: string;
    username?: string;
    password?: string;
  }): Promise<void> {
    const existing = savedSources.find((source) => {
      if (input.type === "m3u") return source.type === "m3u" && source.playlistUrl === input.playlistUrl;
      return source.type === "xtream"
        && source.host?.toLowerCase() === input.host?.toLowerCase()
        && source.username === input.username;
    });
    const typedName = validatedSourceName(sourceName);
    const fallbackName = input.type === "m3u"
      ? (input.playlistUrl ?? uiText(uiLanguage, "playlistFallback"))
      : (input.username || input.host || uiText(uiLanguage, "xtreamFallback"));
    const accountKey = input.type === "xtream"
      ? (existing?.accountKey ?? `xt${Date.now().toString(16)}`)
      : undefined;
    if (input.type === "xtream" && input.password && accountKey) {
      await writeVegaXtreamPassword(accountKey, input.username ?? "", input.password);
    }
    const record: SavedSourceRecord = {
      id: existing?.id ?? `s${Date.now().toString(16)}`,
      name: typedName ?? validatedSourceName(fallbackName.slice(0, 24)) ?? uiText(uiLanguage, "sourceFallback"),
      type: input.type,
      playlistUrl: input.playlistUrl,
      host: input.host,
      username: input.username,
      xmltvUrl: xmltvUrl.trim() || undefined,
      accountKey,
    };
    const next = upsertSavedSource(savedSources, record);
    setSavedSources(next);
    setSelectedSavedSourceId(record.id);
    setSourceName(record.name);
    await AsyncStorage.setItem("drift:saved-sources", serializeSavedSources(next));
  }

  async function forgetSelectedSavedSource(): Promise<void> {
    if (!selectedSavedSourceId) return;
    const selected = savedSources.find((source) => source.id === selectedSavedSourceId);
    if (selected?.accountKey) await deleteVegaXtreamPassword(selected.accountKey);
    const next = savedSources.filter((source) => source.id !== selectedSavedSourceId);
    setSavedSources(next);
    setSelectedSavedSourceId("");
    await AsyncStorage.setItem("drift:saved-sources", serializeSavedSources(next));
  }

  async function connectSource() {
    if (loading) return;
    const generation = beginCatalogueLoad("Downloading the list …");
    setError("");
    setGuideByChannel(new Map());
    setScheduleByChannel(new Map());
    try {
      let sourceIdentity = "";
      let loadedChannels: PlaylistChannel[] = [];
      if (mode === "m3u") {
        const url = playlistUrl.trim();
        sourceIdentity = "m3u:" + url;
        // React Native's Vega runtime does not expose the browser URL type.
        // Validate the scheme without relying on DOM URL typings.
        const validationError = validateM3uSourceUrl(url, uiLanguage);
        if (validationError) throw new Error(validationError);
        const playlistText = await downloadPlaylistText(
          url,
          uiLanguage,
          (loaded, total) => {
            if (generation !== catalogueLoadGenerationRef.current) return;
            if (total > 0) {
              const percent = Math.min(99, Math.round((loaded / total) * 100));
              setLoadingPercent(percent);
              setLoadingCopy("Downloading the list … " + percent + "%");
            } else if (loaded > 0) {
              setLoadingPercent(null);
              setLoadingCopy("Downloading the list … " + Math.round(loaded / 1024) + " KB");
            }
          },
          (abort) => {
            catalogueAbortRef.current = abort;
          },
        );
        if (generation !== catalogueLoadGenerationRef.current) return;
        setLoadingCopy("Reading the list …");
        setLoadingPercent(null);
        const parsed = parseM3u(playlistText);
        if (parsed.length === 0) throw new Error(uiText(uiLanguage, "noPlaylistChannels"));
        if (generation !== catalogueLoadGenerationRef.current) return;
        setLoadingCopy("Organising the list…");
        loadedChannels = parsed;
        setChannels(parsed);
        setCredentials(null);
        setCatalogueMode("TV");
        await rememberSavedSource({ type: "m3u", playlistUrl: url });
        await loadXmltvGuide();
      } else {
        const credentials: XtreamCredentials = {
          host: server.trim(),
          username: username.trim(),
          password,
        };
        if (!credentials.host || !credentials.username || !credentials.password) {
          throw new Error(uiText(uiLanguage, "needXtreamFields"));
        }
        const validationError = validateXtreamServerUrl(credentials.host, uiLanguage);
        if (validationError) throw new Error(validationError);
        sourceIdentity = "xtream:" + credentials.host.toLowerCase() + ":" + credentials.username.toLowerCase();
        setCredentials(credentials);
        setCatalogueMode("TV");
        const account = await fetchProviderJson<unknown>(
          buildXtreamAccountUrl(credentials).toString(),
          uiText(uiLanguage, "providerRequest"),
          uiLanguage,
        );
        const accountError = xtreamAccountError(parseXtreamAccountStatus(account));
        if (accountError) throw new Error(accountError);
        const [rows, liveCategories] = await Promise.all([
          fetchProviderJson<XtreamLiveStream[]>(
            buildXtreamApiUrl(credentials, "get_live_streams").toString(),
            uiText(uiLanguage, "liveRequest"),
            uiLanguage,
          ),
          fetchProviderJson<XtreamCategory[]>(
            buildXtreamApiUrl(credentials, "get_live_categories").toString(),
            uiText(uiLanguage, "categoryRequest"),
            uiLanguage,
          ).catch(() => [] as XtreamCategory[]),
        ]);
        const liveCategoryNames = new Map(liveCategories.map((item) => [String(item.category_id), item.category_name]));
        const parsed = rows.map((row) => {
          const id = String(row.stream_id);
          return {
            id: `xt-live:${id}`,
            name: row.name || uiText(uiLanguage, "unnamedChannel", { id }),
            logoUrl: row.stream_icon || null,
            groupTitle: row.category_name || (row.category_id == null ? null : liveCategoryNames.get(String(row.category_id)) || null),
            streamUrl: buildXtreamStreamUrl(
              credentials,
              "live",
              `${id}.${row.container_extension || "ts"}`,
            ),
            epgChannelId: row.epg_channel_id || null,
            type: "TV" as const,
          };
        });
        if (parsed.length === 0) throw new Error(uiText(uiLanguage, "noLiveChannels"));
        loadedChannels = parsed;
        setChannels(parsed);
        await rememberSavedSource({
          type: "xtream",
          host: credentials.host,
          username: credentials.username,
          password: credentials.password,
        });
        await loadXmltvGuide();
      }
      const scope = makeSourceScope(sourceIdentity);
      await loadLibraryForSource(scope);
      activeSourceScopeRef.current = scope;
      setLibraryFilter("ALL");
      seriesRequestGenerationRef.current.invalidate();
        setSelectedSeries(null);
      setSeriesEpisodes([]);
      setQuery("");
      setSelectedCategory("All");
      setShowHome(true);
      if (playLastChannel) {
        const storedRecent = await AsyncStorage.getItem(buildProfileLibraryKey("recent", scope, activeProfileId));
        const lastId = parseStoredIds(storedRecent)[0];
        const lastChannel = lastId ? loadedChannels.find((channel) => channel.id === lastId && channel.type === "TV") : undefined;
        if (lastChannel) void playChannel(lastChannel);
      }
    } catch (reason) {
      setError(reason instanceof Error ? reason.message : uiText(uiLanguage, "sourceLoadFailed"));
    } finally {
      setLoading(false);
    }
  }

  async function loadLibraryForSource(scope: string, profileId: ProfileId = activeProfileId): Promise<void> {
    const generation = ++profileLoadGenerationRef.current;
    try {
      const [storedFavourites, storedRecent, storedProgress] = await Promise.all([
        AsyncStorage.getItem(buildProfileLibraryKey("favourites", scope, profileId)),
        AsyncStorage.getItem(buildProfileLibraryKey("recent", scope, profileId)),
        AsyncStorage.getItem(buildProfileLibraryKey("progress", scope, profileId)),
      ]);
      if (generation !== profileLoadGenerationRef.current) return;
      const [favourites, recent, progress] = profileId === "default"
        ? await Promise.all([
          resolveLegacyLibraryValue("favourites", scope, storedFavourites),
          resolveLegacyLibraryValue("recent", scope, storedRecent),
          resolveLegacyLibraryValue("progress", scope, storedProgress),
        ])
        : [storedFavourites, storedRecent, storedProgress];
      if (generation !== profileLoadGenerationRef.current) return;
      const parsedProgress = parseStoredProgress(progress);
      setFavoriteIds(parseStoredIds(favourites));
      setRecentIds(parseStoredIds(recent));
      watchProgressRef.current = parsedProgress;
      setWatchProgress(parsedProgress);
    } catch {
      if (generation !== profileLoadGenerationRef.current) return;
      setFavoriteIds([]);
      setRecentIds([]);
      watchProgressRef.current = {};
      setWatchProgress({});
      setError(uiText(uiLanguage, "libraryLoadFailed"));
    }
  }

  async function persistLibraryValue(kind: "favourites" | "recent" | "progress", value: unknown): Promise<void> {
    const scope = activeSourceScopeRef.current;
    if (!scope) return;
    try {
      await AsyncStorage.setItem(buildProfileLibraryKey(kind, scope, activeProfileId), JSON.stringify(value));
    } catch {
      setError(uiText(uiLanguage, "librarySaveFailed"));
    }
  }

  async function resolveLegacyLibraryValue(
    kind: "favourites" | "recent" | "progress",
    scope: string,
    current: string | null,
  ): Promise<string | null> {
    if (current !== null) return current;
    try {
      const legacy = await AsyncStorage.getItem(`drift:${scope}:${kind}`);
      if (legacy !== null) {
        await AsyncStorage.setItem(buildProfileLibraryKey(kind, scope, "default"), legacy);
      }
      return legacy;
    } catch {
      setError(uiText(uiLanguage, "libraryMigrateFailed"));
      return current;
    }
  }

  async function switchProfile(profileId: ProfileId): Promise<void> {
    if (profileId === activeProfileId) return;
    if (isKidsProfile && !profileIsKids(profiles, profileId)) {
      const saved = parseParentalPinRecord(await AsyncStorage.getItem("drift:kids-pin"));
      if (!saved) {
        setSavingKidsPin(true);
        setKidsPinVisible(true);
        setPendingKidsProfile(null);
        setError(uiText(uiLanguage, "kidsPinRequiredLeave"));
        return;
      }
      setSavingKidsPin(false);
      setKidsPinVisible(true);
      setPendingKidsProfile(profileId);
      setKidsPin("");
      return;
    }
    await applyProfile(profileId);
  }

  async function applyProfile(profileId: ProfileId): Promise<void> {
    activeProfileIdRef.current = profileId;
    stopPlayback();
    seriesRequestGenerationRef.current.invalidate();
        setSelectedSeries(null);
    setSeriesEpisodes([]);
    setFavoriteIds([]);
    setRecentIds([]);
    watchProgressRef.current = {};
    setWatchProgress({});
    setActiveProfileId(profileId);
    setLibraryFilter("ALL");
    setSelectedCategory("All");
    setError("");
    try {
      await AsyncStorage.setItem("drift:active-profile", profileId);
      if (activeProfileIdRef.current !== profileId) {
        await AsyncStorage.setItem("drift:active-profile", activeProfileIdRef.current);
      }
    } catch {
      setError(uiText(uiLanguage, "profileSaveFailed"));
    }
    const scope = activeSourceScopeRef.current;
    if (scope && activeProfileIdRef.current === profileId) {
      await loadLibraryForSource(scope, profileId);
    }
  }

  async function submitKidsPin(): Promise<void> {
    const pin = kidsPin.trim();
    const saved = parseParentalPinRecord(await AsyncStorage.getItem("drift:kids-pin"));
    if (pendingKidsProfile) {
      if (!(await verifyParentalPin(pin, saved))) {
        setError(uiText(uiLanguage, "pinIncorrect"));
        return;
      }
      const next = pendingKidsProfile;
      const disableKids = pendingKidsDisable;
      const deleteKids = pendingKidsDelete;
      setPendingKidsProfile(null);
      setPendingKidsDisable(false);
      setPendingKidsDelete(false);
      setKidsPin("");
      setKidsPinVisible(false);
      if (disableKids) {
        const updated = profiles.map((profile) => profile.id === activeProfileId ? { ...profile, kids: false } : profile);
        setProfiles(updated);
        await AsyncStorage.setItem("drift:profiles", serializeProfileList(updated));
        return;
      }
      if (deleteKids) {
        const updated = profiles.filter((profile) => profile.id !== activeProfileId);
        setProfiles(updated);
        await AsyncStorage.setItem("drift:profiles", serializeProfileList(updated));
        await applyProfile(DEFAULT_PROFILE.id);
        return;
      }
      await applyProfile(next);
      return;
    }
    if (saved && savingKidsPin && !(await verifyParentalPin(pin, saved))) {
      setError(uiText(uiLanguage, "needCurrentPin"));
      return;
    }
    if (saved && savingKidsPin) {
      await AsyncStorage.removeItem("drift:kids-pin");
      setKidsPin("");
      setError(uiText(uiLanguage, "needNewPin"));
      return;
    }
    if (!isValidParentalPin(pin)) {
      setError(uiText(uiLanguage, "pinInvalid"));
      return;
    }
    await AsyncStorage.setItem("drift:kids-pin", JSON.stringify(await createParentalPinRecord(pin)));
    setKidsPin("");
    setKidsPinVisible(false);
    setSavingKidsPin(false);
    setError("");
  }

  function toggleFavorite(channelId: string): void {
    const next = favoriteIds.includes(channelId)
      ? favoriteIds.filter((id) => id !== channelId)
      : [...favoriteIds, channelId];
    setFavoriteIds(next);
    void persistLibraryValue("favourites", next);
  }

  function recordRecentlyWatched(channelId: string): void {
    const next = [channelId, ...recentIds.filter((id) => id !== channelId)].slice(0, 50);
    setRecentIds(next);
    void persistLibraryValue("recent", next);
  }

  function saveCurrentWatchProgress(): void {
    const player = playerRef.current;
    const channelId = activePlaybackIdRef.current;
    const scope = activeSourceScopeRef.current;
    if (!player || !channelId || !scope) return;
    const position = player.currentTime;
    const duration = player.duration;
    if (!Number.isFinite(position) || position < 30) return;
    const next = { ...watchProgressRef.current };
    if (Number.isFinite(duration) && duration > 0 && duration - position <= 60) {
      delete next[channelId];
    } else {
      next[channelId] = position;
    }
    watchProgressRef.current = next;
    setWatchProgress(next);
    void persistLibraryValue("progress", next);
  }

  function clearProgressTimer(): void {
    if (progressTimerRef.current !== null) clearInterval(progressTimerRef.current);
    progressTimerRef.current = null;
  }

  function destroyAdaptivePlayer(): Promise<void> {
    const active = shakaPlayerRef.current;
    shakaPlayerRef.current = null;
    if (active) {
      adaptiveDestroyPromiseRef.current = Promise.resolve(active.destroy())
        .then(() => undefined)
        .catch(() => undefined);
    }
    return adaptiveDestroyPromiseRef.current;
  }

  async function startPendingAdaptivePlayback(): Promise<void> {
    const pending = pendingAdaptivePlaybackRef.current;
    const video = playerRef.current;
    const surfaceHandle = surfaceViewHandleRef.current;
    const captionHandle = captionViewHandleRef.current;
    if (!pending || pending.started || !video || !surfaceHandle || !captionHandle) return;

    pending.started = true;
    try {
      await adaptiveDestroyPromiseRef.current;
      if (pending.generation !== playbackGenerationRef.current ||
          pendingAdaptivePlaybackRef.current !== pending) return;

      video.setSurfaceHandle(surfaceHandle);
      video.setCaptionViewHandle(captionHandle);
      Object.assign(globalThis as any, { gmedia: video });

      const settings: ShakaPlayerSettings = {
        secure: false,
        abrEnabled: true,
        abrMaxWidth: 3840,
        abrMaxHeight: 2160,
        startPosition: pending.resumeSeconds,
      };
      const adaptivePlayer = new ShakaPlayer(video, settings);
      shakaPlayerRef.current = adaptivePlayer;
      const content = {
        secure: "false",
        uri: pending.channel.streamUrl,
        drm_scheme: "",
        drm_license_uri: "",
        type: pending.type,
        container: pending.type === "HLS" ? "MPEG2TS" : "MP4",
        start_position: pending.resumeSeconds,
      };

      // Amazon's Vega sample enables sequence mode for HLS MPEG-TS playlists.
      // The Shaka wrapper creates its internal player synchronously before its
      // first await, so configure it immediately after starting the load.
      const loading = (adaptivePlayer as any).load(content, true) as Promise<void>;
      if (pending.type === "HLS") {
        (adaptivePlayer as any).player?.configure("manifest.hls.sequenceMode", true);
      }
      await loading;

      if (pending.generation !== playbackGenerationRef.current ||
          pendingAdaptivePlaybackRef.current !== pending) {
        await destroyAdaptivePlayer();
        return;
      }

      await video.play();
      if (pending.generation !== playbackGenerationRef.current ||
          pendingAdaptivePlaybackRef.current !== pending) return;

      pendingAdaptivePlaybackRef.current = null;
      setIsPaused(false);
      setPlaybackPosition(Number.isFinite(video.currentTime) ? video.currentTime : 0);
      setPlaybackDuration(Number.isFinite(video.duration) ? video.duration : 0);
      recordRecentlyWatched(pending.channel.id);
      activePlaybackIdRef.current = pending.channel.type === "TV" ? null : pending.channel.id;
      if (activePlaybackIdRef.current) {
        progressTimerRef.current = setInterval(saveCurrentWatchProgress, 10_000);
      }
    } catch (reason) {
      if (pending.generation === playbackGenerationRef.current) {
        pendingAdaptivePlaybackRef.current = null;
        if (shouldRetryPlayback(reason) && canRetryPlayback(playbackRetryAttemptRef.current)) {
          playbackRetryAttemptRef.current += 1;
          setError(uiText(uiLanguage, "retryingPlayback", { attempt: playbackRetryAttemptRef.current }));
          await destroyAdaptivePlayer();
          await new Promise<void>((resolve) => { setTimeout(() => resolve(), playbackRetryDelayMs(playbackRetryAttemptRef.current)); });
          if (pending.generation !== playbackGenerationRef.current) return;
          await playChannel(pending.channel, true);
          return;
        }
        setError(reason instanceof Error
          ? uiText(uiLanguage, "adaptiveFailedDetail", { detail: reason.message })
          : uiText(uiLanguage, "adaptiveFailed"));
      }
      await destroyAdaptivePlayer();
    }
  }

  function onSurfaceViewCreated(handle: string): void {
    surfaceViewHandleRef.current = handle;
    playerRef.current?.setSurfaceHandle(handle);
    void startPendingAdaptivePlayback();
  }

  function onSurfaceViewDestroyed(handle: string): void {
    if (surfaceViewHandleRef.current !== handle) return;
    surfaceViewHandleRef.current = null;
    captionViewHandleRef.current = null;
    playerRef.current?.clearSurfaceHandle(handle);
    void destroyAdaptivePlayer();
  }

  function onCaptionViewCreated(handle: string): void {
    captionViewHandleRef.current = handle;
    playerRef.current?.setCaptionViewHandle(handle);
    void startPendingAdaptivePlayback();
  }

  function stopPlayback(): void {
    playbackGenerationRef.current += 1;
    pendingAdaptivePlaybackRef.current = null;
    saveCurrentWatchProgress();
    clearProgressTimer();
    activePlaybackIdRef.current = null;
    const adaptive = shakaPlayerRef.current;
    if (adaptive) {
      void destroyAdaptivePlayer();
    } else {
      try {
        playerRef.current?.pause();
        if (playerRef.current) playerRef.current.src = "";
      } catch {
        // Ignore a stop request while the media player is releasing resources.
      }
    }
    const surfaceHandle = surfaceViewHandleRef.current;
    if (surfaceHandle) playerRef.current?.clearSurfaceHandle(surfaceHandle);
    surfaceViewHandleRef.current = null;
    captionViewHandleRef.current = null;
    setSelectedChannel(null);
    setPreviewPlayback(false);
    setIsPaused(true);
    setPlaybackPosition(0);
    setPlaybackDuration(0);
  }

  async function togglePlayback(): Promise<void> {
    const player = playerRef.current;
    if (!player || !selectedChannel) return;
    try {
      if (player.paused) {
        await player.play();
        setIsPaused(false);
      } else {
        player.pause();
        setIsPaused(true);
      }
    } catch (reason) {
      setError(reason instanceof Error ? reason.message : uiText(uiLanguage, "resumeFailed"));
    }
  }

  function cycleVideoScalingMode(): void {
    setVideoScalingMode((current) => current === "fit" ? "fill" : current === "fill" ? "strech" : "fit");
  }

  function cycleAudioTrack(): void {
    const tracks = playerRef.current?.audioTracks as unknown as ArrayLike<{ enabled: boolean }> | undefined;
    if (!tracks || tracks.length === 0) {
      setError(uiText(uiLanguage, "noAudioTracks"));
      return;
    }
    const next = (audioTrackIndex + 1) % tracks.length;
    for (let index = 0; index < tracks.length; index += 1) {
      const track = tracks[index];
      if (track) track.enabled = index === next;
    }
    setAudioTrackIndex(next);
  }

  function cycleSubtitleTrack(): void {
    const tracks = playerRef.current?.textTracks as unknown as ArrayLike<{ mode: string }> | undefined;
    if (!tracks || tracks.length === 0) {
      setError(uiText(uiLanguage, "noSubtitleTracks"));
      return;
    }
    const next = subtitleTrackIndex + 1 >= tracks.length ? -1 : subtitleTrackIndex + 1;
    for (let index = 0; index < tracks.length; index += 1) {
      const track = tracks[index];
      if (track) track.mode = next === index ? "showing" : "disabled";
    }
    setSubtitleTrackIndex(next);
  }

  function cyclePlaybackRate(): void {
    const rates = [0.75, 1, 1.25, 1.5, 2];
    const next = rates[(rates.indexOf(playbackRate) + 1) % rates.length] ?? 1;
    setPlaybackRate(next);
    const player = playerRef.current as (VideoPlayer & { playbackRate?: number }) | null;
    if (player) player.playbackRate = next;
  }

  function restartPlayback(): void {
    const player = playerRef.current;
    if (!player) return;
    try {
      player.currentTime = 0;
      void player.play();
      setIsPaused(false);
    } catch {
      setError(uiText(uiLanguage, "cannotRestart"));
    }
  }

  function stepLiveChannel(delta: number): void {
    if (!selectedChannel || selectedChannel.type !== "TV") return;
    const live = visibleChannels.filter((channel) => channel.type === "TV");
    const index = live.findIndex((channel) => channel.id === selectedChannel.id);
    if (index < 0 || live.length === 0) return;
    const next = live[(index + delta + live.length) % live.length];
    if (next) void playChannel(next);
  }

  function seekBy(seconds: number): void {
    const player = playerRef.current;
    if (!player || !Number.isFinite(player.duration) || player.duration <= 0) return;
    const target = Math.max(0, Math.min(player.duration - 1, player.currentTime + seconds));
    try {
      player.currentTime = target;
      setPlaybackPosition(target);
    } catch {
      setError(uiText(uiLanguage, "seekUnsupported"));
    }
  }

  async function loadXtreamCatalogue(mode: "MOVIE" | "SERIES") {
    if (!credentials || loading) return;
    setCatalogueMode(mode);
    setLoadingCopy("Getting categories…");
    setLoading(true);
    setError("");
    try {
      setLoadingCopy("Downloading the list …");
      const action = mode === "MOVIE" ? "get_vod_streams" : "get_series";
      const categoryAction = mode === "MOVIE" ? "get_vod_categories" : "get_series_categories";
      const [rows, categories] = await Promise.all([
        fetchProviderJson<Array<XtreamVodStream | XtreamSeriesRow>>(
          buildXtreamApiUrl(credentials, action).toString(),
          uiText(uiLanguage, mode === "MOVIE" ? "movieRequest" : "seriesRequest"),
          uiLanguage,
        ),
        fetchProviderJson<XtreamCategory[]>(
          buildXtreamApiUrl(credentials, categoryAction).toString(),
          uiText(uiLanguage, "categoryRequest"),
          uiLanguage,
        ).catch(() => []),
      ]);
      setLoadingCopy("Organising the list…");
      const names = new Map(categories.map((item) => [String(item.category_id), item.category_name]));
      const mapped: PlaylistChannel[] = rows.map((row) => {
        const vod = row as XtreamVodStream;
        const series = row as XtreamSeriesRow;
        const id = String(mode === "MOVIE" ? vod.stream_id : series.series_id);
        const categoryId = row.category_id == null ? null : String(row.category_id);
        const extension = vod.container_extension?.trim() || "mp4";
        return {
          id: (mode === "MOVIE" ? "xt-movie:" : "xt-series:") + id,
          name: row.name || uiText(uiLanguage, mode === "MOVIE" ? "unnamedMovie" : "unnamedSeries", { id }),
          logoUrl: mode === "MOVIE" ? vod.stream_icon || null : series.cover || null,
          groupTitle: categoryId ? names.get(categoryId) || null : null,
          streamUrl: mode === "MOVIE" ? buildXtreamStreamUrl(credentials, "movie", id + "." + extension) : "",
          epgChannelId: null,
          type: mode,
        };
      });
      if (mapped.length === 0) throw new Error(uiText(uiLanguage, mode === "MOVIE" ? "noMovies" : "noSeries"));
      setChannels(mapped);
      setCatalogueMode(mode);
      setQuery("");
      setSelectedCategory("All");
    } catch (reason) {
      setError(reason instanceof Error ? reason.message : uiText(uiLanguage, "catalogueLoadFailed"));
    } finally {
      setLoading(false);
    }
  }

  async function loadXtreamLive() {
    if (!credentials || loading) return;
    setLoadingCopy("Getting categories…");
    setLoading(true);
    setError("");
    try {
      const [rows, liveCategories] = await Promise.all([
        fetchProviderJson<XtreamLiveStream[]>(
          buildXtreamApiUrl(credentials, "get_live_streams").toString(),
          uiText(uiLanguage, "liveRequest"),
          uiLanguage,
        ),
        fetchProviderJson<XtreamCategory[]>(
          buildXtreamApiUrl(credentials, "get_live_categories").toString(),
          uiText(uiLanguage, "categoryRequest"),
          uiLanguage,
        ).catch(() => [] as XtreamCategory[]),
      ]);
      setLoadingCopy("Organising the list…");
      const liveCategoryNames = new Map(liveCategories.map((item) => [String(item.category_id), item.category_name]));
      const live = rows.map((row) => {
        const id = String(row.stream_id);
        return { id: "xt-live:" + id, name: row.name || uiText(uiLanguage, "unnamedChannel", { id }), logoUrl: row.stream_icon || null, groupTitle: row.category_name || (row.category_id == null ? null : liveCategoryNames.get(String(row.category_id)) || null), streamUrl: buildXtreamStreamUrl(credentials, "live", id + "." + (row.container_extension || "ts")), epgChannelId: row.epg_channel_id || null, type: "TV" as const };
      });
      if (live.length === 0) throw new Error(uiText(uiLanguage, "noLiveChannels"));
      setChannels(live);
      setCatalogueMode("TV");
      seriesRequestGenerationRef.current.invalidate();
        setSelectedSeries(null);
      setSeriesEpisodes([]);
      setQuery("");
      setSelectedCategory("All");
    } catch (reason) {
      setError(reason instanceof Error ? reason.message : uiText(uiLanguage, "liveLoadFailed"));
    } finally {
      setLoading(false);
    }
  }
  async function openSeries(series: PlaylistChannel) {
    if (!credentials) {
      if (series.streamUrl) void playChannel({ ...series, type: "MOVIE" });
      else setError(uiText(uiLanguage, "episodesLoadFailed"));
      return;
    }
    if (isKidsProfile && isAdultContent(series.name, series.groupTitle)) {
      setError(uiText(uiLanguage, "seriesKidsHidden"));
      return;
    }
    setError("");
    const requestGeneration = seriesRequestGenerationRef.current.begin();
    setSelectedSeries(series);
    setSeriesEpisodes([]);
    try {
      const id = series.id.replace("xt-series:", "");
      const seriesInfo = await fetchProviderJson<unknown>(
        buildXtreamApiUrl(credentials, "get_series_info", { series_id: id }).toString(),
        uiText(uiLanguage, "episodeRequest"),
        uiLanguage,
      );
      const episodes = filterAdultContent(
        parseXtreamSeriesEpisodes(seriesInfo),
        isKidsProfile,
        (episode) => episode.title,
        () => series.name,
      );
      if (episodes.length === 0) {
        throw new Error(isKidsProfile
          ? uiText(uiLanguage, "noKidsEpisodes")
          : uiText(uiLanguage, "noEpisodes"));
      }
      if (!seriesRequestGenerationRef.current.isCurrent(requestGeneration)) return;
      setSeriesEpisodes(episodes.map((episode) => ({
        id: "xt-episode:" + episode.id,
        name: episode.title,
        logoUrl: null,
        groupTitle: uiText(uiLanguage, "seasonEpisode", { season: episode.season, episode: episode.episodeNumber || "—" }),
        streamUrl: buildXtreamStreamUrl(credentials, "series", episode.id + "." + episode.containerExtension),
        epgChannelId: null,
        type: "MOVIE" as const,
      })));
    } catch (reason) {
      if (seriesRequestGenerationRef.current.isCurrent(requestGeneration)) {
        setError(reason instanceof Error ? reason.message : uiText(uiLanguage, "episodesLoadFailed"));
      }
    }
  }
  function resumeSecondsFor(channelId: string): number {
    const seconds = watchProgressRef.current[channelId] ?? 0;
    return seconds > 30 ? seconds : 0;
  }

  async function openMovieDetails(channel: PlaylistChannel) {
    setSelectedMovie(channel);
    setMoviePlot("");
    setMovieMeta(channel.groupTitle || uiText(uiLanguage, "uncategorised"));
    setMovieTrailer("");
    if (!credentials || !channel.id.startsWith("xt-movie:")) return;
    try {
      const info = parseXtreamVodInfo(await fetchProviderJson<unknown>(
        buildXtreamApiUrl(credentials, "get_vod_info", { vod_id: channel.id.replace("xt-movie:", "") }).toString(),
        uiText(uiLanguage, "movieRequest"),
        uiLanguage,
      ));
      setMoviePlot(info.plot ?? "");
      setMovieMeta([channel.groupTitle, info.genre, info.duration, info.rating ? `Rating ${info.rating}` : null].filter(Boolean).join(" · "));
      setMovieTrailer(info.trailerUrl ?? "");
      if (info.coverUrl) setSelectedMovie({ ...channel, logoUrl: info.coverUrl });
    } catch {
      // Catalogue metadata is enough when the provider info call fails.
    }
  }

  function openContinueOrPlay(channel: PlaylistChannel) {
    if (resumeSecondsFor(channel.id) <= 0) {
      void playChannel(channel);
      return;
    }
    setContinueItem(channel);
  }

  async function playChannel(channel: PlaylistChannel, isRetry = false, asPreview = false, fromBeginning = false) {
    if (isKidsProfile && isAdultContent(channel.name, channel.groupTitle)) {
      setError(uiText(uiLanguage, "kidsHidden"));
      return;
    }
    if (licensingClient.isConfigured) {
      try {
        await licensingClient.refreshEntitlementSnapshot();
      } catch {
        // Keep the last verified snapshot if the refresh cannot complete.
      }
      const allowed = playbackAllowed({
        licensingConfigured: true,
        entitlement: await licensingClient.cachedEntitlement(),
      });
      if (!allowed) {
        setError("Your DRIFT trial or licence has ended. Activate Premium to play. Saved playlists stay on this TV.");
        void openPremiumPanel();
        return;
      }
    }
    if (!playerRef.current || !playerReady) {
      setError(uiText(uiLanguage, "playerInitializing"));
      return;
    }
    stopPlayback();
    if (!isRetry) playbackRetryAttemptRef.current = 0;
    const generation = ++playbackGenerationRef.current;
    const adaptiveType = getAdaptiveStreamType(channel.streamUrl) ?? await resolveAdaptiveStreamType(channel.streamUrl);
    if (generation !== playbackGenerationRef.current) return;
    if (fromBeginning && channel.type !== "TV") {
      const nextProgress = { ...watchProgressRef.current };
      delete nextProgress[channel.id];
      watchProgressRef.current = nextProgress;
      setWatchProgress(nextProgress);
    }
    const resumeSeconds = channel.type === "TV" || fromBeginning ? 0 : (watchProgressRef.current[channel.id] ?? 0);
    setError("");
    setPreviewPlayback(asPreview && channel.type === "TV");
    setSelectedChannel(channel);
    if (adaptiveType) {
      pendingAdaptivePlaybackRef.current = {
        channel,
        generation,
        resumeSeconds: resumeSeconds > 30 ? resumeSeconds : 0,
        type: adaptiveType,
        started: false,
      };
      void startPendingAdaptivePlayback();
      return;
    }
    try {
      await adaptiveDestroyPromiseRef.current;
      if (generation !== playbackGenerationRef.current) return;
      const player = playerRef.current;
      player.src = channel.streamUrl;
      if (resumeSeconds > 30) {
        await new Promise<void>((resolve) => {
          if (player.readyState >= 1) {
            try { player.currentTime = resumeSeconds; } catch { /* Continue from the beginning if the saved seek is unsupported. */ }
            resolve();
            return;
          }
          const cleanup = () => {
            player.removeEventListener("loadedmetadata", onLoaded);
            player.removeEventListener("error", onError);
            clearTimeout(timeout);
          };
          const onLoaded = () => {
            cleanup();
            try { player.currentTime = resumeSeconds; } catch { /* Continue from the beginning if the saved seek is unsupported. */ }
            resolve();
          };
          const onError = () => { cleanup(); resolve(); };
          const timeout = setTimeout(() => { cleanup(); resolve(); }, 10_000);
          player.addEventListener("loadedmetadata", onLoaded, { once: true });
          player.addEventListener("error", onError, { once: true });
        });
      }
      if (generation !== playbackGenerationRef.current) return;
      await player.play();
      if (generation !== playbackGenerationRef.current) return;
      setIsPaused(false);
      setPlaybackPosition(Number.isFinite(player.currentTime) ? player.currentTime : 0);
      setPlaybackDuration(Number.isFinite(player.duration) ? player.duration : 0);
      recordRecentlyWatched(channel.id);
      activePlaybackIdRef.current = channel.type === "TV" ? null : channel.id;
      if (activePlaybackIdRef.current) {
        progressTimerRef.current = setInterval(saveCurrentWatchProgress, 10_000);
      }
    } catch (reason) {
      if (generation !== playbackGenerationRef.current) return;
      if (shouldRetryPlayback(reason) && canRetryPlayback(playbackRetryAttemptRef.current)) {
        playbackRetryAttemptRef.current += 1;
        setError(uiText(uiLanguage, "retryingPlayback", { attempt: playbackRetryAttemptRef.current }));
        await new Promise<void>((resolve) => { setTimeout(() => resolve(), playbackRetryDelayMs(playbackRetryAttemptRef.current)); });
        if (generation !== playbackGenerationRef.current) return;
        await playChannel(channel, true);
        return;
      }
      setError(reason instanceof Error ? reason.message : uiText(uiLanguage, "playbackStartFailed"));
    }
  }

  const openPremiumPanel = useCallback(async () => {
    setPremiumVisible(true);
    setPremiumBusy(true);
    if (!licensingClient.isConfigured) {
      setPremiumStatus(uiText(uiLanguage, "licensingUnconfigured"));
      setPremiumBusy(false);
      return;
    }
    try {
      const device = await licensingClient.register();
      setPremiumDeviceCode(device.deviceId);
      void resolveDisplayMac(device.deviceId).then(setDisplayMac).catch(() => undefined);
      setPremiumStatus(await licensingClient.refreshEntitlement(uiLanguage));
    } catch (reason) {
      setPremiumStatus(reason instanceof Error ? reason.message : uiText(uiLanguage, "deviceRegisterFailed"));
    } finally {
      setPremiumBusy(false);
    }
  }, [licensingClient, uiLanguage]);

  const createPremiumActivation = useCallback(async () => {
    setPremiumBusy(true);
    try {
      const pairing = await licensingClient.createPairing();
      setPremiumUrl(pairing.activationUrl);
      setPremiumQrMatrix(createQrMatrix(pairing.activationUrl));
      setPremiumStatus(uiText(uiLanguage, "scanQr"));
    } catch (reason) {
      setPremiumStatus(reason instanceof Error ? reason.message : uiText(uiLanguage, "activationLinkFailed"));
    } finally {
      setPremiumBusy(false);
    }
  }, [licensingClient, uiLanguage]);

  const refreshPremium = useCallback(async () => {
    setPremiumBusy(true);
    try {
      setPremiumStatus(await licensingClient.refreshEntitlement(uiLanguage));
    } catch (reason) {
      setPremiumStatus(reason instanceof Error ? reason.message : uiText(uiLanguage, "licenceRefreshFailed"));
    } finally {
      setPremiumBusy(false);
    }
  }, [licensingClient, uiLanguage]);

  return (
    <SafeAreaView style={styles.root}>
      {(!showHome || channels.length === 0) && !selectedChannel && (
      <View style={styles.header}>
        <Text style={styles.brand}>DRIFT</Text>
        <Text style={styles.subtitle}>{uiText(uiLanguage, "iptvPlayer")}</Text>
        <Pressable focusable onPress={() => void openPremiumPanel()} style={styles.secondaryButton}>
          <Text style={styles.buttonText}>{uiText(uiLanguage, "premium")}</Text>
        </Pressable>
        <Pressable focusable onPress={() => setHelpVisible(true)} style={styles.secondaryButton}>
          <Text style={styles.buttonText}>{uiText(uiLanguage, "help")}</Text>
        </Pressable>
      </View>
      )}
      {helpVisible && (
        <View style={styles.premiumPanel}>
          <Text style={styles.title}>{uiText(uiLanguage, "help")}</Text>
          <Text style={styles.muted}>{uiText(uiLanguage, "helpBody")}</Text>
          <Text style={styles.homeLicence}>Device ID {premiumDeviceCode || uiText(uiLanguage, "notRegistered")}  ·  MAC {displayMac || "Resolving…"}</Text>
          <Pressable focusable onPress={() => setHelpVisible(false)} style={styles.secondaryButton}>
            <Text style={styles.buttonText}>{uiText(uiLanguage, "close")}</Text>
          </Pressable>
        </View>
      )}

      {premiumVisible && (
        <View style={styles.premiumPanel}>
          <View style={styles.catalogueHeader}>
            <Text style={styles.title}>{uiText(uiLanguage, "premium")}</Text>
            <Pressable focusable onPress={() => setPremiumVisible(false)} style={styles.secondaryButton}>
              <Text style={styles.buttonText}>{uiText(uiLanguage, "close")}</Text>
            </Pressable>
          </View>
          <Text style={styles.muted}>{uiText(uiLanguage, "trialBody")}</Text>
          <Text style={styles.muted}>{uiText(uiLanguage, "premiumOnly")}</Text>
          <Text style={styles.deviceCode}>{uiText(uiLanguage, "deviceIdLabel")}: {premiumDeviceCode || uiText(uiLanguage, "notRegistered")}</Text>
          <Text style={styles.deviceCode}>MAC: {displayMac || "Resolving…"}</Text>
          <Text style={styles.muted}>{uiText(uiLanguage, "generatedId")}</Text>
          <Text style={styles.muted}>{uiText(uiLanguage, "boundLicence")}</Text>
          <Text style={styles.muted}>{premiumStatus || uiText(uiLanguage, "openToRegister")}</Text>
          <View style={styles.modeRow}>
            <Pressable focusable disabled={premiumBusy || !premiumDeviceCode.startsWith("DRFT-")} onPress={() => void createPremiumActivation()} style={styles.primaryButton}>
              <Text style={styles.buttonText}>{premiumBusy ? uiText(uiLanguage, "pleaseWait") : uiText(uiLanguage, "createActivation")}</Text>
            </Pressable>
            <Pressable focusable disabled={premiumBusy || !premiumDeviceCode.startsWith("DRFT-")} onPress={() => void refreshPremium()} style={styles.secondaryButton}>
              <Text style={styles.buttonText}>{uiText(uiLanguage, "refreshLicence")}</Text>
            </Pressable>
          </View>
          {!!premiumQrMatrix.length && (
            <View style={styles.premiumQrWrap}>
              {premiumQrMatrix.map((line, rowIndex) => (
                <View key={rowIndex} style={styles.premiumQrRow}>
                  {line.map((dark, columnIndex) => (
                    <View
                      key={columnIndex}
                      style={{
                        width: 4,
                        height: 4,
                        backgroundColor: dark ? "#000000" : "#ffffff",
                      }}
                    />
                  ))}
                </View>
              ))}
            </View>
          )}
          {!!premiumUrl && (
            <Pressable focusable onPress={() => void Linking.openURL(premiumUrl)} style={styles.secondaryButton}>
              <Text style={styles.buttonText}>{uiText(uiLanguage, "openActivation")}</Text>
            </Pressable>
          )}
          <Text style={styles.privacy}>Vega secure-storage integration for the anonymous auth refresh token and local QR rendering still require physical-device validation.</Text>
        </View>
      )}

      {selectedSeries ? (
        <View style={styles.catalogue}>
          <View style={styles.catalogueHeader}>
            <View style={{ flexDirection: "row", alignItems: "center", gap: 16 }}>
              {!!selectedSeries.logoUrl && <Image source={{ uri: selectedSeries.logoUrl }} style={styles.detailsPoster} />}
              <View>
                <Text style={styles.eyebrow}>{uiText(uiLanguage, "seriesEpisodes")}</Text>
                <Text style={styles.title}>{selectedSeries.name}</Text>
                <Text style={styles.muted}>{selectedSeries.groupTitle || uiText(uiLanguage, "uncategorised")}</Text>
              </View>
            </View>
            <Pressable focusable onPress={() => { seriesRequestGenerationRef.current.invalidate();
        setSelectedSeries(null); setSeriesEpisodes([]); setError(""); }} style={styles.secondaryButton}>
              <Text style={styles.buttonText}>{uiText(uiLanguage, "backToSeries")}</Text>
            </Pressable>
          </View>
          {!!error && <Text style={styles.error}>{error}</Text>}
          <FlatList
            data={seriesEpisodes}
            keyExtractor={(item) => item.id}
            renderItem={({ item }) => (
              <Pressable focusable onPress={() => { seriesRequestGenerationRef.current.invalidate();
        setSelectedSeries(null); openContinueOrPlay(item); }} style={styles.channel}>
                <View style={styles.channelInfo}>
                  <Text style={styles.channelName}>{item.name}{(watchProgress[item.id] ?? 0) > 0 ? "  ✓" : ""}</Text>
                  <Text style={styles.muted}>{item.groupTitle}</Text>
                </View>
                <Text style={styles.playLabel}>{item.type === "SERIES" ? uiText(uiLanguage, "episodes") : uiText(uiLanguage, "playLabel")}</Text>
              </Pressable>
            )}
          />
        </View>
      ) : selectedChannel && playerReady && !previewPlayback ? (
        <View style={styles.playerScreen}>
          <View style={styles.playerRail}>
            <Pressable focusable onFocus={() => setPlayerRailTip("Return")} onPress={stopPlayback} style={styles.railButton}><Text style={styles.buttonText}>↩</Text></Pressable>
            <Pressable focusable onFocus={() => setPlayerRailTip("Channels")} onPress={stopPlayback} style={styles.railButton}><Text style={styles.buttonText}>☰</Text></Pressable>
            <Pressable focusable onFocus={() => setPlayerRailTip("Favourites")} onPress={() => toggleFavorite(selectedChannel.id)} style={styles.railButton}><Text style={styles.buttonText}>♥</Text></Pressable>
            <Pressable focusable onFocus={() => setPlayerRailTip(`Video size  ${videoScalingMode === "fit" ? "FIT" : videoScalingMode === "fill" ? "FILL" : "FULL SCREEN"}`)} onPress={cycleVideoScalingMode} style={styles.railButton}><Text style={styles.buttonText}>⛶</Text></Pressable>
            <Pressable focusable onFocus={() => setPlayerRailTip("Subtitles")} onPress={cycleSubtitleTrack} style={styles.railButton}><Text style={styles.buttonText}>CC</Text></Pressable>
            <Pressable focusable onFocus={() => setPlayerRailTip("Replay")} onPress={restartPlayback} style={styles.railButton}><Text style={styles.buttonText}>↺</Text></Pressable>
          </View>
          {!!playerRailTip && <Text style={styles.playerRailTip}>{playerRailTip}</Text>}
          <View style={styles.playerHeader}>
            <View>
              <Text style={styles.eyebrow}>{uiText(uiLanguage, "nowPlaying")}</Text>
              <Text style={styles.title}>{selectedChannel.name}</Text>
              <Text style={styles.playingBadge}>PLAYING</Text>
            </View>
            <Pressable onPress={stopPlayback} focusable style={styles.secondaryButton}>
              <Text style={styles.buttonText}>Back / Menu</Text>
            </Pressable>
          </View>
          {getAdaptiveStreamType(selectedChannel.streamUrl) ? (
            <View key={selectedChannel.id} style={styles.video}>
              <KeplerVideoSurfaceView
                style={styles.video}
                scalingmode={videoScalingMode}
                onSurfaceViewCreated={onSurfaceViewCreated}
                onSurfaceViewDestroyed={onSurfaceViewDestroyed}
              />
              <KeplerCaptionsView
                show={true}
                onCaptionViewCreated={onCaptionViewCreated}
                style={styles.captionView}
              />
            </View>
          ) : (
            <KeplerVideoView
              style={styles.video}
              videoPlayer={playerRef.current as VideoPlayer}
              scalingmode={videoScalingMode}
              showCaptions={subtitleTrackIndex >= 0}
            />
          )}
          {!!externalSubtitle && <Text style={styles.externalSubtitle}>{externalSubtitle}</Text>}
          {selectedChannel.type !== "TV" && (
            <View style={styles.transportRow}>
              <Pressable focusable disabled={playbackDuration <= 0} onPress={() => seekBy(-10)} style={[styles.transportButton, playbackDuration <= 0 && styles.transportDisabled]}>
                <Text style={styles.buttonText}>−10s</Text>
              </Pressable>
              <Pressable focusable onPress={() => void togglePlayback()} style={styles.transportButton}>
                <Text style={styles.buttonText}>{isPaused ? uiText(uiLanguage, "play") : uiText(uiLanguage, "pause")}</Text>
              </Pressable>
              <Pressable focusable disabled={playbackDuration <= 0} onPress={() => seekBy(10)} style={[styles.transportButton, playbackDuration <= 0 && styles.transportDisabled]}>
                <Text style={styles.buttonText}>+10s</Text>
              </Pressable>
              <Text style={styles.playbackTime}>{playbackDuration > 0 ? `${formatPlaybackTime(playbackPosition)} / ${formatPlaybackTime(playbackDuration)}` : uiText(uiLanguage, "liveLabel")}</Text>
            </View>
          )}
          {!!error && <Text style={styles.error}>{error}</Text>}
        </View>
      ) : channels.length === 0 && savedSources.length > 0 && !showSourceForm ? (
        <View style={styles.homePanel}>
          <Text style={styles.brand}>DRIFT</Text>
          <Text style={styles.subtitle}>Player</Text>
          <Text style={styles.title}>Choose Your Playlist</Text>
          <View style={styles.homeTiles}>
            {savedSources.map((source) => (
              <Pressable
                key={source.id}
                focusable
                onPress={() => {
                  applySavedSource(source);
                  setTimeout(() => void connectSource(), 50);
                }}
                style={styles.playlistCircle}
              >
                <Text style={styles.homeTileText}>{source.name}</Text>
              </Pressable>
            ))}
          </View>
          <View style={styles.modeRow}>
            <Pressable focusable onPress={() => void connectSource()} style={styles.secondaryButton}><Text style={styles.buttonText}>{uiText(uiLanguage, "refreshCatalogue")}</Text></Pressable>
            <Pressable focusable onPress={() => {
              const next = uiLanguage === "en" ? "el" : uiLanguage === "el" ? "es" : uiLanguage === "es" ? "fr" : uiLanguage === "fr" ? "de" : "en";
              setUiLanguage(next);
              void AsyncStorage.setItem(UI_LANGUAGE_STORAGE_KEY, next);
            }} style={styles.secondaryButton}><Text style={styles.buttonText}>{uiText(uiLanguage, "language")}: {uiLanguage}</Text></Pressable>
            <Pressable focusable onPress={() => setHelpVisible(true)} style={styles.secondaryButton}><Text style={styles.buttonText}>Information</Text></Pressable>
            <Pressable focusable onPress={() => setShowSourceForm(true)} style={styles.secondaryButton}><Text style={styles.buttonText}>Upload your playlist</Text></Pressable>
          </View>
          <Text style={styles.homeLicence}>Your Device ID: {premiumDeviceCode || uiText(uiLanguage, "notRegistered")}  ·  MAC {displayMac || "Resolving…"}</Text>
          <Text style={styles.privacy}>{uiText(uiLanguage, "playerOnly")}</Text>
        </View>
      ) : channels.length === 0 ? (
        <View style={styles.homePanel}>
          <Text style={styles.brand}>DRIFT</Text>
          <Text style={styles.subtitle}>Player</Text>
          <Text style={styles.title}>No playlist is associated with this Device ID</Text>
          <Text style={styles.muted}>Add your playlist in DRIFT. Website upload does not sync into this app yet.</Text>
          <Text style={styles.homeLicence}>Your Device ID: {premiumDeviceCode || uiText(uiLanguage, "notRegistered")}  ·  MAC {displayMac || "Resolving…"}</Text>
          <Text style={styles.muted}>{uiText(uiLanguage, "playerOnly")}</Text>
          {savedSources.length > 0 && (
            <View style={styles.modeRow}>
              {savedSources.map((source) => (
                <Pressable
                  key={source.id}
                  focusable
                  onPress={() => applySavedSource(source)}
                  style={[styles.modeButton, selectedSavedSourceId === source.id && styles.modeActive]}
                >
                  <Text style={styles.buttonText}>{source.name}</Text>
                </Pressable>
              ))}
            </View>
          )}
          <TextInput
            value={sourceName}
            onChangeText={setSourceName}
            placeholder={uiText(uiLanguage, "sourceName")}
            placeholderTextColor="#8793ad"
            maxLength={24}
            style={styles.input}
          />
          {!!selectedSavedSourceId && (
            <Pressable focusable onPress={() => void forgetSelectedSavedSource()} style={styles.secondaryButton}>
              <Text style={styles.buttonText}>{uiText(uiLanguage, "forgetSource")}</Text>
            </Pressable>
          )}
          <View style={styles.modeRow}>
            <Pressable focusable onPress={() => setBackupText(serializeSourceBackup(savedSources))} style={styles.secondaryButton}>
              <Text style={styles.buttonText}>{uiText(uiLanguage, "exportSources")}</Text>
            </Pressable>
            <Pressable focusable onPress={() => {
              const imported = parseSourceBackup(backupText);
              if (imported.length === 0) {
                setError(uiText(uiLanguage, "importFailed"));
                return;
              }
              const next = imported.reduce((list, source) => upsertSavedSource(list, {
                id: "imp-" + Date.now().toString(16) + Math.random().toString(16).slice(2, 6),
                name: source.name,
                type: source.type,
                playlistUrl: source.playlistUrl,
                host: source.host,
                username: source.username,
                xmltvUrl: source.xmltvUrl,
              }), savedSources);
              setSavedSources(next);
              void AsyncStorage.setItem("drift:saved-sources", serializeSavedSources(next));
              setError(uiText(uiLanguage, "importSucceeded", { count: imported.length }));
            }} style={styles.secondaryButton}>
              <Text style={styles.buttonText}>{uiText(uiLanguage, "importSources")}</Text>
            </Pressable>
            <Pressable focusable onPress={() => {
              const next = uiLanguage === "en" ? "el" : uiLanguage === "el" ? "es" : uiLanguage === "es" ? "fr" : uiLanguage === "fr" ? "de" : "en";
              setUiLanguage(next);
              void AsyncStorage.setItem(UI_LANGUAGE_STORAGE_KEY, next);
            }} style={styles.secondaryButton}>
              <Text style={styles.buttonText}>{uiText(uiLanguage, "language")}: {uiLanguage}</Text>
            </Pressable>
          </View>
          <TextInput
            value={backupText}
            onChangeText={setBackupText}
            placeholder={uiText(uiLanguage, "pasteBackup")}
            placeholderTextColor="#8793ad"
            style={styles.input}
          />
          <View style={styles.modeRow}>
            <Pressable focusable onPress={() => setMode("m3u")} style={[styles.modeButton, mode === "m3u" && styles.modeActive]}>
              <Text style={styles.buttonText}>M3U / M3U8</Text>
            </Pressable>
            <Pressable focusable onPress={() => setMode("xtream")} style={[styles.modeButton, mode === "xtream" && styles.modeActive]}>
              <Text style={styles.buttonText}>{uiText(uiLanguage, "xtreamCodes")}</Text>
            </Pressable>
          </View>
          {mode === "m3u" ? (
            <TextInput
              value={playlistUrl}
              onChangeText={setPlaylistUrl}
              placeholder="https://provider.example/playlist.m3u"
              placeholderTextColor="#8793ad"
              autoCapitalize="none"
              autoCorrect={false}
              keyboardType="url"
              style={styles.input}
            />
          ) : (
            <>
              <TextInput value={server} onChangeText={setServer} placeholder={uiText(uiLanguage, "serverUrl")} placeholderTextColor="#8793ad" autoCapitalize="none" style={styles.input} />
              <TextInput value={username} onChangeText={setUsername} placeholder={uiText(uiLanguage, "username")} placeholderTextColor="#8793ad" autoCapitalize="none" style={styles.input} />
              <TextInput value={password} onChangeText={setPassword} placeholder={uiText(uiLanguage, "password")} placeholderTextColor="#8793ad" secureTextEntry style={styles.input} />
            </>
          )}
          <TextInput
            value={xmltvUrl}
            onChangeText={setXmltvUrl}
            placeholder={uiText(uiLanguage, "xmltvOptional")}
            placeholderTextColor="#8793ad"
            autoCapitalize="none"
            autoCorrect={false}
            keyboardType="url"
            style={styles.input}
          />
          <View style={styles.modeRow}>
            <Pressable focusable onPress={() => void testSourceConnection()} style={styles.secondaryButton}>
              <Text style={styles.buttonText}>{uiText(uiLanguage, "testConnection")}</Text>
            </Pressable>
            <Pressable focusable onPress={() => {
              const next = !autoRefreshEnabled;
              setAutoRefreshEnabled(next);
              void AsyncStorage.setItem("drift:auto-refresh", next ? "on" : "off");
            }} style={styles.secondaryButton}>
              <Text style={styles.buttonText}>{autoRefreshEnabled ? uiText(uiLanguage, "autoRefreshOn") : uiText(uiLanguage, "autoRefreshOff")}</Text>
            </Pressable>
          </View>
          <Pressable focusable onPress={() => void connectSource()} disabled={loading || !profileReady} style={styles.primaryButton}>
            {loading || !profileReady ? <ActivityIndicator color="#ffffff" /> : <Text style={styles.buttonText}>{uiText(uiLanguage, "connect")}</Text>}
          </Pressable>
          {!!error && <Text style={styles.error}>{error}</Text>}
          <Text style={styles.privacy}>{uiText(uiLanguage, "savedSourcesHint")}</Text>
        </View>
      ) : showHome ? (
        <View style={styles.homePanel}>
          <Text style={styles.brand}>DRIFT</Text>
          <Text style={styles.subtitle}>Player</Text>
          <Text style={styles.muted}>Current playlist: {sourceName || "DRIFT"}</Text>
          <View style={styles.homeStatusCard}>
            <Text style={styles.homeLicence}>YOUR PLAYLIST LINK STATUS</Text>
            <Text style={styles.homeLicence}>Playlist saved · DRIFT Device ID activation</Text>
            <Text style={styles.muted}>These information related to your playlist link not the application.</Text>
          </View>
          <View style={styles.homeTiles}>
            <Pressable focusable onPress={() => { setCatalogueMode("TV"); setRadiosOnly(false); setShowHome(false); if (credentials) void loadXtreamLive(); }} style={styles.homeTile}>
              <Text style={styles.homeTileIcon}>▶</Text>
              <Text style={styles.homeTileText}>LIVE</Text>
              {channels.some((channel) => channel.type === "TV") ? <Text style={styles.muted}>Local</Text> : null}
            </Pressable>
            <Pressable focusable onPress={() => { setRadiosOnly(false); setShowHome(false); if (credentials) void loadXtreamCatalogue("MOVIE"); else setCatalogueMode("MOVIE"); }} style={styles.homeTile}>
              <Text style={styles.homeTileIcon}>▣</Text>
              <Text style={styles.homeTileText}>MOVIES</Text>
              {channels.some((channel) => channel.type === "MOVIE") ? <Text style={styles.muted}>Local</Text> : null}
            </Pressable>
            <Pressable focusable onPress={() => { setRadiosOnly(false); setShowHome(false); if (credentials) void loadXtreamCatalogue("SERIES"); else setCatalogueMode("SERIES"); }} style={styles.homeTile}>
              <Text style={styles.homeTileIcon}>▤</Text>
              <Text style={styles.homeTileText}>SERIES</Text>
              {channels.some((channel) => channel.type === "SERIES") ? <Text style={styles.muted}>Local</Text> : null}
            </Pressable>
            <Pressable focusable onPress={() => { setCatalogueMode("TV"); setRadiosOnly(true); setShowHome(false); }} style={styles.homeTile}>
              <Text style={styles.homeTileIcon}>◉</Text>
              <Text style={styles.homeTileText}>RADIO</Text>
              {channels.some((channel) => `${channel.name} ${channel.groupTitle ?? ""}`.toLowerCase().includes("radio")) ? <Text style={styles.muted}>Local</Text> : null}
            </Pressable>
          </View>
          <View style={styles.modeRow}>
            <Pressable focusable onPress={() => void connectSource()} style={styles.secondaryButton}><Text style={styles.buttonText}>{uiText(uiLanguage, "refreshCatalogue")}</Text></Pressable>
            <Pressable focusable onPress={() => { setChannels([]); setShowHome(true); }} style={styles.secondaryButton}><Text style={styles.buttonText}>Change Playlist</Text></Pressable>
            <Pressable focusable onPress={() => setLanguageVisible(true)} style={styles.secondaryButton}><Text style={styles.buttonText}>{uiText(uiLanguage, "language")}: {uiLanguage}</Text></Pressable>
            <Pressable focusable onPress={() => { setSettingsVisible(true); if (premiumDeviceCode) setSettingsQrMatrix(createQrMatrix(premiumDeviceCode)); }} style={styles.secondaryButton}><Text style={styles.buttonText}>{uiText(uiLanguage, "settings")}</Text></Pressable>
            <Pressable focusable onPress={() => setHelpVisible(true)} style={styles.secondaryButton}><Text style={styles.buttonText}>Information</Text></Pressable>
            <Pressable focusable onPress={() => setExitVisible(true)} style={styles.secondaryButton}><Text style={styles.buttonText}>Power</Text></Pressable>
          </View>
          <Text style={styles.privacy}>Local opens the list saved on this TV, faster and without downloading. Open the card to get the latest list.</Text>
          <Text style={styles.homeLicence}>Device ID {premiumDeviceCode || uiText(uiLanguage, "notRegistered")}  ·  MAC {displayMac || "Resolving…"}  ·  Version 0.1.0  ·  © DRIFT</Text>
          <Text style={styles.privacy}>{uiText(uiLanguage, "playerOnly")}</Text>
        </View>
      ) : (
        <View style={styles.catalogue}>
          <View style={[styles.catalogueHeader, styles.hiddenChrome]}>
            <View>
              <Text style={styles.eyebrow}>{uiText(uiLanguage, "yourLibrary")}</Text>
              <Text style={styles.title}>{catalogueMode === "TV" ? uiText(uiLanguage, "liveTv") : catalogueMode === "MOVIE" ? uiText(uiLanguage, "movies") : uiText(uiLanguage, "series")}</Text>
              <Text style={styles.muted}>{visibleChannels.length} / {channels.length} {catalogueMode === "TV" ? uiText(uiLanguage, "channelsWord") : catalogueMode === "MOVIE" ? uiText(uiLanguage, "movies") : uiText(uiLanguage, "series")}</Text>
            </View>
            <Pressable focusable onPress={() => {
                stopPlayback();
                activeSourceScopeRef.current = "";
                setFavoriteIds([]);
                setRecentIds([]);
                watchProgressRef.current = {};
                setWatchProgress({});
                setLibraryFilter("ALL");
                setChannels([]);
                seriesRequestGenerationRef.current.invalidate();
        setSelectedSeries(null);
                setSeriesEpisodes([]);
                setCredentials(null);
              }} style={styles.secondaryButton}>
              <Text style={styles.buttonText}>{uiText(uiLanguage, "changeSource")}</Text>
            </Pressable>
          </View>
          <View style={[styles.modeRow, styles.hiddenChrome]}>
            {profiles.map((profile) => (
              <Pressable
                key={profile.id}
                focusable
                onPress={() => void switchProfile(profile.id)}
                style={[styles.modeButton, activeProfileId === profile.id && styles.modeActive]}
              >
                <Text style={styles.buttonText}>{profile.kids ? `${profile.name} · Kids` : profile.name}</Text>
              </Pressable>
            ))}
          </View>
          <View style={[styles.modeRow, styles.hiddenChrome]}>
            <TextInput
              value={profileName}
              onChangeText={setProfileName}
              placeholder={uiText(uiLanguage, "profileName")}
              placeholderTextColor="#8793ad"
              maxLength={24}
              style={styles.input}
            />
            <Pressable
              focusable
              onPress={() => {
                if (profiles.length >= MAX_PROFILES) {
                  setError(uiText(uiLanguage, "profileLimit"));
                  return;
                }
                const name = validatedProfileName(profileName);
                if (!name) {
                  setError(uiText(uiLanguage, "profileNameInvalid"));
                  return;
                }
                try {
                  const next = [...profiles, { id: createProfileId(), name, kids: false }];
                  setProfiles(next);
                  void AsyncStorage.setItem("drift:profiles", serializeProfileList(next));
                  setProfileName("");
                  setError("");
                } catch (profileError) {
                  setError(profileError instanceof Error ? profileError.message : uiText(uiLanguage, "profileCreateFailed"));
                }
              }}
              style={styles.secondaryButton}
            >
              <Text style={styles.buttonText}>{uiText(uiLanguage, "addProfile")}</Text>
            </Pressable>
            <Pressable
              focusable
              onPress={() => {
                const name = validatedProfileName(profileName);
                if (!name) {
                  setError(uiText(uiLanguage, "profileNameInvalid"));
                  return;
                }
                const next = profiles.map((profile) => profile.id === activeProfileId ? { ...profile, name } : profile);
                setProfiles(next);
                void AsyncStorage.setItem("drift:profiles", serializeProfileList(next));
                setError("");
              }}
              style={styles.secondaryButton}
            >
              <Text style={styles.buttonText}>{uiText(uiLanguage, "rename")}</Text>
            </Pressable>
            <Pressable
              focusable
              onPress={() => {
                if (activeProfileId === DEFAULT_PROFILE.id) {
                  setError(uiText(uiLanguage, "defaultProfileLocked"));
                  return;
                }
                if (isKidsProfile) {
                  setPendingKidsDelete(true);
                  setPendingKidsProfile(DEFAULT_PROFILE.id);
                  setSavingKidsPin(false);
                  setKidsPinVisible(true);
                  setKidsPin("");
                  return;
                }
                const next = profiles.filter((profile) => profile.id !== activeProfileId);
                setProfiles(next);
                void AsyncStorage.setItem("drift:profiles", serializeProfileList(next));
                void applyProfile(DEFAULT_PROFILE.id);
              }}
              style={styles.secondaryButton}
            >
              <Text style={styles.buttonText}>{uiText(uiLanguage, "deleteProfile")}</Text>
            </Pressable>
            <Pressable
              focusable
              onPress={() => {
                if (isKidsProfile) {
                  setPendingKidsDisable(true);
                  setPendingKidsProfile(activeProfileId);
                  setSavingKidsPin(false);
                  setKidsPinVisible(true);
                  setKidsPin("");
                  return;
                }
                const next = profiles.map((profile) => profile.id === activeProfileId ? { ...profile, kids: true } : profile);
                setProfiles(next);
                void AsyncStorage.setItem("drift:profiles", serializeProfileList(next));
              }}
              style={styles.secondaryButton}
            >
              <Text style={styles.buttonText}>{isKidsProfile ? uiText(uiLanguage, "disableKids") : uiText(uiLanguage, "enableKids")}</Text>
            </Pressable>
          </View>
          <View style={[styles.modeRow, styles.hiddenChrome]}>
            <Pressable
              focusable
              onPress={() => {
                setSavingKidsPin(true);
                setKidsPinVisible(true);
                setPendingKidsProfile(null);
                setKidsPin("");
              }}
              style={styles.secondaryButton}
            >
              <Text style={styles.buttonText}>{uiText(uiLanguage, "setKidsPin")}</Text>
            </Pressable>
            {kidsPinVisible ? (
              <>
                <TextInput
                  value={kidsPin}
                  onChangeText={setKidsPin}
                  placeholder={uiText(uiLanguage, "kidsPin")}
                  placeholderTextColor="#8793ad"
                  secureTextEntry
                  keyboardType="number-pad"
                  style={styles.input}
                />
                <Pressable focusable onPress={() => void submitKidsPin()} style={styles.secondaryButton}>
                  <Text style={styles.buttonText}>{savingKidsPin ? uiText(uiLanguage, "savePin") : uiText(uiLanguage, "unlock")}</Text>
                </Pressable>
              </>
            ) : null}
          </View>
          <View style={[styles.modeRow, styles.hiddenChrome]}>
            {([
              ["ALL", uiText(uiLanguage, "all")],
              ["FAVOURITES", uiText(uiLanguage, "favourites")],
              ["RECENT", uiText(uiLanguage, "recentlyWatched")],
              ["CONTINUE", uiText(uiLanguage, "continueWatching")],
            ] as const).map(([filter, label]) => (
              <Pressable key={filter} focusable onPress={() => setLibraryFilter(filter)} style={[styles.modeButton, libraryFilter === filter && styles.modeActive]}>
                <Text style={styles.buttonText}>{label}</Text>
              </Pressable>
            ))}
          </View>
          {credentials && (
            <View style={[styles.modeRow, styles.hiddenChrome]}>
              <Pressable focusable onPress={() => void loadXtreamLive()} style={[styles.modeButton, catalogueMode === "TV" && styles.modeActive]}>
                <Text style={styles.buttonText}>{uiText(uiLanguage, "liveTv")}</Text>
              </Pressable>
              <Pressable focusable onPress={() => void loadXtreamCatalogue("MOVIE")} style={[styles.modeButton, catalogueMode === "MOVIE" && styles.modeActive]}>
                <Text style={styles.buttonText}>{uiText(uiLanguage, "movies")}</Text>
              </Pressable>
              <Pressable focusable onPress={() => void loadXtreamCatalogue("SERIES")} style={[styles.modeButton, catalogueMode === "SERIES" && styles.modeActive]}>
                <Text style={styles.buttonText}>{uiText(uiLanguage, "series")}</Text>
              </Pressable>
            </View>
          )}
          <View style={{ flexDirection: "row", flex: 1 }}>
          <View style={{ width: 64, marginRight: 10 }}>
            {([
              ["MOVIE", "▣"],
              ["SERIES", "▤"],
              ["TV", "▶"],
            ] as const).map(([mode, label]) => (
              <Pressable key={mode} focusable onPress={() => { setRadiosOnly(false); if (credentials) { if (mode === "TV") void loadXtreamLive(); else void loadXtreamCatalogue(mode); } else setCatalogueMode(mode); }} style={[styles.railButton, catalogueMode === mode && !radiosOnly && styles.categoryActive]}>
                <Text style={styles.buttonText}>{label}</Text>
              </Pressable>
            ))}
            <Pressable focusable onPress={() => { setCatalogueMode("TV"); setRadiosOnly(true); }} style={[styles.railButton, radiosOnly && styles.categoryActive]}>
              <Text style={styles.buttonText}>◉</Text>
            </Pressable>
            <Pressable focusable onPress={() => setShowHome(true)} style={styles.railButton}><Text style={styles.buttonText}>⌂</Text></Pressable>
            <Pressable focusable onPress={() => { setSettingsVisible(true); if (premiumDeviceCode) setSettingsQrMatrix(createQrMatrix(premiumDeviceCode)); }} style={styles.railButton}><Text style={styles.buttonText}>⚙</Text></Pressable>
            <Pressable focusable onPress={() => setHelpVisible(true)} style={styles.railButton}><Text style={styles.buttonText}>i</Text></Pressable>
          </View>
          <FlatList
            data={categories}
            keyExtractor={(item) => item}
            style={{ width: 240, marginRight: 12 }}
            renderItem={({ item }) => {
              const sectionChannels = channels.filter((channel) => {
                const haystack = `${channel.name} ${channel.groupTitle ?? ""}`.toLocaleLowerCase();
                const radio = haystack.includes("radio") || haystack.includes("ραδι") || haystack.includes("radyo");
                if (radiosOnly) return radio;
                if (catalogueMode === "MOVIE") return channel.type === "MOVIE";
                if (catalogueMode === "SERIES") return channel.type === "SERIES";
                return channel.type === "TV" && !radio;
              });
              const total = item === "All" ? sectionChannels.length : sectionChannels.filter((channel) => (channel.groupTitle?.trim() || "") === item).length;
              return (
              <Pressable
                focusable
                onPress={() => setSelectedCategory(item)}
                style={[styles.categoryButton, selectedCategory === item && styles.categoryActive, { marginBottom: 8, minHeight: 58 }]}
              >
                <Text style={styles.buttonText}>{item === "All" ? uiText(uiLanguage, "all") : item}</Text>
                <Text style={styles.muted}>Total: {total}</Text>
              </Pressable>
              );
            }}
          />
          <View style={{ flex: 1 }}>
          <TextInput
            value={query}
            onChangeText={setQuery}
            onSubmitEditing={() => rememberSearch(query)}
            placeholder={uiText(uiLanguage, "search")}
            placeholderTextColor="#8793ad"
            style={styles.input}
          />
          {searchHistory.length > 0 && (
            <View style={[styles.modeRow, styles.hiddenChrome]}>
              {searchHistory.map((item) => (
                <Pressable key={item} focusable onPress={() => setQuery(item)} style={styles.categoryButton}>
                  <Text style={styles.buttonText}>{item === "All" ? uiText(uiLanguage, "all") : item}</Text>
                </Pressable>
              ))}
            </View>
          )}
          {guideChannelId && (
            <View style={styles.premiumPanel}>
              <Text style={styles.title}>{uiText(uiLanguage, "guide")}</Text>
              {(scheduleByChannel.get(guideChannelId) ?? []).filter((programme) => programme.stop > Date.now()).slice(0, 8).map((programme) => (
                <Text key={programme.start + programme.title} style={styles.muted}>
                  {new Date(programme.start).toLocaleTimeString([], { hour: "2-digit", minute: "2-digit" })}  {programme.title}{programme.description ? " — " + programme.description : ""}
                </Text>
              ))}
              <Pressable focusable onPress={() => setGuideChannelId(null)} style={styles.secondaryButton}>
                <Text style={styles.buttonText}>{uiText(uiLanguage, "close")}</Text>
              </Pressable>
            </View>
          )}
          {!!error && <Text style={styles.error}>{error}</Text>}
          <FlatList
            data={visibleChannels}
            keyExtractor={(item) => item.id}
            numColumns={catalogueMode === "TV" ? 1 : 4}
            key={catalogueMode === "TV" ? "live-list" : "poster-grid"}
            renderItem={({ item }) => (
              <View style={[catalogueMode === "TV" ? styles.channel : styles.posterCard, focusedChannelId === item.id && styles.channelFocused]}>
                <Pressable
                  focusable
                  onFocus={() => setFocusedChannelId(item.id)}
                  onBlur={() => setFocusedChannelId(null)}
                  onPress={() => item.type === "SERIES" ? void openSeries(item) : item.type === "MOVIE" ? void openMovieDetails(item) : void playChannel(item)}
                  style={styles.channelBody}
                >
                  {!!item.logoUrl && <Image source={{ uri: item.logoUrl }} style={styles.channelLogo} />}
                  <View style={styles.channelInfo}>
                    <Text style={styles.channelName}>{item.name}</Text>
                    <Text style={styles.muted}>{item.groupTitle || uiText(uiLanguage, "uncategorised")}</Text>
                    {item.epgChannelId && guideByChannel.get(item.epgChannelId)?.now && (
                      <Text style={styles.programmeNow}>{uiText(uiLanguage, "now")}: {guideByChannel.get(item.epgChannelId)?.now?.title}</Text>
                    )}
                    {!!item.epgChannelId && !!guideByChannel.get(item.epgChannelId)?.now?.description && (
                      <Text style={styles.muted}>{guideByChannel.get(item.epgChannelId)?.now?.description}</Text>
                    )}
                    {item.epgChannelId && guideByChannel.get(item.epgChannelId)?.next && (
                      <Text style={styles.muted}>{uiText(uiLanguage, "next")}: {guideByChannel.get(item.epgChannelId)?.next?.title}</Text>
                    )}
                  </View>
                  <Text style={styles.channelNumber}>{visibleChannels.findIndex((channel) => channel.id === item.id) + 1}</Text>
                </Pressable>
                {!!item.epgChannelId && (
                  <Pressable focusable onPress={() => setGuideChannelId(item.epgChannelId ?? null)} style={styles.favoriteButton}>
                    <Text style={styles.favoriteLabel}>{uiText(uiLanguage, "guide")}</Text>
                  </Pressable>
                )}
                <Pressable focusable onPress={() => toggleFavorite(item.id)} style={styles.favoriteButton}>
                  <Text style={styles.favoriteLabel}>{favoriteIds.includes(item.id) ? "★" : "☆"}</Text>
                </Pressable>
              </View>
            )}
          />
          </View>
          {catalogueMode === "TV" && (
            <View style={styles.previewPane}>
              {(() => {
                const preview = visibleChannels.find((channel) => channel.id === focusedChannelId) ?? visibleChannels[0];
                if (!preview) return <Text style={styles.muted}>Select a channel</Text>;
                const guide = preview.epgChannelId ? guideByChannel.get(preview.epgChannelId) : undefined;
                return (
                  <>
                    {previewPlayback && selectedChannel?.id === preview.id ? (
                      <>
                        <Text style={styles.playingBadge}>PLAYING</Text>
                        {getAdaptiveStreamType(preview.streamUrl) ? (
                          <View style={styles.previewArt}>
                            <KeplerVideoSurfaceView
                              style={styles.previewArt}
                              scalingmode="fit"
                              onSurfaceViewCreated={onSurfaceViewCreated}
                              onSurfaceViewDestroyed={onSurfaceViewDestroyed}
                            />
                          </View>
                        ) : (
                          <KeplerVideoView
                            style={styles.previewArt}
                            videoPlayer={playerRef.current as VideoPlayer}
                            scalingmode="fit"
                            showCaptions={false}
                          />
                        )}
                      </>
                    ) : (
                      !!preview.logoUrl && <Image source={{ uri: preview.logoUrl }} style={styles.previewArt} />
                    )}
                    <Text style={styles.title}>{preview.name}</Text>
                    <Text style={styles.muted}>{preview.groupTitle || uiText(uiLanguage, "uncategorised")}</Text>
                    {!!guide?.now && <Text style={styles.previewNow}>{guide.now.title}</Text>}
                    {!!guide?.next && <Text style={styles.muted}>{uiText(uiLanguage, "next")}: {guide.next.title}</Text>}
                    <Pressable focusable onPress={() => void playChannel(preview, false, true)} style={styles.secondaryButton}>
                      <Text style={styles.buttonText}>Mini player</Text>
                    </Pressable>
                    <Pressable focusable onPress={() => void playChannel(preview)} style={styles.primaryButton}>
                      <Text style={styles.buttonText}>Enlarge</Text>
                    </Pressable>
                    <Pressable focusable onPress={() => {
                      if (previewPlayback) stopPlayback();
                      setShowHome(true);
                    }} style={styles.secondaryButton}>
                      <Text style={styles.buttonText}>Back / Menu</Text>
                    </Pressable>
                  </>
                );
              })()}
            </View>
          )}
          </View>
        </View>
      )}
      {languageVisible && (
        <View style={styles.loadingOverlay}>
          <View style={styles.overlayCard}>
            <Text style={styles.title}>Change the language</Text>
            <View style={styles.languageGrid}>
              {[["en", "English · EN"], ["el", "Ελληνικά · EL"], ["es", "Español · ES"], ["fr", "Français · FR"], ["de", "Deutsch · DE"]].map(([code, label]) => (
                <Pressable key={code} focusable onPress={() => { setUiLanguage(code); void AsyncStorage.setItem(UI_LANGUAGE_STORAGE_KEY, code); setLanguageVisible(false); }} style={[styles.languageChoice, uiLanguage === code && styles.categoryActive]}>
                  <Text style={styles.homeTileText}>{label}</Text>
                </Pressable>
              ))}
            </View>
            <Pressable focusable onPress={() => setLanguageVisible(false)} style={styles.secondaryButton}><Text style={styles.buttonText}>Close</Text></Pressable>
            <Text style={styles.homeLicence}>Device ID {premiumDeviceCode || uiText(uiLanguage, "notRegistered")}  ·  MAC {displayMac || "Resolving…"}</Text>
          </View>
        </View>
      )}
      {settingsVisible && (
        <View style={styles.loadingOverlay}>
          <View style={styles.overlayCard}>
            <Text style={styles.title}>Settings</Text>
            <Pressable focusable onPress={() => { const next = !playLastChannel; setPlayLastChannel(next); void AsyncStorage.setItem("drift:play-last-channel", next ? "on" : "off"); }} style={styles.secondaryButton}>
              <Text style={styles.buttonText}>{playLastChannel ? "Play last played channel on startup: On" : "Play last played channel on startup: Off"}</Text>
            </Pressable>
            <Text style={styles.muted}>Search within the selected category is used by the catalogue filter.</Text>
            <Text style={styles.muted}>Time zone  Auto · UTC{`${-new Date().getTimezoneOffset() >= 0 ? "+" : "-"}${String(Math.floor(Math.abs(-new Date().getTimezoneOffset()) / 60)).padStart(2, "0")}:${String(Math.abs(-new Date().getTimezoneOffset()) % 60).padStart(2, "0")}`}</Text>
            <Pressable focusable onPress={() => { setSettingsVisible(false); setLanguageVisible(true); }} style={styles.secondaryButton}><Text style={styles.buttonText}>Language</Text></Pressable>
            {settingsQrMatrix.length > 0 && (
              <View style={styles.premiumQrWrap}>
                {settingsQrMatrix.map((line, rowIndex) => (
                  <View key={rowIndex} style={styles.premiumQrRow}>
                    {line.map((dark, columnIndex) => (
                      <View key={columnIndex} style={{ width: 4, height: 4, backgroundColor: dark ? "#000000" : "#ffffff" }} />
                    ))}
                  </View>
                ))}
              </View>
            )}
            <Text style={styles.muted}>Add or update playlists</Text>
            <Pressable focusable onPress={() => { setSavingKidsPin(true); setKidsPinVisible(true); setPendingKidsProfile(null); setKidsPin(""); }} style={styles.secondaryButton}><Text style={styles.buttonText}>Change your PIN</Text></Pressable>
            {kidsPinVisible && settingsVisible ? (
              <>
                <TextInput value={kidsPin} onChangeText={setKidsPin} placeholder={uiText(uiLanguage, "kidsPin")} placeholderTextColor="#8793ad" secureTextEntry keyboardType="number-pad" style={styles.input} />
                <Pressable focusable onPress={() => void submitKidsPin()} style={styles.secondaryButton}><Text style={styles.buttonText}>{savingKidsPin ? uiText(uiLanguage, "savePin") : uiText(uiLanguage, "unlock")}</Text></Pressable>
              </>
            ) : null}
            <Text style={styles.privacy}>Kids PIN lock. The MAC address is shown for identity and is not used as a lock.</Text>
            <Text style={styles.homeLicence}>Device ID {premiumDeviceCode || uiText(uiLanguage, "notRegistered")}  ·  MAC {displayMac || "Resolving…"}</Text>
            <Pressable focusable onPress={() => { setSettingsVisible(false); void openPremiumPanel(); }} style={styles.secondaryButton}><Text style={styles.buttonText}>{uiText(uiLanguage, "premium")}</Text></Pressable>
            <Pressable focusable onPress={() => setSettingsVisible(false)} style={styles.secondaryButton}><Text style={styles.buttonText}>Close</Text></Pressable>
          </View>
        </View>
      )}
      {exitVisible && (
        <View style={styles.loadingOverlay}>
          <View style={styles.overlayCard}>
            <Text style={styles.title}>Do you want to exit the application?</Text>
            <View style={styles.modeRow}>
              <Pressable focusable onPress={() => setExitVisible(false)} style={styles.secondaryButton}><Text style={styles.buttonText}>Stay</Text></Pressable>
              <Pressable focusable onPress={() => { setExitVisible(false); BackHandler.exitApp(); }} style={styles.primaryButton}><Text style={styles.buttonText}>Exit the application</Text></Pressable>
            </View>
            <Text style={styles.homeLicence}>Device ID {premiumDeviceCode || uiText(uiLanguage, "notRegistered")}  ·  MAC {displayMac || "Resolving…"}  ·  Version 0.1.0  ·  © DRIFT</Text>
          </View>
        </View>
      )}
      {selectedMovie && (
        <View style={styles.loadingOverlay}>
          <View style={[styles.overlayCard, { flexDirection: "row", alignItems: "flex-start", gap: 18 }]}>
            {!!selectedMovie.logoUrl && <Image source={{ uri: selectedMovie.logoUrl }} style={styles.detailsPoster} />}
            <View style={{ flex: 1 }}>
              <Text style={styles.eyebrow}>MOVIE</Text>
              <Text style={styles.title}>{selectedMovie.name}</Text>
              <Text style={styles.muted}>{movieMeta}</Text>
              {!!moviePlot && <Text style={styles.muted}>{moviePlot}</Text>}
              {resumeSecondsFor(selectedMovie.id) > 0 && <Text style={styles.homeLicence}>Watched {formatPlaybackTime(resumeSecondsFor(selectedMovie.id))}</Text>}
              <View style={styles.modeRow}>
                {resumeSecondsFor(selectedMovie.id) > 0 && (
                  <Pressable focusable onPress={() => { const movie = selectedMovie; setSelectedMovie(null); void playChannel(movie); }} style={styles.primaryButton}><Text style={styles.buttonText}>Continue</Text></Pressable>
                )}
                <Pressable focusable onPress={() => { const movie = selectedMovie; setSelectedMovie(null); void playChannel(movie, false, false, true); }} style={styles.primaryButton}><Text style={styles.buttonText}>Play from beginning</Text></Pressable>
                {!!movieTrailer && (
                  <Pressable focusable onPress={() => void Linking.openURL(movieTrailer)} style={styles.secondaryButton}><Text style={styles.buttonText}>Trailer</Text></Pressable>
                )}
                <Pressable focusable onPress={() => toggleFavorite(selectedMovie.id)} style={styles.secondaryButton}><Text style={styles.buttonText}>{favoriteIds.includes(selectedMovie.id) ? "Remove favourite" : "Favourite"}</Text></Pressable>
                <Pressable focusable onPress={() => setSelectedMovie(null)} style={styles.secondaryButton}><Text style={styles.buttonText}>Back</Text></Pressable>
              </View>
            </View>
          </View>
        </View>
      )}
      {continueItem && (
        <View style={styles.loadingOverlay}>
          <View style={styles.overlayCard}>
            <Text style={styles.title}>Do you want to continue from where you left off?</Text>
            <Text style={styles.muted}>{continueItem.name}</Text>
            <Text style={styles.homeLicence}>Watched {formatPlaybackTime(resumeSecondsFor(continueItem.id))}</Text>
            <View style={styles.modeRow}>
              <Pressable focusable onPress={() => { const item = continueItem; setContinueItem(null); void playChannel(item); }} style={styles.primaryButton}><Text style={styles.buttonText}>Continue</Text></Pressable>
              <Pressable focusable onPress={() => { const item = continueItem; setContinueItem(null); void playChannel(item, false, false, true); }} style={styles.secondaryButton}><Text style={styles.buttonText}>Play from beginning</Text></Pressable>
              <Pressable focusable onPress={() => setContinueItem(null)} style={styles.secondaryButton}><Text style={styles.buttonText}>Close</Text></Pressable>
            </View>
          </View>
        </View>
      )}
      {loading && (
        <View style={styles.loadingOverlay}>
          <View style={styles.overlayCard}>
            <Text style={styles.brand}>DRIFT</Text>
            <Text style={styles.title}>{radiosOnly ? "RADIO" : catalogueMode === "MOVIE" ? "MOVIES" : catalogueMode === "SERIES" ? "SERIES" : "LIVE"}</Text>
            <Text style={styles.muted}>{loadingCopy}</Text>
            <ActivityIndicator color="#59d5e6" />
            <Text style={styles.muted}>Press BACK to cancel</Text>
            <Text style={styles.homeLicence}>Device ID {premiumDeviceCode || uiText(uiLanguage, "notRegistered")}  ·  MAC {displayMac || "Resolving…"}  ·  Version 0.1.0  ·  © DRIFT</Text>
          </View>
        </View>
      )}
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1, backgroundColor: "#080b18", paddingHorizontal: 56, paddingVertical: 28 },
  homePanel: { flex: 1, alignItems: "center", justifyContent: "center" },
  homeStatusCard: { width: 720, padding: 16, borderRadius: 16, backgroundColor: "#081028", borderWidth: 1, borderColor: "#ffffff1f", alignItems: "center" },
  overlayCard: { marginTop: 18, padding: 22, borderRadius: 18, backgroundColor: "#11172d", borderWidth: 1, borderColor: "#384666", minWidth: 520, alignItems: "center" },
  languageGrid: { flexDirection: "row", flexWrap: "wrap", justifyContent: "center", gap: 12, width: 520 },
  languageChoice: { width: 240, minHeight: 64, borderRadius: 12, backgroundColor: "#202b49", alignItems: "center", justifyContent: "center" },
  playingBadge: { alignSelf: "flex-start", marginTop: 8, paddingHorizontal: 10, paddingVertical: 4, borderRadius: 999, overflow: "hidden", backgroundColor: "#1f9d55", color: "#ffffff", fontWeight: "800", fontSize: 12 },
  playerRail: { position: "absolute", left: 12, top: 120, zIndex: 4 },
  playerRailTip: { position: "absolute", left: 72, top: 168, zIndex: 5, color: "#ffffff", backgroundColor: "rgba(8,11,24,0.88)", paddingHorizontal: 12, paddingVertical: 8, borderRadius: 10, fontWeight: "800" },
  detailsPoster: { width: 160, height: 230, borderRadius: 12, backgroundColor: "#070b16" },
  posterCard: { flex: 1, minHeight: 220, margin: 6, backgroundColor: "#141c34", borderRadius: 12, padding: 10, borderWidth: 2, borderColor: "transparent" },
  loadingOverlay: { position: "absolute", top: 0, right: 0, bottom: 0, left: 0, backgroundColor: "rgba(8,11,24,0.78)", alignItems: "center", justifyContent: "center", zIndex: 20 },
  hiddenChrome: { display: "none" },
  homeLicence: { color: "#59d5e6", fontSize: 16, fontWeight: "800", marginTop: 8 },
  homeTiles: { flexDirection: "row", gap: 18, marginVertical: 28 },
  homeTile: { width: 210, height: 160, borderRadius: 18, borderWidth: 1, borderColor: "#ffffff38", backgroundColor: "#10182c", alignItems: "center", justifyContent: "center" },
  homeTileIcon: { color: "#ffffff", fontSize: 36, marginBottom: 8 },
  homeTileText: { color: "#ffffff", fontSize: 24, fontWeight: "800" },
  playlistCircle: { width: 180, height: 180, borderRadius: 90, borderWidth: 1, borderColor: "#ffffff8c", alignItems: "center", justifyContent: "center" },
  railButton: { width: 48, height: 48, borderRadius: 24, marginBottom: 8, alignItems: "center", justifyContent: "center", backgroundColor: "#171f38" },
  previewPane: { width: 320, marginLeft: 12, padding: 12, borderRadius: 16, backgroundColor: "#10182c" },
  previewArt: { width: "100%", height: 180, borderRadius: 12, backgroundColor: "#070b16" },
  previewNow: { marginTop: 10, padding: 12, borderRadius: 10, backgroundColor: "#59d5e6", color: "#081018", fontWeight: "800" },
  channelNumber: { minWidth: 36, textAlign: "center", color: "#ffffff", backgroundColor: "#2864f0", borderRadius: 999, overflow: "hidden", paddingHorizontal: 8, paddingVertical: 3, fontWeight: "800" },
  header: { flexDirection: "row", alignItems: "center", justifyContent: "space-between", marginBottom: 28 },
  brand: { color: "#f5f7ff", fontSize: 34, fontWeight: "900", letterSpacing: 8 },
  subtitle: { color: "#59d5e6", fontSize: 13, fontWeight: "800", letterSpacing: 3 },
  setup: { width: "72%", alignSelf: "center", marginTop: 36, padding: 34, backgroundColor: "#11172d", borderRadius: 20 },
  premiumPanel: { padding: 22, marginBottom: 18, backgroundColor: "#11172d", borderRadius: 16, borderWidth: 1, borderColor: "#384666" },
  deviceCode: { color: "#59d5e6", fontSize: 20, fontWeight: "900", marginTop: 12, marginBottom: 8 },
  premiumQrWrap: { alignSelf: "center", backgroundColor: "#ffffff", padding: 16, marginVertical: 12 },
  premiumQrRow: { flexDirection: "row" },
  eyebrow: { color: "#59d5e6", fontSize: 12, fontWeight: "800", letterSpacing: 2 },
  title: { color: "#f5f7ff", fontSize: 30, fontWeight: "800", marginTop: 8, marginBottom: 10 },
  muted: { color: "#9da8c6", fontSize: 15, marginTop: 4 },
  modeRow: { flexDirection: "row", gap: 12, marginTop: 22, marginBottom: 10 },
  categoryRow: { gap: 10, paddingVertical: 10 },
  categoryButton: { paddingVertical: 9, paddingHorizontal: 15, borderRadius: 18, backgroundColor: "#202b49" },
  categoryActive: { backgroundColor: "#236e88", borderWidth: 2, borderColor: "#59d5e6" },
  modeButton: { paddingVertical: 12, paddingHorizontal: 18, borderRadius: 10, backgroundColor: "#202b49" },
  modeActive: { backgroundColor: "#236e88", borderWidth: 2, borderColor: "#59d5e6" },
  input: { minHeight: 54, borderRadius: 10, borderWidth: 1, borderColor: "#384666", backgroundColor: "#0c1226", color: "#ffffff", paddingHorizontal: 16, marginTop: 12, fontSize: 16 },
  primaryButton: { minHeight: 54, borderRadius: 10, backgroundColor: "#267da0", alignItems: "center", justifyContent: "center", marginTop: 18 },
  secondaryButton: { minHeight: 46, paddingHorizontal: 18, borderRadius: 10, backgroundColor: "#202b49", alignItems: "center", justifyContent: "center" },
  buttonText: { color: "#ffffff", fontWeight: "800", fontSize: 15 },
  privacy: { color: "#8793ad", fontSize: 12, marginTop: 18 },
  error: { color: "#ff8998", fontSize: 14, marginTop: 12 },
  catalogue: { flex: 1 },
  catalogueHeader: { flexDirection: "row", justifyContent: "space-between", alignItems: "center", marginBottom: 18 },
  channel: { minHeight: 76, flexDirection: "row", alignItems: "stretch", backgroundColor: "#141c34", borderRadius: 12, paddingHorizontal: 18, marginVertical: 6, borderWidth: 2, borderColor: "transparent" },
  channelBody: { flex: 1, minHeight: 76, flexDirection: "row", alignItems: "center", justifyContent: "space-between", alignSelf: "stretch", marginLeft: -18, paddingLeft: 18, paddingRight: 8 },
  favoriteButton: { minWidth: 54, minHeight: 54, alignItems: "center", justifyContent: "center", marginLeft: 12 },
  favoriteLabel: { color: "#59d5e6", fontSize: 26, fontWeight: "900" },
  channelFocused: { borderColor: "#59d5e6", backgroundColor: "#1d2b4d" },
  channelLogo: { width: 48, height: 48, marginRight: 12, borderRadius: 8, backgroundColor: "#0c1226" },
  channelInfo: { flex: 1 },
  externalSubtitle: { color: "#ffffff", fontSize: 20, textAlign: "center", backgroundColor: "rgba(0,0,0,0.7)", padding: 10, marginTop: 8 },
  channelName: { color: "#ffffff", fontSize: 17, fontWeight: "700" },
  programmeNow: { color: "#59d5e6", fontSize: 13, marginTop: 4 },
  playLabel: { color: "#59d5e6", fontSize: 13, fontWeight: "900", letterSpacing: 2 },
  playerScreen: { flex: 1 },
  playerHeader: { flexDirection: "row", alignItems: "center", justifyContent: "space-between", marginBottom: 16 },
  video: { flex: 1, backgroundColor: "#000000" },
  captionView: {
    width: "100%",
    height: "100%",
    position: "absolute",
    top: 0,
    left: 0,
    backgroundColor: "transparent",
    zIndex: 2,
  },
  transportRow: { flexDirection: "row", alignItems: "center", justifyContent: "center", gap: 14, paddingVertical: 16 },
  transportButton: { minWidth: 86, minHeight: 48, borderRadius: 10, backgroundColor: "#202b49", alignItems: "center", justifyContent: "center" },
  transportDisabled: { opacity: 0.4 },
  playbackTime: { color: "#ffffff", fontSize: 15, fontWeight: "700", minWidth: 120, textAlign: "right" }
});
