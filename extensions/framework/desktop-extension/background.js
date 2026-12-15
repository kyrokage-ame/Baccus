const DEFAULTS = {
  themeId: "theme.white",
  styleId: "white",
  iconVariant: "white",
  tabListButton: false,
  sidebarItems: ["tabs", "bookmarks", "history", "extensions", "downloads", "settings"],
  myItems: null,
  pinnedItems: null,
  pinnedVisible: true,
  tor: false,
  jitOff: false,
  torStatus: "off",
  accent: "",
  cornerRadius: 24,
  spacing: 10,
  fontScale: 1.0,
  features: {},
  userScripts: [],
  themePhoto: "",
  themePhotoEnabled: false,
  themePhotoOverlay: 40,
  themePhotoBlur: 6,
  themePhotoBrightness: 0,
  themePhotoDark: true,
  themePhotoLum: 0.35
};

async function getState() {
  const stored = await browser.storage.local.get(DEFAULTS);
  return Object.assign({}, DEFAULTS, stored);
}

function blend(hex, base, ratio) {
  const parse = (value) => {
    const m = /^#([0-9a-f]{6})$/i.exec(value || "");
    if (!m) return null;
    const n = parseInt(m[1], 16);
    return [(n >> 16) & 255, (n >> 8) & 255, n & 255];
  };
  const fg = parse(hex);
  const bg = parse(base);
  if (!fg || !bg) return hex;
  const mixed = fg.map((v, i) => Math.round(v * ratio + bg[i] * (1 - ratio)));
  return "#" + mixed.map((v) => v.toString(16).padStart(2, "0")).join("");
}
function themeColors(theme, accent) {
  const a = accent || theme.accent;
  const soft = blend(a, theme.background, 0.10);
  const border = blend(a, theme.background, 0.35);
  return {
    colors: {
      frame: theme.toolbar,
      frame_inactive: theme.toolbar,
      toolbar: theme.toolbar,
      toolbar_text: theme.foreground,
      toolbar_field: theme.dark ? theme.background : "#f0f0f4",
      toolbar_field_text: theme.foreground,
      toolbar_field_focus: theme.dark ? theme.background : "#f0f0f4",
      toolbar_field_border_focus: a,
      tab_background_text: theme.foreground,
      tab_selected: theme.dark ? theme.toolbar : "#ffffff",
      tab_text: theme.foreground,
      tab_line: a,
      icons: theme.foreground,
      icons_attention: a,
      button_background_hover: theme.dark ? blend(a, theme.background, 0.25) : soft,
      button_background_active: a,
      popup: theme.background,
      popup_text: theme.foreground,
      popup_border: border,
      popup_highlight: theme.dark ? blend(a, theme.background, 0.25) : soft,
      popup_highlight_text: theme.foreground,
      sidebar: theme.background,
      sidebar_text: theme.foreground,
      sidebar_border: border,
      sidebar_highlight: theme.dark ? blend(a, theme.background, 0.25) : soft,
      sidebar_highlight_text: theme.foreground,
      ntp_background: theme.background,
      ntp_text: theme.foreground,
      bookmark_text: theme.foreground
    }
  };
}

