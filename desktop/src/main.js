const API_KEY_STORAGE = "glassMusic.youtubeDataApiKey";
const FAVORITES_STORAGE = "glassMusic.favorites";
const HISTORY_STORAGE = "glassMusic.history";
const PLAYLISTS_STORAGE = "glassMusic.playlists";

const $ = (id) => document.getElementById(id);
const searchInput = $("search-input");
const trackList = $("track-list");
const statusMessage = $("status-message");
const settingsDialog = $("settings-dialog");
const playerDialog = $("player-dialog");

let currentView = "home";
let searchResults = [];
let favorites = readJson(FAVORITES_STORAGE, []);
let history = readJson(HISTORY_STORAGE, []);
let playlists = readJson(PLAYLISTS_STORAGE, []);
let queue = [];
let queueIndex = -1;
let currentTrack = null;
let youtubePlayer = null;
let youtubeApiPromise = null;
let progressTimer = null;
let playerReady = false;

function readJson(key, fallback) {
  try {
    const value = JSON.parse(localStorage.getItem(key) || "null");
    return Array.isArray(value) ? value : fallback;
  } catch {
    return fallback;
  }
}
function saveJson(key, value) {
  localStorage.setItem(key, JSON.stringify(value));
}
function escapeHtml(value) {
  return String(value ?? "").replace(/[&<>"']/g, (char) => ({
    "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;"
  })[char]);
}
function setStatus(message, isError = false) {
  statusMessage.textContent = message;
  statusMessage.classList.toggle("error", isError);
}
function getApiKey() {
  return localStorage.getItem(API_KEY_STORAGE) || "";
}
function updateConnectionLabel() {
  $("connection-label").textContent = getApiKey() ? "YouTube connected" : "API key needed";
}
function getVideoId(value) {
  const text = value.trim();
  if (/^[a-zA-Z0-9_-]{11}$/.test(text)) return text;
  try {
    const url = new URL(text);
    if (url.hostname.includes("youtu.be")) return url.pathname.split("/").filter(Boolean)[0] || "";
    if (url.hostname.includes("youtube.com")) {
      if (url.pathname === "/watch") return url.searchParams.get("v") || "";
      const parts = url.pathname.split("/").filter(Boolean);
      if (["embed", "shorts", "live"].includes(parts[0])) return parts[1] || "";
    }
  } catch {}
  return "";
}
function formatTime(seconds) {
  if (!Number.isFinite(seconds) || seconds < 0) return "0:00";
  const mins = Math.floor(seconds / 60);
  const secs = Math.floor(seconds % 60).toString().padStart(2, "0");
  return mins + ":" + secs;
}
function showPage(view) {
  currentView = view;
  document.querySelectorAll(".nav-item").forEach((button) => {
    button.classList.toggle("active", button.dataset.view === view);
  });
  const title = view === "favorites" ? "Favorite tracks" : view === "library" ? "My media library" : "Special for you";
  $("page-title").textContent = title;
  $("list-title").textContent = view === "favorites" ? "Your favourites" : view === "library" ? "Recently played" : "Playlist";
  $("page-subtitle").textContent = view === "favorites"
    ? "The tracks you have saved."
    : view === "library" ? "Your recently discovered music." : "A little space for whatever you feel like hearing.";
  if (view === "favorites") renderTracks(favorites, "No favourites yet. Use the heart beside a track to save it.");
  else if (view === "library") renderTracks(history, "Play a track to start building your listening history.");
  else renderTracks(searchResults, "Search for a song, artist or soundtrack to fill this space.");
}
function renderTracks(tracks, emptyCopy) {
  $("result-count").textContent = tracks.length ? tracks.length + " tracks" : "Search to find music";
  if (!tracks.length) {
    trackList.innerHTML = '<div class="empty-state"><div class="empty-orb"><span>♫</span></div><strong>Your next favourite is out there.</strong><p>' + escapeHtml(emptyCopy) + '</p><button id="empty-search-button" class="soft-button">Start searching</button></div>';
    $("empty-search-button").addEventListener("click", () => searchInput.focus());
    return;
  }
  trackList.innerHTML = tracks.map((track, index) => {
    const isCurrent = currentTrack && currentTrack.id === track.id;
    const liked = favorites.some((item) => item.id === track.id);
    return '<div class="track-row ' + (isCurrent ? "current" : "") + '" data-index="' + index + '">' +
      '<span class="track-number">' + String(index + 1).padStart(2, "0") + '</span>' +
      '<div class="track-title"><img class="track-thumb" src="' + escapeHtml(track.thumbnail || "") + '" alt=""><div class="track-meta"><strong>' + escapeHtml(track.title) + '</strong><small>' + escapeHtml(track.channel || "YouTube") + '</small></div></div>' +
      '<span class="track-channel">' + escapeHtml(track.channel || "YouTube") + '</span>' +
      '<span class="track-duration">' + escapeHtml(track.duration || "—:—") + '</span>' +
      '<span class="row-actions"><button class="row-action play-row" title="Play" aria-label="Play">▶</button><button class="row-action favorite-row ' + (liked ? "liked" : "") + '" title="Favorite" aria-label="Favorite">' + (liked ? "♥" : "♡") + '</button></span>' +
      '</div>';
  }).join("");
  trackList.querySelectorAll(".track-row").forEach((row) => {
    const track = tracks[Number(row.dataset.index)];
    row.querySelector(".play-row").addEventListener("click", () => playFromList(tracks, Number(row.dataset.index)));
    row.querySelector(".favorite-row").addEventListener("click", () => toggleFavorite(track));
    row.addEventListener("dblclick", () => playFromList(tracks, Number(row.dataset.index)));
  });
}
function normalizeSearchResult(item) {
  const id = item.id?.videoId || item.id || "";
  const snippet = item.snippet || {};
  const thumbnails = snippet.thumbnails || {};
  return {
    id,
    title: snippet.title || item.title || "Untitled video",
    channel: snippet.channelTitle || item.channel || "YouTube",
    thumbnail: thumbnails.high?.url || thumbnails.medium?.url || thumbnails.default?.url || item.thumbnail || "https://img.youtube.com/vi/" + id + "/hqdefault.jpg",
    duration: ""
  };
}
async function searchMusic(query) {
  const trimmed = query.trim();
  if (!trimmed) return;
  const directId = getVideoId(trimmed);
  if (directId) {
    const direct = { id: directId, title: "YouTube video " + directId, channel: "YouTube", thumbnail: "https://img.youtube.com/vi/" + directId + "/hqdefault.jpg", duration: "" };
    searchResults = [direct];
    showPage("home");
    setStatus("Video link detected. Choose the result to open YouTube's player.");
    return;
  }
  const apiKey = getApiKey();
  if (!apiKey) {
    setStatus("Add a YouTube Data API key in Settings to search. You can also paste a YouTube video link or ID.", true);
    openSettings();
    return;
  }
  setStatus("Searching YouTube…");
  $("search-button").disabled = true;
  try {
    const params = new URLSearchParams({
      part: "snippet",
      type: "video",
      videoEmbeddable: "true",
      maxResults: "20",
      q: trimmed,
      regionCode: "FR",
      safeSearch: "strict",
      key: apiKey
    });
    const response = await fetch("https://www.googleapis.com/youtube/v3/search?" + params.toString());
    const data = await response.json();
    if (!response.ok) {
      const reason = data.error?.errors?.[0]?.reason || "";
      if (response.status === 403 && reason === "quotaExceeded") {
        throw new Error("YouTube search quota reached for today. Try again later.");
      }
      if (response.status === 403 || response.status === 400) {
        throw new Error("YouTube rejected the API key. Check that it is valid and YouTube Data API v3 is enabled.");
      }
      throw new Error(data.error?.message || "YouTube search failed (" + response.status + ").");
    }
    searchResults = (data.items || []).map(normalizeSearchResult).filter((item) => item.id);
    showPage("home");
    setStatus(searchResults.length ? "Found " + searchResults.length + " results. Playback opens in YouTube's player." : "No embeddable videos found. Try another search.");
  } catch (error) {
    setStatus(error.message || "Search failed. Check your internet connection and API key.", true);
  } finally {
    $("search-button").disabled = false;
  }
}
function toggleFavorite(track) {
  const exists = favorites.some((item) => item.id === track.id);
  favorites = exists ? favorites.filter((item) => item.id !== track.id) : [track, ...favorites];
  saveJson(FAVORITES_STORAGE, favorites);
  const liked = !!currentTrack && favorites.some((item) => item.id === currentTrack.id);
  $("favorite-current").classList.toggle("liked", liked);
  $("favorite-current").textContent = liked ? "♥" : "♡";
  if (currentView === "favorites") renderTracks(favorites, "No favourites yet. Use the heart beside a track to save it.");
  else if (currentView === "library") renderTracks(history, "Play a track to start building your listening history.");
  else renderTracks(searchResults, "Search for a song, artist or soundtrack to fill this space.");
}
function updateCurrentTrack(track) {
  currentTrack = track;
  $("now-title").textContent = track.title;
  $("now-artist").textContent = track.channel || "YouTube";
  $("dialog-track-title").textContent = track.title;
  $("dialog-track-artist").textContent = track.channel || "YouTube";
  $("now-art").innerHTML = track.thumbnail
    ? '<img src="' + escapeHtml(track.thumbnail) + '" alt="">'
    : "<span>♫</span>";
  const liked = favorites.some((item) => item.id === track.id);
  $("favorite-current").classList.toggle("liked", liked);
  $("favorite-current").textContent = liked ? "♥" : "♡";
  history = [track, ...history.filter((item) => item.id !== track.id)].slice(0, 60);
  saveJson(HISTORY_STORAGE, history);
  renderTracks(currentView === "favorites" ? favorites : currentView === "library" ? history : searchResults,
    currentView === "favorites" ? "No favourites yet." : "Search for music to begin.");
}
function ensureYouTubeApi() {
  if (window.YT && window.YT.Player) return Promise.resolve();
  if (youtubeApiPromise) return youtubeApiPromise;
  youtubeApiPromise = new Promise((resolve, reject) => {
    const existing = document.querySelector('script[data-youtube-api="true"]');
    const timeout = setTimeout(() => reject(new Error("YouTube player API did not load. Check your internet connection.")), 15000);
    window.onYouTubeIframeAPIReady = () => {
      clearTimeout(timeout);
      resolve();
    };
    if (!existing) {
      const script = document.createElement("script");
      script.src = "https://www.youtube.com/iframe_api";
      script.async = true;
      script.dataset.youtubeApi = "true";
      script.onerror = () => {
        clearTimeout(timeout);
        reject(new Error("Could not load YouTube's player API."));
      };
      document.head.appendChild(script);
    }
  });
  return youtubeApiPromise;
}
async function playFromList(tracks, index) {
  queue = tracks.slice();
  queueIndex = index;
  await openCurrentTrack();
}
async function openCurrentTrack() {
  if (queueIndex < 0 || queueIndex >= queue.length) return;
  const track = queue[queueIndex];
  updateCurrentTrack(track);
  if (!playerDialog.open) playerDialog.showModal();
  $("player-error").textContent = "Connecting to YouTube's player…";
  try {
    await ensureYouTubeApi();
    if (!youtubePlayer) {
      youtubePlayer = new window.YT.Player("youtube-player", {
        width: "560",
        height: "315",
        videoId: track.id,
        playerVars: {
          autoplay: 1,
          controls: 1,
          enablejsapi: 1,
          playsinline: 1,
          rel: 0,
          origin: window.location.origin
        },
        events: {
          onReady: (event) => {
            playerReady = true;
            event.target.playVideo();
            $("player-error").textContent = "Playing through YouTube's official embedded player.";
            startProgressUpdates();
          },
          onStateChange: onYouTubeStateChange,
          onError: onYouTubeError
        }
      });
    } else if (playerReady) {
      youtubePlayer.loadVideoById(track.id);
      youtubePlayer.playVideo();
      startProgressUpdates();
    }
  } catch (error) {
    $("player-error").textContent = error.message || "Unable to open YouTube's player.";
  }
}
function onYouTubeStateChange(event) {
  if (!window.YT) return;
  const state = event.data;
  if (state === window.YT.PlayerState.PLAYING) {
    $("play-button").textContent = "Ⅱ";
    $("player-error").textContent = "Playing through YouTube's official embedded player.";
    startProgressUpdates();
  } else if (state === window.YT.PlayerState.PAUSED || state === window.YT.PlayerState.ENDED) {
    $("play-button").textContent = "▶";
    stopProgressUpdates();
    if (state === window.YT.PlayerState.ENDED) playNext();
  } else if (state === window.YT.PlayerState.BUFFERING) {
    $("player-error").textContent = "Buffering…";
  }
}
function onYouTubeError(event) {
  const messages = {
    2: "This video ID is invalid.",
    5: "The YouTube HTML5 player could not play this video.",
    100: "This video is unavailable, private or has been removed.",
    101: "The creator does not allow this video to play in embedded players.",
    150: "The creator does not allow this video to play in embedded players.",
    153: "YouTube could not identify the app origin. Update WebView2 and try again."
  };
  $("player-error").textContent = messages[event.data] || "YouTube could not play this video (error " + event.data + ").";
}
function startProgressUpdates() {
  stopProgressUpdates();
  progressTimer = setInterval(updateProgress, 700);
}
function stopProgressUpdates() {
  if (progressTimer) clearInterval(progressTimer);
  progressTimer = null;
}
function updateProgress() {
  if (!youtubePlayer || !playerReady || typeof youtubePlayer.getCurrentTime !== "function") return;
  try {
    const current = youtubePlayer.getCurrentTime() || 0;
    const duration = youtubePlayer.getDuration() || 0;
    $("current-time").textContent = formatTime(current);
    $("total-time").textContent = duration ? formatTime(duration) : "—:—";
    $("progress-fill").style.width = duration ? Math.min(100, (current / duration) * 100) + "%" : "0%";
  } catch {}
}
function playNext() {
  if (queueIndex + 1 < queue.length) {
    queueIndex += 1;
    updateCurrentTrack(queue[queueIndex]);
    if (playerReady && youtubePlayer) youtubePlayer.loadVideoById(queue[queueIndex].id);
  }
}
function playPrevious() {
  if (queueIndex > 0) {
    queueIndex -= 1;
    updateCurrentTrack(queue[queueIndex]);
    if (playerReady && youtubePlayer) youtubePlayer.loadVideoById(queue[queueIndex].id);
  }
}
function openSettings() {
  $("api-key-input").value = getApiKey();
  $("settings-status").textContent = "";
  if (!settingsDialog.open) settingsDialog.showModal();
}
function createPlaylist() {
  const name = window.prompt("Name your playlist");
  if (!name || !name.trim()) return;
  playlists.unshift({ id: String(Date.now()), name: name.trim(), tracks: [] });
  saveJson(PLAYLISTS_STORAGE, playlists);
  setStatus('Created playlist "' + name.trim() + '".');
}

