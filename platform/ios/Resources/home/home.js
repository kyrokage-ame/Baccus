"use strict";
const KEY = "baccus.home.widgets";
const NEWS_FEED = "https://www3.nhk.or.jp/rss/news/cat0.xml";
function stored() {
  try {
    const value = JSON.parse(localStorage.getItem(KEY));
    return Array.isArray(value) ? value : null;
  } catch (e) { return null; }
}
let widgets = Array.isArray(window.__baccusHomeWidgets)
  ? window.__baccusHomeWidgets : stored();
if (!widgets) widgets = [];
const grid = document.getElementById("grid");
const speed = document.getElementById("speed");
const info = document.getElementById("info");
function config() { return window.__baccusFeatureConfig || {}; }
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
    let text = null;
    if (window.BaccusBridge) {
      text = await new Promise((resolve) => {
        const id = "f" + Date.now() + Math.random().toString(36).slice(2);
        window.__baccusFeedCallbacks = window.__baccusFeedCallbacks || {};
        window.__baccusFeedCallbacks[id] = resolve;
        window.BaccusBridge.postMessage(JSON.stringify(
          {name: "baccus", body: {kind: "feed", id, url: feed}}));
        setTimeout(() => {
          if (window.__baccusFeedCallbacks[id]) {
            delete window.__baccusFeedCallbacks[id];
            resolve(null);
          }
        }, 20000);
      });
    }
    if (!text) {
      const res = await fetch(feed);
      text = await res.text();
    }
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
function applyStart() {
  const c = config();
  const wall = c.startWallpaper || "グラデーション";
  const walls = {
    "グラデーション": "linear-gradient(160deg,#eaf2ff,#f5f5f7)",
    "ダーク": "#1c1b22", "ライト": "#f5f5f7", "ネオン": "linear-gradient(160deg,#12002e,#003b4f)",
    "黒": "#000", "白": "#fff", "青": "#0a2a5e", "赤": "#5e0a14"
  };
  if (!window.__baccusPhotoTheme) document.body.style.background = walls[wall] || walls["グラデーション"];
  if (["ダーク", "ネオン", "黒", "青", "赤"].includes(wall)) document.body.style.color = "#fff";
  const blur = Number(c.start211) || 0;
  const dark = Number(c.start212);
  if (blur) document.body.style.backdropFilter = "blur(" + blur + "px)";
  if (!isNaN(dark) && dark !== 20) document.body.style.filter = "brightness(" + (100 - dark + 20) + "%)";
  document.body.style.overflow = c.start220 ? "auto" : "";
  const mode = c.speedDial || "スピードダイヤル";
  const data = window.__baccusHomeData || {};
  let entries = [];
  if (mode === "スピードダイヤル" || mode === "ショートカット" || mode === "すべて") entries = entries.concat(data.bookmarks || []);
  if (mode === "よく見るサイト" || mode === "すべて") entries = entries.concat(data.history || []);
  const count = Math.max(1, Math.min(24, Number(c.start203) || 8));
  entries = entries.slice(0, count);
  const cols = Math.max(2, Math.min(8, Number(c.start201) || 4));
  const size = Math.max(48, Math.min(140, Number(c.start202) || 96));
  speed.textContent = "";
  speed.style.display = entries.length && mode !== "オフ" ? "flex" : "none";
  speed.style.maxWidth = (cols * (size + 14)) + "px";
  for (const entry of entries) {
    const a = el("a");
    a.href = entry.url;
    let host = "";
    try { host = new URL(entry.url).host; } catch (e) {}
    const img = el("img");
    img.width = Math.round(size * 0.62);
    img.height = Math.round(size * 0.62);
    img.src = "https://" + host + "/favicon.ico";
    img.alt = "";
    a.append(img, el("span", null, (entry.title || host).slice(0, 14)));
    speed.append(a);
  }
  const show = c.start204 || "オフ";
  info.textContent = "";
  if (show === "日付" || show === "すべて") info.append(el("div", null, new Date().toLocaleDateString("ja-JP", {dateStyle: "full"})));
  if (show === "検索欄" || show === "すべて") {
    const input = el("input");
    input.placeholder = "検索";
    input.style.cssText = "width:min(520px,90vw);padding:12px 16px;border-radius:999px;border:1px solid #ddd;font-size:16px";
    input.addEventListener("keydown", (e) => {
      if (e.key === "Enter" && input.value.trim()) location.href = "https://duckduckgo.com/?q=" + encodeURIComponent(input.value.trim());
    });
    info.append(input);
  }
  if ((show === "最近の履歴" || show === "すべて") && (data.history || []).length) {
    const card = el("section", "card wide");
    card.append(el("h2", null, "最近の履歴"));
    const list = el("ul");
    for (const entry of data.history.slice(0, 8)) {
      const li = el("li");
      const a = el("a", null, entry.title || entry.url);
      a.href = entry.url;
      li.append(a);
      list.append(li);
    }
    card.append(list);
    grid.append(card);
  }
  if ((show === "最近のブックマーク" || show === "すべて") && (data.bookmarks || []).length) {
    const card = el("section", "card wide");
    card.append(el("h2", null, "ブックマーク"));
    const list = el("ul");
    for (const entry of data.bookmarks.slice(0, 8)) {
      const li = el("li");
      const a = el("a", null, entry.title || entry.url);
      a.href = entry.url;
      li.append(a);
      list.append(li);
    }
    card.append(list);
    grid.append(card);
  }
}
function render() {
  grid.textContent = "";
  applyStart();
  widgets.forEach((w) => {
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
  });
}
window.addEventListener("baccus-home-widgets", (event) => {
  if (!Array.isArray(event.detail)) return;
  widgets = event.detail;
  try { localStorage.setItem(KEY, JSON.stringify(widgets)); } catch (e) {}
  render();
});
render();