let photoThemeCache = { key: "", image: "" };
async function photoThemeImage(state) {
  const key = [state.themePhoto.length, state.themePhotoOverlay,
    state.themePhotoBlur, state.themePhotoBrightness,
    state.themePhotoDark].join("/");
  if (photoThemeCache.key === key) return photoThemeCache.image;
  const img = new Image();
  await new Promise((resolve, reject) => {
    img.onload = resolve;
    img.onerror = reject;
    img.src = state.themePhoto;
  });
  const canvas = document.createElement("canvas");
  canvas.width = 1280;
  canvas.height = 720;
  const ctx = canvas.getContext("2d");
  ctx.filter = "blur(" + state.themePhotoBlur + "px) brightness("
    + (1 + state.themePhotoBrightness / 100) + ")";
  const scale = Math.max(canvas.width / img.width,
    canvas.height / img.height) * 1.05;
  const width = img.width * scale;
  const height = img.height * scale;
  ctx.drawImage(img, (canvas.width - width) / 2,
    (canvas.height - height) / 2, width, height);
  ctx.filter = "none";
  ctx.fillStyle = state.themePhotoDark
    ? "rgba(0,0,0," + state.themePhotoOverlay / 100 + ")"
    : "rgba(255,255,255," + state.themePhotoOverlay / 100 + ")";
  ctx.fillRect(0, 0, canvas.width, canvas.height);
  const image = canvas.toDataURL("image/jpeg", 0.78);
  photoThemeCache = { key, image };
  return image;
}
async function applyTheme(state) {
  const theme = BACCUS_DATA.themes.find((t) => t.id === state.themeId)
    || BACCUS_DATA.themes.find((t) => t.id === "theme.white");
  if (!theme) return;
  if (state.themePhotoEnabled && state.themePhoto) {
    const dark = state.themePhotoDark;
    const surface = dark ? "rgba(28,28,30,0.55)"
      : "rgba(255,255,255,0.55)";
    const solid = dark ? "#1c1c1e" : "#ffffff";
    const text = dark ? "#ffffff" : "#15141a";
    const spec = {
      images: {
        theme_frame: "",
        additional_backgrounds: []
      },
      properties: {
        additional_backgrounds_alignment: ["top"],
        additional_backgrounds_tiling: ["no-repeat"],
        color_scheme: dark ? "dark" : "light",
        content_color_scheme: dark ? "dark" : "light"
      },
      colors: {
        frame: surface,
        frame_inactive: surface,
        toolbar: surface,
        toolbar_text: text,
        toolbar_field: dark ? "rgba(58,58,60,0.72)"
          : "rgba(240,240,244,0.72)",
        toolbar_field_text: text,
        toolbar_field_focus: dark ? "rgba(58,58,60,0.85)"
          : "rgba(240,240,244,0.85)",
        toolbar_field_border_focus: state.accent || theme.accent,
        tab_background_text: text,
        tab_selected: dark ? "rgba(58,58,60,0.72)"
          : "rgba(240,240,244,0.72)",
        tab_text: text,
        tab_line: state.accent || theme.accent,
        icons: text,
        icons_attention: state.accent || theme.accent,
        button_background_hover: dark ? "rgba(58,58,60,0.72)"
          : "rgba(240,240,244,0.72)",
        button_background_active: dark ? "rgba(72,72,74,0.85)"
          : "rgba(224,224,230,0.85)",
        popup: solid,
        popup_text: text,
        popup_border: state.accent || theme.accent,
        popup_highlight: dark ? "#3a3a46" : "#e8f0fe",
        popup_highlight_text: text,
        sidebar: surface,
        sidebar_text: text,
        sidebar_border: state.accent || theme.accent,
        sidebar_highlight: dark ? "rgba(58,58,60,0.72)"
          : "rgba(240,240,244,0.72)",
        sidebar_highlight_text: text,
        ntp_background: solid,
        ntp_text: text,
        bookmark_text: text
      }
    };
    try {
      const image = await photoThemeImage(state);
      spec.images.theme_frame = image;
      spec.images.additional_backgrounds = [image];
      await browser.theme.update(spec);
    } catch (e) {
      delete spec.images;
      delete spec.properties;
      try { await browser.theme.update(spec); } catch (e2) {}
    }
    return;
  }
  if (theme.id === "theme.system") {
    await browser.theme.reset();
    return;
  }
  await browser.theme.update(themeColors(theme, state.accent));
}

async function applyIcon(state) {
  const path = "icons/" + state.iconVariant + "-512.png";
  try { await browser.sidebarAction.setIcon({ path }); } catch (e) {}
}

function pinnedIconPath(item) {
  if (!item) return "icons/rss.svg";
  if (item.k === "rss") return "icons/rss.svg";
  if (item.k === "sec" && item.v === "my") return "icons/my.svg";
  if (item.k === "sec" && item.v === "settings") return "icons/gear.svg";
  if (item.k === "sec" && item.v === "extensions") return "icons/puzzle.svg";
  if (item.k === "act" && item.v === "reload") return "icons/reload.svg";
  if (item.k === "act"
      && (item.v === "openStore" || item.v === "extensions")) {
    return "icons/puzzle.svg";
  }
  if (item.k === "act"
      && (item.v === "openSettings" || item.v === "panel16")) {
    return "icons/gear.svg";
  }
  return "icons/my.svg";
}

function letterIconData(letter) {
  try {
    const canvas = document.createElement("canvas");
    canvas.width = 32;
    canvas.height = 32;
    const ctx = canvas.getContext("2d");
    ctx.strokeStyle = "#15141a";
    ctx.lineWidth = 2.4;
    ctx.beginPath();
    ctx.arc(16, 16, 11, 0, Math.PI * 2);
    ctx.stroke();
    ctx.fillStyle = "#15141a";
    ctx.font = "bold 15px sans-serif";
    ctx.textAlign = "center";
    ctx.textBaseline = "middle";
    ctx.fillText(letter, 16, 17);
    return ctx.getImageData(0, 0, 32, 32);
  } catch (e) {
    return null;
  }
}

