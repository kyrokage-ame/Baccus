function isHomeUrl(url) {
  return !!url && (url === "home://page" || url === "about:blank"
    || url === "about:newtab" || url === "about:home"
    || url.endsWith("/home.html"));
}
function hostOf(url) {
  if (isHomeUrl(url)) return "home://page";
  if (!url || url.startsWith("moz-extension://")
      || url.startsWith("about:")) return "";
  try { return new URL(url).host; } catch (e) { return url || ""; }
}

let state = {
  sidebarItems: ["tabs", "bookmarks", "history", "extensions", "downloads", "settings"],
  sidebarCurrent: "tabs",
  myItems: null,
  pinnedItems: null,
  pinnedVisible: true,
  tor: false,
  torStatus: "off",
  tabMeta: {},
  currentWorkspace: "",
  features: {},
  userScripts: [],
  accent: "",
  themeId: "theme.white",
  themePhoto: "",
  themePhotoEnabled: false,
  themePhotoOverlay: 40,
  themePhotoBlur: 6,
  themePhotoBrightness: 0,
  themePhotoDark: true,
  themePhotoLum: 0.35
};
function applyPhoto() {
  const root = document.documentElement.style;
  const eff = (state.themePhotoLum || 0.35)
    * (1 + state.themePhotoBrightness / 100)
    * (1 - state.themePhotoOverlay / 100);
  const dark = eff < 0.55;
  const on = !!(state.themePhotoEnabled && state.themePhoto);
  document.body.classList.toggle("photo", on);
  document.body.classList.toggle("dark", on && dark);
  document.body.classList.toggle("light", on && !dark);
  if (!on) return;
  root.setProperty("--baccus-photo", 'url("' + state.themePhoto + '")');
  root.setProperty("--baccus-photo-blur", state.themePhotoBlur + "px");
  root.setProperty("--baccus-photo-brightness",
    String(1 + state.themePhotoBrightness / 100));
  root.setProperty("--baccus-photo-overlay", dark
    ? "rgba(0,0,0," + state.themePhotoOverlay / 100 + ")"
    : "rgba(255,255,255," + state.themePhotoOverlay / 100 + ")");
}
let current = "tabs";
let renderToken = 0;

async function load() {
  await baccusEnsureMyItems();
  state = await browser.storage.local.get(state);
  state.sidebarItems = (state.sidebarItems || [])
    .filter((id) => id !== "my" && id !== "widgets");
  if (!Array.isArray(state.myItems)) state.myItems = baccusDefaultMyItems();
  if (state.sidebarCurrent === "widgets") state.sidebarCurrent = "my";
  if (state.sidebarCurrent === "my") current = "my";
  else if (state.sidebarCurrent
      && state.sidebarItems.includes(state.sidebarCurrent)
      && !state.sidebarCurrent.startsWith("act:")) {
    current = state.sidebarCurrent;
  }
  if (current !== "my"
      && (!state.sidebarItems.includes(current)
      || current.startsWith("act:"))) {
    current = state.sidebarItems.find((id) => !id.startsWith("act:")) || "tabs";
  }
  const theme = BACCUS_DATA.themes.find((t) => t.id === state.themeId);
  document.documentElement.style.setProperty(
    "--baccus-accent",
    state.accent || (theme && theme.accent) || "#0060df");
  const barTop =
    !!(state.features && state.features.addressBarPosition === "上");
  document.body.classList.toggle("pos-top", barTop);
  document.body.classList.toggle("pos-bottom", !barTop);
  applyPhoto();
  renderNav();
  renderContent();
}

function el(tag, cls, text) {
  const node = document.createElement(tag);
  if (cls) node.className = cls;
  if (text != null) node.textContent = text;
  return node;
}

