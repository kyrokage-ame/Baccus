"use strict";
const KEY = "baccus.home.widgets";
const NEWS_FEED = "https://www3.nhk.or.jp/rss/news/cat0.xml";
function stored() {
  try {
    const value = JSON.parse(localStorage.getItem(KEY));
    return Array.isArray(value) ? value : null;
  } catch (e) {
    return null;
  }
}
let widgets = Array.isArray(window.__baccusHomeWidgets)
  ? window.__baccusHomeWidgets : stored();
const migrated = !Array.isArray(window.__baccusHomeWidgets) && widgets !== null;
if (!widgets) widgets = [];
const grid = document.getElementById("grid");
function save() {
  try { localStorage.setItem(KEY, JSON.stringify(widgets)); } catch (e) {}
  try {
    window.postMessage({__baccusBridge: 1, kind: "homeWidgets",
      json: JSON.stringify(widgets)}, "*");
  } catch (e) {}
}
if (Array.isArray(window.__baccusHomeWidgets)) {
  try { localStorage.setItem(KEY, JSON.stringify(widgets)); } catch (e) {}
} else if (migrated) {
  save();
}
window.addEventListener("baccus-home-widgets", (event) => {
  if (!Array.isArray(event.detail)) return;
  widgets = event.detail;
  try { localStorage.setItem(KEY, JSON.stringify(widgets)); } catch (e) {}
  render();
});
function applyTheme(theme) {
  const root = document.documentElement.style;
  if (!theme || !theme.photo) {
    document.body.classList.remove("photo");
    return;
  }
  const overlay = Math.max(0, Math.min(80, Number(theme.overlay) || 0)) / 100;
  const blur = Math.max(0, Math.min(24, Number(theme.blur) || 0));
  const brightness = 1 + Math.max(-50, Math.min(50,
    Number(theme.brightness) || 0)) / 100;
  root.setProperty("--photo", "url(\"" + theme.photo + "\")");
  root.setProperty("--blur", blur + "px");
  root.setProperty("--brightness", String(brightness));
  if (theme.dark) {
    root.setProperty("--overlay", "rgba(0,0,0," + overlay + ")");
    root.setProperty("--surface", "rgba(28,28,30,.78)");
    root.setProperty("--text", "#fff");
    root.setProperty("--muted", "rgba(235,235,245,.72)");
    root.setProperty("--line", "rgba(255,255,255,.22)");
  } else {
    root.setProperty("--overlay", "rgba(255,255,255," + overlay + ")");
    root.setProperty("--surface", "rgba(255,255,255,.78)");
    root.setProperty("--text", "#111");
    root.setProperty("--muted", "rgba(60,60,67,.72)");
    root.setProperty("--line", "rgba(0,0,0,.14)");
  }
  document.body.classList.add("photo");
}
applyTheme(window.__baccusTheme);
window.addEventListener("baccus-theme", (event) => applyTheme(event.detail));
if (typeof browser !== "undefined" && browser.storage) {
  const themeKeys = {
    themePhoto: "", themePhotoEnabled: false, themePhotoOverlay: 40,
    themePhotoBlur: 6, themePhotoBrightness: 0, themePhotoDark: true
  };
  const loadTheme = () => browser.storage.local.get(themeKeys).then((s) => {
    applyTheme(s.themePhotoEnabled && s.themePhoto ? {
      photo: s.themePhoto, overlay: s.themePhotoOverlay,
      blur: s.themePhotoBlur, brightness: s.themePhotoBrightness,
      dark: s.themePhotoDark
    } : null);
  }).catch(() => {});
  loadTheme();
  browser.storage.onChanged.addListener((changes, area) => {
    if (area !== "local") return;
    if (Object.keys(changes).some((k) => k in themeKeys)) loadTheme();
  });
}
function el(tag, cls, text) {
  const n = document.createElement(tag);
  if (cls) n.className = cls;
  if (text != null) n.textContent = text;
  return n;
}
async function loadFeed(card, feed, count) {
  const list = el("ul");
  list.append(el("li", "muted", "読み込み中"));
  card.append(list);
  try {
    const res = await fetch(feed);
    const text = await res.text();
    const doc = new DOMParser().parseFromString(text, "text/xml");
    const limit = Math.max(1, Math.min(30, Number(count) || 10));
    const items = [...doc.querySelectorAll("item, entry")].slice(0, limit);
    list.textContent = "";
    if (!items.length) list.append(el("li", "muted", "記事がありません"));
    for (const item of items) {
      const title = item.querySelector("title")?.textContent || "";
      let link = item.querySelector("link")?.textContent || "";
      if (!link) link = item.querySelector("link")?.getAttribute("href") || "";
      const li = el("li");
      const a = el("a", null, title);
      a.href = link;
      li.append(a);
      list.append(li);
    }
  } catch (e) {
    list.textContent = "";
    list.append(el("li", "muted", "取得できませんでした"));
  }
}
function render() {
  grid.textContent = "";
  for (const w of widgets) {
    const card = el("section", "card" + (w.size ? " " + w.size : ""));
    card.append(el("h2", null, w.title || w.type));
    if (w.type === "site") {
      const frame = el("iframe");
      frame.loading = "lazy";
      frame.src = w.url || "about:blank";
      card.append(frame);
    } else {
      loadFeed(card, w.feed || NEWS_FEED, w.count);
    }
    grid.append(card);
  }
}
render();