async function applyPinned(state) {
  if (!browser.browserAction) return;
  const items = Array.isArray(state.pinnedItems)
    ? state.pinnedItems : baccusDefaultPinnedItems();
  const visible = state.pinnedVisible !== false;
  try {
    if (!visible) {
      await browser.browserAction.setPopup({ popup: "" });
      await browser.browserAction.setTitle({ title: "固定ボタン（非表示）" });
      if (browser.browserAction.disable) {
        await browser.browserAction.disable();
      }
      return;
    }
    if (browser.browserAction.enable) {
      await browser.browserAction.enable();
    }
    if (!items.length) {
      await browser.browserAction.setPopup({ popup: "" });
      await browser.browserAction.setIcon({ path: "icons/rss.svg" });
      await browser.browserAction.setTitle(
        { title: "固定ボタン（設定で追加）" });
      return;
    }
    const first = items[0];
    if (items.length === 1 && first.k === "site") {
      const source = (first.t || first.u || "S")
        .replace(/^https?:\/\//, "");
      const imageData = letterIconData(
        source.slice(0, 1).toUpperCase() || "S");
      if (imageData) {
        await browser.browserAction.setIcon({ imageData });
      } else {
        await browser.browserAction.setIcon({ path: "icons/my.svg" });
      }
    } else {
      await browser.browserAction.setIcon({
        path: items.length === 1 ? pinnedIconPath(first) : "icons/my.svg"
      });
    }
    await browser.browserAction.setTitle({
      title: items.length === 1 ? baccusItemTitle(first)
        : items.map((item) => baccusItemTitle(item)).join(" / ")
    });
    await browser.browserAction.setPopup({
      popup: items.length > 1 || first.k === "rss" ? "pinned.html" : ""
    });
  } catch (e) {}
}

async function runPinnedItem(item, tab) {
  if (!item) return;
  if (item.k === "act") {
    await baccusRunAction(item.v, tab);
    return;
  }
  if (item.k === "sec") {
    if (item.v === "settings") {
      await baccusOpenSettings("");
    } else if (item.v === "store") {
      await browser.tabs.create(
        { url: "https://addons.mozilla.org/firefox/" });
    } else {
      await baccusOpenSidebar(item.v === "widgets" ? "my" : item.v);
    }
    return;
  }
  if (item.k === "site" || item.k === "rss") {
    const target = tab && tab.id != null ? tab
      : (await browser.tabs.query(
          { active: true, currentWindow: true }))[0];
    if (target) await browser.tabs.update(target.id, { url: item.u });
    else await browser.tabs.create({ url: item.u });
  }
}

if (browser.browserAction && browser.browserAction.onClicked) {
  browser.browserAction.onClicked.addListener(async (tab) => {
    const state = await getState();
    const items = Array.isArray(state.pinnedItems)
      ? state.pinnedItems : baccusDefaultPinnedItems();
    if (state.pinnedVisible === false) return;
    if (!items.length) {
      await baccusOpenSettings("my");
      return;
    }
    await runPinnedItem(items[0], tab);
  });
}

let torEnabled = false;
let customProxy = "";
if (browser.proxy && browser.proxy.onRequest) {
  browser.proxy.onRequest.addListener(
    () => {
      if (torEnabled) return { type: "socks", host: "127.0.0.1", port: 9050, proxyDNS: true };
      if (customProxy) {
        try {
          const u = new URL(customProxy);
          return { type: u.protocol.startsWith("socks") ? "socks" : "http", host: u.hostname, port: Number(u.port) || (u.protocol.startsWith("socks") ? 1080 : 8080), proxyDNS: u.protocol.startsWith("socks"), username: decodeURIComponent(u.username || ""), password: decodeURIComponent(u.password || "") };
        } catch (e) {}
      }
      return { type: "direct" };
    },
    { urls: ["<all_urls>"] }
  );
}

let torProbeTimer = null;
let torSince = 0;
async function setTorStatus(status) {
  const stored = await browser.storage.local.get({ torStatus: "off" });
  if (stored.torStatus !== status) {
    await browser.storage.local.set({ torStatus: status });
  }
}
async function probeTor() {
  if (!torEnabled) return;
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 8000);
  try {
    const response = await fetch("https://check.torproject.org/api/ip", {
      cache: "no-store",
      signal: controller.signal
    });
    const data = await response.json();
    await setTorStatus(data && data.IsTor ? "connected" : "failed");
  } catch (e) {
    await setTorStatus(
      Date.now() - torSince > 90000 ? "failed" : "connecting");
  } finally {
    clearTimeout(timeout);
  }
}
function manageTorProbe() {
  if (torEnabled && !torProbeTimer) {
    torSince = Date.now();
    setTorStatus("connecting");
    probeTor();
    torProbeTimer = setInterval(probeTor, 8000);
  } else if (!torEnabled && torProbeTimer) {
    clearInterval(torProbeTimer);
    torProbeTimer = null;
    setTorStatus("off");
  }
}