const RAIL_ICONS = {
  tabs: ["M9.5 7h8a2.5 2.5 0 0 1 2.5 2.5v8a2.5 2.5 0 0 1-2.5 2.5h-8"
    + "A2.5 2.5 0 0 1 7 17.5v-8A2.5 2.5 0 0 1 9.5 7Z",
    "M16 7V5.5H6.5A2.5 2.5 0 0 0 4 8v7a2.5 2.5 0 0 0 2.5 2.5H7"],
  bookmarks: ["M6.5 3.5h11V20.5L12 16l-5.5 4.5Z"],
  history: ["M17.75 17.32A7.5 7.5 0 1 1 19.05 9.93",
    "M4 4.5v5h5", "M12 8.5v4l3.5 2"],
  extensions: ["M5 8h4.2c0-1.8 1.2-3 2.8-3s2.8 1.2 2.8 3H19v2.2"
    + "c-1.8 0-3 1.2-3 2.8s1.2 2.8 3 2.8V20H5Z"],
  downloads: ["M12 4v11", "M6.5 10.5 12 16l5.5-5.5", "M4.5 20h15"],
  clock: ["M17.75 17.32A7.5 7.5 0 1 1 19.05 9.93",
    "M4 4.5v5h5", "M12 8.5v4l3.5 2"],
  pdf: ["M6 3.5h8L18.5 8v12.5H6Z", "M14 3.5V8h4.5"],
  store: ["M5 8h14l-1 12.5H6Z", "M8.5 7.5a3.5 4 0 0 1 7 0"],
  userscripts: ["M8.5 7 4 12l4.5 5", "M15.5 7 20 12l-4.5 5",
    "M13.5 5l-3 14"],
  settings: ["M18.11 10.11L20.73 10.86L20.73 13.14L18.11 13.89L17.66 14.99L18.98 17.36L17.36 18.98L14.99 17.66L13.89 18.11L13.14 20.73L10.86 20.73L10.11 18.11L9.01 17.66L6.64 18.98L5.02 17.36L6.34 14.99L5.89 13.89L3.27 13.14L3.27 10.86L5.89 10.11L6.34 9.01L5.02 6.64L6.64 5.02L9.01 6.34L10.11 5.89L10.86 3.27L13.14 3.27L13.89 5.89L14.99 6.34L17.36 5.02L18.98 6.64L17.66 9.01Z", "M15.1 12a3.1 3.1 0 1 1-6.2 0a3.1 3.1 0 0 1 6.2 0Z"],
  my: ["M20.5 12a8.5 8.5 0 1 1-17 0a8.5 8.5 0 0 1 17 0Z",
    "M8 16V8l4 5 4-5v8"],
  search: ["M17 10.5a6.5 6.5 0 1 1-13 0a6.5 6.5 0 0 1 13 0Z",
    "M15.5 15.5 20.5 20.5"],
  plus: ["M12 5v14", "M5 12h14"],
  chevron: ["M10 6l5 6-5 6"],
  x: ["M6 6l12 12", "M18 6 6 18"]
};
function railIcon(id) {
  const paths = RAIL_ICONS[id];
  if (!paths) {
    const span = el("span", "rail-letter", "M");
    return span;
  }
  const svg = document.createElementNS("http://www.w3.org/2000/svg", "svg");
  svg.setAttribute("viewBox", "0 0 24 24");
  svg.setAttribute("fill", "none");
  svg.setAttribute("stroke", "currentColor");
  svg.setAttribute("stroke-width", "1.636");
  svg.setAttribute("stroke-linecap", "round");
  svg.setAttribute("stroke-linejoin", "round");
  svg.setAttribute("class", "rail-icon");
  for (const d of paths) {
    const path = document.createElementNS("http://www.w3.org/2000/svg", "path");
    path.setAttribute("d", d);
    svg.append(path);
  }
  return svg;
}
function renderNav() {
  const nav = document.getElementById("items");
  nav.textContent = "";
  const fixed = new Map(BACCUS_DATA.sidebarItems.map((item) => [item.id, item.name]));
  const actions = new Map((BACCUS_DATA.sidebarActions || []).map((item) => [item.key, item.title]));
  for (const id of state.sidebarItems) {
    const isAction = id.startsWith("act:");
    const name = isAction ? actions.get(id.slice(4)) || id.slice(4) : fixed.get(id) || id;
    const button = el("button", "rail-item");
    button.append(railIcon(id), el("span", "rail-label", name));
    button.setAttribute("selected", String(current === id));
    button.addEventListener("click", async () => {
      if (isAction) {
        await browser.runtime.sendMessage({ type: "baccus-action", key: id.slice(4) });
        return;
      }
      if (id === "settings") {
        await browser.tabs.create(
          { url: browser.runtime.getURL("settings.html") });
        return;
      }
      if (id === "store") {
        await browser.tabs.create(
          { url: "https://addons.mozilla.org/firefox/" });
        return;
      }
      current = id;
      await browser.storage.local.set({ sidebarCurrent: id });
      renderNav();
      renderContent();
    });
    nav.append(button);
  }
  const myNav = document.getElementById("myNav");
  myNav.textContent = "";
  const myButton = el("button", "rail-item my-button");
  const myIcon = railIcon("my");
  myIcon.setAttribute("class", "rail-icon my-icon");
  myButton.append(myIcon, el("span", "rail-label", "My"));
  myButton.setAttribute("selected", String(current === "my"));
  myButton.addEventListener("click", async () => {
    current = "my";
    await browser.storage.local.set({ sidebarCurrent: "my" });
    renderNav();
    renderContent();
  });
  myNav.append(myButton);
}

