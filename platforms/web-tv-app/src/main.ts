import {
  buildXtreamApiUrl,
  buildXtreamStreamUrl,
  parseM3u,
  type PlaylistChannel,
  type XtreamCredentials,
} from "../../web-tv-core/src/index.js";
import "./styles.css";

interface XtreamLiveStream {
  stream_id: number | string;
  name: string;
  stream_icon?: string | null;
  category_name?: string | null;
  epg_channel_id?: string | null;
  container_extension?: string | null;
}

const byId = <T extends HTMLElement>(id: string): T => {
  const value = document.getElementById(id);
  if (!value) throw new Error(`Missing element: ${id}`);
  return value as T;
};

const mode = byId<HTMLSelectElement>("source-mode");
const m3uFields = byId<HTMLDivElement>("m3u-fields");
const xtreamFields = byId<HTMLDivElement>("xtream-fields");
const form = byId<HTMLFormElement>("source-form");
const connect = byId<HTMLButtonElement>("connect-button");
const setup = byId<HTMLElement>("setup-panel");
const catalogue = byId<HTMLElement>("catalogue-panel");
const formError = byId<HTMLParagraphElement>("form-error");
const count = byId<HTMLParagraphElement>("catalogue-count");
const search = byId<HTMLInputElement>("search");
const category = byId<HTMLSelectElement>("category-filter");
const grid = byId<HTMLDivElement>("channel-grid");
const playerModal = byId<HTMLDivElement>("player-modal");
const player = byId<HTMLVideoElement>("video-player");
const playerTitle = byId<HTMLHeadingElement>("player-title");
const playerError = byId<HTMLParagraphElement>("player-error");

let channels: PlaylistChannel[] = [];
let busy = false;

mode.addEventListener("change", () => {
  const xtream = mode.value === "xtream";
  m3uFields.hidden = xtream;
  xtreamFields.hidden = !xtream;
  formError.textContent = "";
});
form.addEventListener("submit", (event) => { event.preventDefault(); void loadSource(); });
search.addEventListener("input", render);
category.addEventListener("change", render);
byId("change-source").addEventListener("click", () => {
  stopPlayer();
  catalogue.hidden = true;
  setup.hidden = false;
});
byId("close-player").addEventListener("click", stopPlayer);
player.addEventListener("error", () => {
  playerError.textContent = "The browser media engine cannot play this stream format.";
});

async function loadSource(): Promise<void> {
  if (busy) return;
  busy = true;
  connect.disabled = true;
  connect.textContent = "Connecting…";
  formError.textContent = "";
  try {
    if (mode.value === "xtream") {
      const credentials: XtreamCredentials = {
        host: byId<HTMLInputElement>("server-url").value.trim(),
        username: byId<HTMLInputElement>("username").value.trim(),
        password: byId<HTMLInputElement>("password").value,
      };
      if (!credentials.host || !credentials.username || !credentials.password) {
        throw new Error("Enter the server URL, username and password.");
      }
      const response = await fetch(buildXtreamApiUrl(credentials, "get_live_streams"));
      if (!response.ok) throw new Error(`Provider request failed (HTTP ${response.status}).`);
      const rows = await response.json() as XtreamLiveStream[];
      channels = rows.map((row) => {
        const id = String(row.stream_id);
        return {
          id: `xt-live:${id}`,
          name: row.name || `Channel ${id}`,
          logoUrl: row.stream_icon || null,
          groupTitle: row.category_name || null,
          streamUrl: buildXtreamStreamUrl(credentials, "live", `${id}.${row.container_extension || "ts"}`),
          epgChannelId: row.epg_channel_id || null,
          type: "TV" as const,
        };
      });
    } else {
      const url = byId<HTMLInputElement>("playlist-url").value.trim();
      if (!isHttpUrl(url)) throw new Error("Enter a valid HTTP or HTTPS playlist URL.");
      const response = await fetch(url);
      if (!response.ok) throw new Error(`Playlist request failed (HTTP ${response.status}).`);
      channels = parseM3u(await response.text());
    }

    if (channels.length === 0) throw new Error("No channels were found in this source.");
    populateCategories();
    setup.hidden = true;
    catalogue.hidden = false;
    search.value = "";
    category.value = "";
    render();
  } catch (error) {
    formError.textContent = error instanceof TypeError
      ? "The browser could not access this provider. CORS restrictions may block playlist/API requests; a platform networking adapter or approved proxy may be required."
      : error instanceof Error ? error.message : "Could not load this source.";
  } finally {
    busy = false;
    connect.disabled = false;
    connect.textContent = "Save and connect";
  }
}