const registered = new Map();
async function applyUserScripts(state) {
  for (const handle of registered.values()) {
    try { await handle.unregister(); } catch (e) {}
  }
  registered.clear();
  if (!browser.userScripts) return;
  for (const script of state.userScripts) {
    if (!script.enabled) continue;
    const matches = [];
    for (const line of script.code.split("\n")) {
      const m = line.match(/@match\s+(\S+)/);
      if (m) matches.push(m[1]);
    }
    try {
      const handle = await browser.userScripts.register({
        matches: matches.length ? matches : ["<all_urls>"],
        js: [{ code: script.code }],
        runAt: "document_idle"
      });
      registered.set(script.name, handle);
    } catch (e) {}
  }
}

function sendUiState(state) {
  const theme = BACCUS_DATA.themes.find((t) => t.id === state.themeId);
  const payload = {
    toolbar: state.features && state.features.addressBarPosition === "上"
      ? "top" : "bottom",
    tabListButton: !!state.tabListButton,
    styleId: state.styleId,
    accent: state.accent || (theme && theme.accent) || "",
    cornerRadius: state.cornerRadius,
    spacing: state.spacing,
    fontScale: state.fontScale,
    tor: !!state.tor,
    jitOff: !!state.jitOff,
    themePhotoEnabled: !!(state.themePhotoEnabled && state.themePhoto),
    themePhotoDark: !!state.themePhotoDark,
    pinnedVisible: state.pinnedVisible !== false,
    pinnedItems: Array.isArray(state.pinnedItems)
      ? state.pinnedItems : baccusDefaultPinnedItems(),
    searchEngine: state.searchEngine || "DuckDuckGo",
    customSearchTemplate: state.customSearchTemplate || ""
  };
  fetch("https://baccus.invalid/state?d=" +
    encodeURIComponent(JSON.stringify(payload)),
    { mode: "no-cors", cache: "no-store" }).catch(() => {});
}

async function applyAll() {
  await baccusEnsureMyItems();
  const state = await getState();
  torEnabled = !!state.tor;
  customProxy = state.customProxy || "";
  manageTorProbe();
  await applyTheme(state);
  await applyIcon(state);
  await applyPinned(state);
  await applyUserScripts(state);
  sendUiState(state);
}

browser.runtime.onInstalled.addListener(async (details) => {
  await applyAll();
  const shown = await browser.storage.local.get({ welcomeShown: false });
  if (!shown.welcomeShown) {
    await browser.storage.local.set({ welcomeShown: true });
    await browser.tabs.create({ url: browser.runtime.getURL("welcome.html") });
  }
});

const startHandled = new Map();
async function startFrom(tabId) {
  const now = Date.now();
  if (tabId != null && now - (startHandled.get(tabId) || 0) < 3000) return;
  if (tabId != null) startHandled.set(tabId, now);
  await browser.storage.local.set({ welcomeShown: true });
  await browser.tabs.create({ url: browser.runtime.getURL("home.html") });
  if (tabId != null) {
    try { await browser.tabs.remove(tabId); } catch (e) {}
  }
}

async function notifyExt(title, message) {
  try {
    await browser.notifications.create({
      type: "basic", iconUrl: "icons/white-512.png", title, message
    });
  } catch (e) {}
}