async function runMyItem(item) {
  if (item.k === "act") {
    await browser.runtime.sendMessage(
      { type: "baccus-action", key: item.v });
    return;
  }
  if (item.k === "sec") {
    if (item.v === "my" || item.v === "widgets") {
      current = "my";
    } else if (item.v === "settings") {
      await browser.tabs.create(
        { url: browser.runtime.getURL("settings.html") });
      return;
    } else if (item.v === "store") {
      await browser.tabs.create(
        { url: "https://addons.mozilla.org/firefox/" });
      return;
    } else {
      current = item.v;
    }
    await browser.storage.local.set({ sidebarCurrent: current });
    renderNav();
    renderContent();
    return;
  }
  if (item.k === "site") {
    const tabs = await browser.tabs.query(
      { active: true, currentWindow: true });
    if (tabs[0]) await browser.tabs.update(tabs[0].id, { url: item.u });
    else await browser.tabs.create({ url: item.u });
    return;
  }
  if (item.k === "rss") renderRss(item);
}

async function renderRss(item) {
  const main = document.getElementById("content");
  main.textContent = "";
  main.className = "";
  const back = el("button", "new-tab", "Myに戻る");
  back.addEventListener("click", () => {
    current = "my";
    renderNav();
    renderContent();
  });
  main.append(el("div", "link", baccusItemTitle(item)), back);
  const status = el("div", "link", "読み込み中");
  main.append(status);
  try {
    const entries = await baccusFetchRss(item.u);
    status.remove();
    if (!entries.length) throw new Error("empty");
    for (const entry of entries) {
      const row = el("div", "link", entry.title);
      row.addEventListener("click",
        () => browser.tabs.create({ url: entry.link }));
      main.append(row);
    }
  } catch (e) {
    status.textContent = "読み込めませんでした";
    const open = el("button", "new-tab", "フィードを開く");
    open.addEventListener("click",
      () => browser.tabs.create({ url: item.u }));
    main.append(open);
  }
}

function myItemValue(item) {
  if (item.k === "act" && item.v === "net17") {
    return !state.tor ? "未接続"
      : state.torStatus === "connected" ? "接続済み" : "未接続";
  }
  if (item.k === "act" && item.v === "desktopSiteToggle") {
    return state.features && state.features.desktopSite ? "オン" : "オフ";
  }
  if (item.k === "act" && item.v === "openStore") return "Firefox";
  return "";
}