$("search-button").addEventListener("click", () => searchMusic(searchInput.value));
searchInput.addEventListener("keydown", (event) => {
  if (event.key === "Enter") searchMusic(searchInput.value);
});
$("settings-button").addEventListener("click", openSettings);
$("top-settings-button").addEventListener("click", openSettings);
$("save-api-key").addEventListener("click", () => {
  const key = $("api-key-input").value.trim();
  if (!key) {
    $("settings-status").textContent = "Paste your API key, or remove the saved key.";
    return;
  }
  localStorage.setItem(API_KEY_STORAGE, key);
  updateConnectionLabel();
  $("settings-status").textContent = "Saved on this device.";
  setStatus("YouTube search is ready.");
  settingsDialog.close();
});
$("clear-api-key").addEventListener("click", () => {
  localStorage.removeItem(API_KEY_STORAGE);
  $("api-key-input").value = "";
  updateConnectionLabel();
  $("settings-status").textContent = "API key removed from this device.";
});
$("toggle-key-visibility").addEventListener("click", () => {
  const input = $("api-key-input");
  input.type = input.type === "password" ? "text" : "password";
  $("toggle-key-visibility").textContent = input.type === "password" ? "Show" : "Hide";
});
$("favorite-current").addEventListener("click", () => {
  if (currentTrack) toggleFavorite(currentTrack);
});
$("open-player-button").addEventListener("click", () => {
  if (currentTrack && queueIndex >= 0) {
    if (!playerDialog.open) playerDialog.showModal();
    if (youtubePlayer && playerReady) youtubePlayer.playVideo();
  } else {
    setStatus("Search for a track and choose Play first.");
  }
});
$("play-button").addEventListener("click", () => {
  if (youtubePlayer && playerReady) {
    if (youtubePlayer.getPlayerState() === window.YT.PlayerState.PLAYING) youtubePlayer.pauseVideo();
    else {
      if (!playerDialog.open) playerDialog.showModal();
      youtubePlayer.playVideo();
    }
  } else if (queue.length && queueIndex >= 0) {
    openCurrentTrack();
  } else {
    setStatus("Search for music and select a track first.");
  }
});
$("next-button").addEventListener("click", playNext);
$("previous-button").addEventListener("click", playPrevious);
$("create-playlist").addEventListener("click", createPlaylist);
$("clear-list").addEventListener("click", () => {
  searchResults = [];
  if (currentView === "home") renderTracks([], "Search to find music.");
  setStatus("Search results cleared.");
});
document.querySelectorAll(".nav-item").forEach((button) => button.addEventListener("click", () => showPage(button.dataset.view)));
document.querySelectorAll("[data-query]").forEach((button) => button.addEventListener("click", () => {
  searchInput.value = button.dataset.query;
  showPage("home");
  searchMusic(button.dataset.query);
}));
playerDialog.addEventListener("close", () => {
  if (youtubePlayer && playerReady) youtubePlayer.pauseVideo();
});
$("close-player").addEventListener("click", () => {
  if (youtubePlayer && playerReady) youtubePlayer.pauseVideo();
});
window.addEventListener("beforeunload", () => {
  stopProgressUpdates();
  if (youtubePlayer && playerReady) youtubePlayer.destroy();
});
updateConnectionLabel();
showPage("home");