function isHttpUrl(value: string): boolean {
  try {
    const url = new URL(value);
    return ["http:", "https:"].includes(url.protocol) && Boolean(url.hostname);
  } catch { return false; }
}

function populateCategories(): void {
  const names = [...new Set(channels.map((item) => item.groupTitle).filter((value): value is string => Boolean(value)))].sort();
  category.replaceChildren(new Option("All categories", ""));
  for (const name of names) category.add(new Option(name, name));
}

function render(): void {
  const query = search.value.trim().toLocaleLowerCase();
  const group = category.value;
  const visible = channels.filter((item) =>
    (!query || item.name.toLocaleLowerCase().includes(query)) &&
    (!group || item.groupTitle === group),
  );
  count.textContent = `${visible.length} of ${channels.length} channels`;
  grid.replaceChildren();
  if (visible.length === 0) {
    const empty = document.createElement("p");
    empty.className = "empty";
    empty.textContent = "No channels match your search.";
    grid.append(empty);
    return;
  }
  for (const channel of visible) {
    const card = document.createElement("article");
    card.className = "channel-card";
    const logo = document.createElement("div");
    logo.className = "channel-logo";
    if (channel.logoUrl) {
      const image = document.createElement("img");
      image.src = channel.logoUrl;
      image.alt = "";
      image.loading = "lazy";
      image.onerror = () => { image.remove(); logo.textContent = channel.name.slice(0, 1).toUpperCase(); };
      logo.append(image);
    } else logo.textContent = channel.name.slice(0, 1).toUpperCase();

    const details = document.createElement("div");
    details.className = "channel-details";
    const title = document.createElement("h3");
    title.textContent = channel.name;
    const subtitle = document.createElement("p");
    subtitle.textContent = channel.groupTitle || "Uncategorised";
    details.append(title, subtitle);

    const button = document.createElement("button");
    button.className = "play";
    button.type = "button";
    button.textContent = "Play";
    button.addEventListener("click", () => void playChannel(channel));
    card.append(logo, details, button);
    grid.append(card);
  }
}

async function playChannel(channel: PlaylistChannel): Promise<void> {
  playerTitle.textContent = channel.name;
  playerError.textContent = "";
  playerModal.hidden = false;
  player.src = channel.streamUrl;
  try {
    await player.play();
  } catch {
    playerError.textContent = "Playback could not start. This stream may require a platform-specific media engine.";
  }
}

function stopPlayer(): void {
  player.pause();
  player.removeAttribute("src");
  player.load();
  playerModal.hidden = true;
  playerError.textContent = "";
}

document.addEventListener("keydown", (event) => {
  if ((event.key === "Escape" || event.key === "Backspace") && !playerModal.hidden) {
    event.preventDefault();
    stopPlayer();
    return;
  }
  if (!["ArrowDown", "ArrowUp", "ArrowLeft", "ArrowRight"].includes(event.key)) return;
  if (event.target instanceof HTMLInputElement || event.target instanceof HTMLSelectElement || event.target === player) return;
  const controls = [...document.querySelectorAll<HTMLElement>(
    'button:not([disabled]), input:not([disabled]), select:not([disabled])',
  )].filter((node) => node.offsetParent !== null);
  if (controls.length === 0) return;
  const current = controls.indexOf(document.activeElement as HTMLElement);
  const forward = event.key === "ArrowDown" || event.key === "ArrowRight";
  const next = current < 0 ? 0 : Math.max(0, Math.min(controls.length - 1, current + (forward ? 1 : -1)));
  event.preventDefault();
  controls[next]?.focus();
});

function dispose(): void { player.pause(); }
window.addEventListener("beforeunload", dispose);