function renderMy(main) {
  const search = el("input", "tab-search");
  search.type = "search";
  search.placeholder = "検索";
  const list = el("div");
  const draw = () => {
    const q = search.value.trim().toLowerCase();
    list.textContent = "";
    const runs = [];
    for (const item of state.myItems || []) {
      const category = baccusItemCategory(item);
      const hay = (category + baccusItemTitle(item)
        + (item.u || "") + (item.v || "")).toLowerCase();
      if (q && !hay.includes(q)) continue;
      if (!runs.length || runs[runs.length - 1].category !== category) {
        runs.push({ category, items: [] });
      }
      runs[runs.length - 1].items.push(item);
    }
    let first = true;
    for (const run of runs) {
      const details = el("details", "my-group");
      details.open = !!q || first;
      first = false;
      details.append(el("summary", null, run.category));
      for (const item of run.items) {
        const button = el("button", "my-item");
        button.append(el("span", null, baccusItemTitle(item)),
          el("span", "my-value", myItemValue(item)));
        button.addEventListener("click", () => runMyItem(item));
        details.append(button);
      }
      list.append(details);
    }
    if (!list.children.length) {
      list.append(el("div", "link", "まだありません"));
    }
  };
  search.addEventListener("input", draw);
  const edit = el("button", "new-tab", "Myを編集");
  edit.addEventListener("click", () => browser.tabs.create(
    { url: browser.runtime.getURL("settings.html#my") }));
  const searchCard = el("div", "entry-card");
  const searchRow = el("div", "row");
  const searchIcon = railIcon("search");
  searchIcon.setAttribute("class", "row-icon");
  searchIcon.setAttribute("stroke-width", "1.385");
  searchRow.append(searchIcon, search);
  searchCard.append(searchRow);
  main.append(searchCard, list, edit);
  draw();
}

function tabRow(tab) {
  const row = el("div", "tab");
  row.setAttribute("selected", String(!!tab.active));
  const favicon = el("span", "favicon");
  if (isHomeUrl(tab.url)) {
    favicon.classList.add("home");
    const img = el("img");
    img.src = "icons/white-512.png";
    img.alt = "";
    favicon.append(img);
  } else if (tab.favIconUrl) {
    const img = el("img");
    img.src = tab.favIconUrl;
    img.alt = "";
    img.addEventListener("error", () => {
      img.remove();
      favicon.textContent = (hostOf(tab.url) || "?").slice(0, 1)
        .toUpperCase();
    });
    favicon.append(img);
  } else {
    favicon.textContent = (hostOf(tab.url) || "?").slice(0, 1)
      .toUpperCase();
  }
  const texts = el("span", "texts");
  texts.append(el("span", "title",
    isHomeUrl(tab.url) ? "Home Page" : tab.title || tab.url || ""));
  const meta = state.tabMeta && state.tabMeta[tab.id] || {};
  const badges = [tab.pinned ? "固定" : "", tab.incognito ? "プライベート" : "",
    meta.group ? "グループ:" + meta.group : "",
    meta.workspace ? "ワークスペース:" + meta.workspace : "",
    tab.audible ? "再生中" : "", tab.mutedInfo && tab.mutedInfo.muted ? "ミュート" : ""]
    .filter(Boolean).join(" / ");
  texts.append(el("span", "host",
    tab.discarded ? "停止中" : (badges ? badges + " / " : "") + hostOf(tab.url)));
  row.append(favicon, texts);
  if (tab.discarded) row.classList.add("discarded");
  const close = el("button", "close");
  const closeIcon = railIcon("x");
  closeIcon.setAttribute("stroke-width", "1.2");
  close.append(closeIcon);
  close.setAttribute("aria-label", "閉じる");
  close.addEventListener("click", (event) => {
    event.stopPropagation();
    browser.tabs.remove(tab.id);
  });
  row.append(close);
  let startX = null;
  let dragged = false;
  row.addEventListener("pointerdown", (event) => {
    if (event.target === close) return;
    startX = event.clientX;
    dragged = false;
    row.setPointerCapture(event.pointerId);
  });
  row.addEventListener("pointermove", (event) => {
    if (startX == null) return;
    const dx = event.clientX - startX;
    if (Math.abs(dx) > 8) dragged = true;
    if (dragged) {
      row.style.transform = "translateX(" + dx + "px)";
      row.style.opacity = String(Math.max(0.25, 1 - Math.abs(dx) / 220));
    }
  });
  const finish = (event) => {
    if (startX == null) return;
    const dx = event.clientX - startX;
    startX = null;
    row.style.transform = "";
    row.style.opacity = "";
    if (dx < -64) browser.tabs.remove(tab.id);
    else if (dx > 64 && browser.tabs.discard) {
      browser.tabs.discard(tab.id).then(renderContent, renderContent);
    }
  };
  row.addEventListener("pointerup", finish);
  row.addEventListener("pointercancel", finish);
  row.addEventListener("click", () => {
    if (!dragged) browser.tabs.update(tab.id, { active: true });
  });
  return row;
}

