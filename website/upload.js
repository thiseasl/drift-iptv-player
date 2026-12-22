const DEVICE_ID_PATTERN = /^DRFT-[A-Z0-9]{4}(?:-[A-Z0-9]{4}){5}$/;
const STORAGE_PREFIX = "drift.upload.";
const MAX_PLAYLISTS = 5;

const deviceForm = document.getElementById("device-form");
const deviceInput = document.getElementById("device-id");
const deviceError = document.getElementById("device-error");
const deviceStep = document.getElementById("device-step");
const playlistStep = document.getElementById("playlist-step");
const deviceLabel = document.getElementById("device-label");
const changeDevice = document.getElementById("change-device");
const playlistForm = document.getElementById("playlist-form");
const playlistName = document.getElementById("playlist-name");
const playlistUrl = document.getElementById("playlist-url");
const playlistFile = document.getElementById("playlist-file");
const xtreamServer = document.getElementById("xtream-server");
const xtreamUsername = document.getElementById("xtream-username");
const xtreamPassword = document.getElementById("xtream-password");
const playlistError = document.getElementById("playlist-error");
const playlistCount = document.getElementById("playlist-count");
const savedList = document.getElementById("saved-playlists");
const saveStatus = document.getElementById("save-status");
const addPlaylist = document.getElementById("add-playlist");
const linkFields = document.getElementById("link-fields");
const fileFields = document.getElementById("file-fields");
const xtreamFields = document.getElementById("xtream-fields");

let currentDeviceId = "";
let playlists = [];

function normalizeDeviceId(value) {
  return value.trim().toUpperCase();
}

function storageKey(deviceId) {
  return STORAGE_PREFIX + deviceId;
}

function showError(node, message) {
  node.hidden = !message;
  node.textContent = message || "";
}

function selectedKind() {
  return playlistForm.querySelector('input[name="kind"]:checked')?.value || "link";
}

function isHttpUrl(value) {
  try {
    const url = new URL(value);
    return (url.protocol === "http:" || url.protocol === "https:") && Boolean(url.hostname) && !url.username && !url.password;
  } catch {
    return false;
  }
}

function renderKind() {
  const kind = selectedKind();
  linkFields.hidden = kind !== "link";
  fileFields.hidden = kind !== "file";
  xtreamFields.hidden = kind !== "xtream";
}

function renderPlaylists() {
  playlistCount.textContent = String(playlists.length);
  savedList.innerHTML = "";
  playlists.forEach((playlist, index) => {
    const item = document.createElement("li");
    item.textContent = `${index + 1}. ${playlist.name} · ${playlist.kind}`;
    savedList.appendChild(item);
  });
}

function loadPlaylists(deviceId) {
  try {
    const raw = localStorage.getItem(storageKey(deviceId));
    playlists = raw ? JSON.parse(raw) : [];
    if (!Array.isArray(playlists)) playlists = [];
  } catch {
    playlists = [];
  }
  renderPlaylists();
}

function persistPlaylists() {
  localStorage.setItem(storageKey(currentDeviceId), JSON.stringify(playlists.map((playlist) => ({
    name: playlist.name,
    kind: playlist.kind,
    playlistUrl: playlist.playlistUrl || "",
    fileName: playlist.fileName || "",
    server: playlist.server || "",
    username: playlist.username || "",
  }))));
}

function collectPlaylist() {
  const name = playlistName.value.trim() || `Playlist ${playlists.length + 1}`;
  const kind = selectedKind();
  if (kind === "link") {
    const url = playlistUrl.value.trim();
    if (!isHttpUrl(url)) throw new Error("Enter a valid HTTP or HTTPS playlist URL.");
    return { name, kind, playlistUrl: url };
  }
  if (kind === "file") {
    const file = playlistFile.files?.[0];
    if (!file) throw new Error("Choose an M3U file first.");
    return { name, kind, fileName: file.name };
  }
  const server = xtreamServer.value.trim();
  const username = xtreamUsername.value.trim();
  const password = xtreamPassword.value;
  if (!isHttpUrl(server)) throw new Error("Enter a valid HTTP or HTTPS Xtream server URL.");
  if (!username || !password) throw new Error("Enter the Xtream username and password.");
  return { name, kind, server, username };
}

deviceForm.addEventListener("submit", (event) => {
  event.preventDefault();
  const deviceId = normalizeDeviceId(deviceInput.value);
  if (!DEVICE_ID_PATTERN.test(deviceId)) {
    showError(deviceError, "Enter the DRIFT Device ID shown in the app.");
    return;
  }
  showError(deviceError, "");
  currentDeviceId = deviceId;
  deviceLabel.textContent = deviceId;
  deviceStep.hidden = true;
  playlistStep.hidden = false;
  loadPlaylists(deviceId);
});

changeDevice.addEventListener("click", () => {
  playlistStep.hidden = true;
  deviceStep.hidden = false;
  currentDeviceId = "";
});

playlistForm.querySelectorAll('input[name="kind"]').forEach((input) => {
  input.addEventListener("change", renderKind);
});

addPlaylist.addEventListener("click", () => {
  showError(playlistError, "");
  if (playlists.length >= MAX_PLAYLISTS) {
    showError(playlistError, "This Device ID already has 5 playlists.");
    return;
  }
  try {
    playlists.push(collectPlaylist());
    persistPlaylists();
    renderPlaylists();
    playlistName.value = `Playlist ${playlists.length + 1}`;
    playlistUrl.value = "";
    playlistFile.value = "";
    xtreamServer.value = "";
    xtreamUsername.value = "";
    xtreamPassword.value = "";
  } catch (error) {
    showError(playlistError, error.message);
  }
});

playlistForm.addEventListener("submit", (event) => {
  event.preventDefault();
  showError(playlistError, "");
  saveStatus.hidden = true;
  try {
    if (playlists.length < MAX_PLAYLISTS) {
      playlists.push(collectPlaylist());
    }
    persistPlaylists();
    renderPlaylists();
    saveStatus.hidden = false;
    saveStatus.textContent = `Saved ${playlists.length} playlist${playlists.length === 1 ? "" : "s"} for Device ID ${currentDeviceId} in this browser. Add the same source in the DRIFT app.`;
  } catch (error) {
    showError(playlistError, error.message);
  }
});

const params = new URLSearchParams(window.location.search);
const preset = normalizeDeviceId(params.get("deviceId") || params.get("id") || "");
if (DEVICE_ID_PATTERN.test(preset)) {
  deviceInput.value = preset;
}

renderKind();