async function requestInstall(payload, label) {
  const before = new Set();
  try {
    for (const item of await browser.management.getAll()) {
      if (item.enabled) before.add(item.id);
    }
  } catch (e) {}
  await fetch("https://baccus.invalid/state?d=" + encodeURIComponent(
    JSON.stringify(payload)), { mode: "no-cors", cache: "no-store" })
    .catch(() => {});
  for (let i = 0; i < 120; i++) {
    await new Promise((resolve) => setTimeout(resolve, 1000));
    try {
      const all = await browser.management.getAll();
      const found = all.find((item) => item.enabled
        && item.id !== browser.runtime.id && !before.has(item.id));
      if (found) {
        await notifyExt("Baccusに追加しました",
          (found.name || label) + "（有効）");
        return found;
      }
    } catch (e) {}
  }
  throw new Error(label + " の追加を確認できませんでした。"
    + "設定の拡張機能一覧を確認してください。");
}

function cleanStoreName(title) {
  return (title || "").replace(/\s*[-|].*$/, "")
    .replace(/on the app store.*$/i, "").trim();
}

async function fetchBuffer(url) {
  const response = await fetch(url);
  if (!response.ok) throw new Error("HTTP " + response.status);
  return response.arrayBuffer();
}

async function installFromStore(payload) {
  const store = payload.store || "";
  const url = payload.url || "";
  if (store === "safari") {
    await browser.tabs.create({
      url: browser.runtime.getURL("settings.html#extensions")
    });
    return;
  }
  await notifyExt("Baccusに追加中", payload.title || store);
  if (store === "firefox") {
    const slug = decodeURIComponent(
      (url.match(/\/addon\/([^/?#]+)/) || [])[1] || "");
    if (!slug) throw new Error("アドオンが特定できません");
    const response = await fetch(
      "https://addons.mozilla.org/api/v5/addons/addon/"
      + encodeURIComponent(slug) + "/");
    if (!response.ok) throw new Error("HTTP " + response.status);
    const json = await response.json();
    const xpi = json.current_version.file.url;
    await requestInstall({ type: "ext-install", url: xpi, seed: slug,
      label: slug }, slug);
    return;
  }
  if (store === "chrome") {
    const id = (url.match(/([a-p]{32})(?:[/?#]|$)/) || [])[1];
    if (!id) throw new Error("拡張機能IDが特定できません");
    const crxUrl = "https://clients2.google.com/service/update2/crx"
      + "?response=redirect&acceptformat=crx2,crx3&prodversion=131.0.0.0"
      + "&x=id%3D" + id + "%26installsource%3Dondemand%26uc";
    await requestInstall({ type: "ext-install", url: crxUrl, seed: id,
      label: cleanStoreName(payload.title) || id,
      fallbackName: cleanStoreName(payload.title) }, id);
    return;
  }
  if (store === "opera") {
    const slug = decodeURIComponent(
      (url.match(/\/extensions\/details\/([^/?#]+)/) || [])[1] || "");
    if (!slug) throw new Error("拡張機能が特定できません");
    await requestInstall({ type: "ext-install",
      url: "https://addons.opera.com/extensions/download/"
        + encodeURIComponent(slug) + "/",
      seed: slug, label: cleanStoreName(payload.title) || slug,
      fallbackName: cleanStoreName(payload.title) }, slug);
    return;
  }
  throw new Error("対応していないストアです");
}

browser.runtime.onMessage.addListener((message, sender) => {
  if (message && message.type === "baccus-pinned-run") {
    runPinnedItem(message.item, sender && sender.tab).catch(() => {});
    return;
  }
  if (message && message.type === "baccus-store") {
    installFromStore(message.payload || {}).catch(async (e) => {
      await browser.storage.local.set({
        lastExtError: "追加できませんでした: " + (e && e.message || e)
      });
      await notifyExt("追加できませんでした", String(e && e.message || e));
      browser.tabs.create({
        url: browser.runtime.getURL("settings.html#extensions")
      });
    });
    return;
  }
  if (message && message.type === "baccus-start") {
    startFrom(sender && sender.tab ? sender.tab.id : null);
  }
});


browser.runtime.onStartup.addListener(applyAll);


browser.storage.onChanged.addListener((changes, area) => {
  if (area !== "local") return;
  const keys = Object.keys(changes);
  if (keys.length === 1 && keys[0] === "torStatus") return;
  applyAll();
});

applyAll();

if (browser.management && browser.management.onUninstalled) {
  browser.management.onUninstalled.addListener((info) => {
    fetch("https://baccus.invalid/state?d=" + encodeURIComponent(
      JSON.stringify({ type: "ext-remove", id: info.id })),
      { mode: "no-cors", cache: "no-store" }).catch(() => {});
  });
}