async function renderContent() {
  const token = ++renderToken;
  const main = document.getElementById("content");
  main.textContent = "";
  main.className = "";
  if (current === "my") {
    renderMy(main);
  } else if (current === "tabs") {
    main.className = "layout-bar";
    const tabs = await browser.tabs.query({ currentWindow: true });
    if (token !== renderToken) return;
    main.textContent = "";
    const search = el("input", "tab-search");
    search.type = "search";
    search.placeholder = "タブ検索";
    const list = el("div");
    const draw = () => {
      const q = search.value.trim().toLowerCase();
      list.textContent = "";
      for (const tab of tabs) {
        const meta = state.tabMeta && state.tabMeta[tab.id] || {};
        if (q && !(tab.title + " " + tab.url + " " + (meta.group || "")).toLowerCase().includes(q)) continue;
        list.append(tabRow(tab));
      }
    };
    search.addEventListener("input", draw);
    const searchCard = el("div", "entry-card");
    const searchRow = el("div", "row");
    const searchIcon = railIcon("search");
    searchIcon.setAttribute("class", "row-icon");
    searchIcon.setAttribute("stroke-width", "1.385");
    const chevron = railIcon("chevron");
    chevron.setAttribute("class", "row-chevron");
    chevron.setAttribute("stroke-width", "2");
    searchRow.append(searchIcon, search, chevron);
    searchCard.append(searchRow);
    main.append(searchCard, list);
    draw();
    const actions = el("div", "entry-card");
    const add = el("button", "row");
    const plusIcon = railIcon("plus");
    plusIcon.setAttribute("class", "row-icon");
    plusIcon.setAttribute("stroke-width", "1.385");
    const addTexts = el("span", "row-texts");
    addTexts.append(el("span", "row-title", "新しいタブ"));
    add.append(plusIcon, addTexts);
    add.addEventListener("click", () => browser.tabs.create({}));
    actions.append(add);
    main.append(actions);
  } else if (current === "bookmarks") {
    const recent = await browser.bookmarks.getRecent(50);
    if (token !== renderToken) return;
    main.textContent = "";
    for (const item of recent) {
      const row = el("div", "link", item.title || item.url);
      row.addEventListener("click", () => browser.tabs.create({ url: item.url }));
      main.append(row);
    }
  } else if (current === "history") {
    const items = await browser.history.search({ text: "", maxResults: 50 });
    if (token !== renderToken) return;
    main.textContent = "";
    for (const item of items) {
      const row = el("div", "link", item.title || item.url);
      row.addEventListener("click", () => browser.tabs.create({ url: item.url }));
      main.append(row);
    }
  } else if (current === "downloads") {
    const items = await browser.downloads.search({ limit: 30, orderBy: ["-startTime"] });
    if (token !== renderToken) return;
    main.textContent = "";
    for (const item of items) {
      const name = (item.filename || item.url).split(/[\\/]/).pop();
      const row = el("div", "link", name + "（" + item.state + "）");
      row.addEventListener("click", () => browser.downloads.open(item.id));
      main.append(row);
    }
  } else if (current === "pdf") {
    const wrap = el("div", "action-panel");
    const input = el("input");
    input.type = "file";
    input.accept = "application/pdf,.pdf";
    input.addEventListener("change", () => {
      const file = input.files[0];
      if (file) browser.tabs.create({ url: URL.createObjectURL(file) });
    });
    wrap.append(el("div", "link", "PDFを開く"), input);
    main.append(wrap);
  } else if (current === "store") {
    const button = el("button", "new-tab", "拡張機能ストア");
    button.addEventListener("click", () => browser.tabs.create({
      url: "https://addons.mozilla.org/firefox/"
    }));
    main.append(button);
  } else if (current === "settings") {
    const button = el("button", "new-tab", "設定");
    button.addEventListener("click", () => browser.tabs.create({
      url: browser.runtime.getURL("settings.html")
    }));
    main.append(button);
  } else if (current === "extensions") {
    const all = await browser.management.getAll().catch(() => []);
    if (token !== renderToken) return;
    const list = (all || []).filter((a) => a.type === "extension"
      && a.id !== "baccus@kyrokage-ame");
    if (!list.length) main.append(el("div", "link", "まだありません"));
    for (const addon of list) {
      const row = el("div", "link",
        addon.name + "（" + (addon.enabled ? "有効" : "無効") + "）");
      row.addEventListener("click", () => {
        if (addon.optionsUrl) browser.tabs.create({ url: addon.optionsUrl });
        else browser.tabs.create(
          { url: browser.runtime.getURL("settings.html#extensions") });
      });
      main.append(row);
    }
    const store = el("button", "new-tab", "拡張機能ストアを開く");
    store.addEventListener("click", () => browser.tabs.create(
      { url: "https://addons.mozilla.org/firefox/" }));
    main.append(store);
  } else if (current === "userscripts") {
    const scripts = state.userScripts || [];
    if (!scripts.length) main.append(el("div", "link", "まだありません"));
    for (const script of scripts) {
      const row = el("div", "link",
        script.name + "（" + (script.enabled ? "有効" : "無効") + "）");
      row.addEventListener("click", () => browser.tabs.create(
        { url: browser.runtime.getURL("settings.html#userscripts") }));
      main.append(row);
    }
    const manage = el("button", "new-tab", "ユーザースクリプトを管理");
    manage.addEventListener("click", () => browser.tabs.create(
      { url: browser.runtime.getURL("settings.html#userscripts") }));
    main.append(manage);
  } else if (current === "clock") {
    main.className = "plain";
    const now = new Date();
    main.append(
      el("div", "clock", now.toLocaleTimeString("ja-JP", { hour: "2-digit", minute: "2-digit" })),
      el("div", "date", now.toLocaleDateString("ja-JP"))
    );
  }
}

browser.tabs.onActivated.addListener(() => { if (current === "tabs") renderContent(); });
browser.tabs.onUpdated.addListener(() => { if (current === "tabs") renderContent(); });
browser.tabs.onRemoved.addListener(() => { if (current === "tabs") renderContent(); });
browser.storage.onChanged.addListener((changes, area) => {
  if (area === "local") load();
});

load();

document.addEventListener("pointerdown", (event) => {
  const active = document.activeElement;
  if (active && /^(INPUT|TEXTAREA|SELECT)$/.test(active.tagName)
      && !event.target.closest("header, input, textarea, select, label")) {
    active.blur();
  }
}, true);
if (window.visualViewport) {
  const raise = () => {
    const covered = Math.max(0,
      window.innerHeight - window.visualViewport.height
        - window.visualViewport.offsetTop);
    document.body.style.paddingBottom = covered ? covered + "px" : "";
    document.body.style.height = covered
      ? window.visualViewport.height + "px" : "";
  };
  window.visualViewport.addEventListener("resize", raise);
  window.visualViewport.addEventListener("scroll", raise);
  raise();
}
