const $ = (id) => document.getElementById(id);
let state = {};

async function load() {
  await baccusEnsureMyItems();
  state = await browser.storage.local.get({
    themeId: "theme.white", styleId: "white", iconVariant: "white",
tabListButton: false, sidebarItems: ["tabs", "bookmarks", "history", "extensions", "downloads", "settings"],
    myItems: null, pinnedItems: null, pinnedVisible: true,
    tor: false, torStatus: "off", jitOff: false, accent: "", cornerRadius: 24, spacing: 10, fontScale: 1.0,
    features: {}, userScripts: [], searchEngine: "DuckDuckGo", customSearchTemplate: "",
    themePhoto: "", themePhotoEnabled: false, themePhotoOverlay: 40,
    themePhotoBlur: 6, themePhotoBrightness: 0, themePhotoDark: true,
    themePhotoLum: 0.35
  });
  state.sidebarItems = (state.sidebarItems || [])
    .filter((id) => id !== "my" && id !== "widgets");
  if (!Array.isArray(state.myItems)) state.myItems = baccusDefaultMyItems();
  if (!Array.isArray(state.pinnedItems)) {
    state.pinnedItems = baccusDefaultPinnedItems();
  }
  render();
}

async function save(patch) {
  Object.assign(state, patch);
  await browser.storage.local.set(patch);
  render();
}

function el(tag, cls, text) {
  const node = document.createElement(tag);
  if (cls) node.className = cls;
  if (text != null) node.textContent = text;
  return node;
}

function photoDark() {
  const eff = (state.themePhotoLum || 0.35)
    * (1 + state.themePhotoBrightness / 100)
    * (1 - state.themePhotoOverlay / 100);
  return eff < 0.55;
}
function applyPhoto() {
  const root = document.documentElement.style;
  const on = !!(state.themePhotoEnabled && state.themePhoto);
  document.body.classList.toggle("photo", on);
  document.body.classList.toggle("dark", on && photoDark());
  document.body.classList.toggle("light", on && !photoDark());
  if (on) {
    root.setProperty("--baccus-photo", 'url("' + state.themePhoto + '")');
    root.setProperty("--baccus-photo-blur", state.themePhotoBlur + "px");
    root.setProperty("--baccus-photo-brightness",
      String(1 + state.themePhotoBrightness / 100));
    root.setProperty("--baccus-photo-overlay", photoDark()
      ? "rgba(0,0,0," + state.themePhotoOverlay / 100 + ")"
      : "rgba(255,255,255," + state.themePhotoOverlay / 100 + ")");
  }
  for (const prefix of ["themePhoto", "homeWallpaper"]) {
    const preview = $(prefix + "Preview");
    if (state.themePhoto) preview.src = state.themePhoto;
    else preview.removeAttribute("src");
    $(prefix + "Enabled").checked = !!state.themePhotoEnabled;
    $(prefix + "Overlay").value = state.themePhotoOverlay;
    $(prefix + "Blur").value = state.themePhotoBlur;
    $(prefix + "Brightness").value = state.themePhotoBrightness;
  }
}
function resolvedAccent() {
  const theme = BACCUS_DATA.themes.find((t) => t.id === state.themeId);
  return state.accent || (theme && theme.accent) || "#0060df";
}
function render() {
  applyPhoto();
  document.documentElement.style.setProperty(
    "--baccus-accent", resolvedAccent());
  $("tor").checked = !!state.tor;
  $("jitOff").checked = !!state.jitOff;
  $("pinnedVisible").checked = state.pinnedVisible !== false;
  $("torStatus").textContent =
    state.tor && state.torStatus === "connected" ? "接続済み" : "未接続";
  $("toolbarPosition").value =
    state.features.addressBarPosition === "上" ? "上" : "下";
  $("tabListButton").checked = !!state.tabListButton;
  $("accent").value = resolvedAccent();
  $("cornerRadius").value = state.cornerRadius;
  $("spacing").value = state.spacing;
  $("fontScale").value = state.fontScale;

  const engineSelect = $("searchEngine");
  if (!engineSelect.options.length) {
    for (const name of ["DuckDuckGo","Google","Bing","Yahoo! JAPAN","Brave",
        "Startpage","Ecosia","Mojeek","Yandex","Baidu","Naver","Qwant",
        "Swisscows","MetaGer","SearXNG","Wikipedia","YouTube","GitHub","カスタム"]) {
      const option = el("option", null, name);
      option.value = name;
      engineSelect.append(option);
    }
    engineSelect.addEventListener("change", () =>
      save({ searchEngine: engineSelect.value }));
    $("customSearch").addEventListener("change", () =>
      save({ customSearchTemplate: $("customSearch").value.trim() }));
  }
  engineSelect.value = state.searchEngine || "DuckDuckGo";
  $("customSearch").value = state.customSearchTemplate || "";
  const sidebarBox = $("sidebarItems");
  sidebarBox.textContent = "";
  const fixedNames = new Map(BACCUS_DATA.sidebarItems.map((item) => [item.id, item.name]));
  const actionNames = new Map((BACCUS_DATA.sidebarActions || []).map((item) => [item.key, item.title]));
  const sidebarName = (id) => id.startsWith("act:") ? actionNames.get(id.slice(4)) || id.slice(4) : fixedNames.get(id) || id;
  state.sidebarItems.forEach((id, index) => {
    const row = el("div", "row");
    row.append(el("span", null, sidebarName(id)));
    const controls = el("span");
    const up = el("button", null, "↑");
    up.disabled = index === 0;
    up.addEventListener("click", () => {
      const items = [...state.sidebarItems];
      [items[index - 1], items[index]] = [items[index], items[index - 1]];
      save({ sidebarItems: items });
    });
    const down = el("button", null, "↓");
    down.disabled = index === state.sidebarItems.length - 1;
    down.addEventListener("click", () => {
      const items = [...state.sidebarItems];
      [items[index + 1], items[index]] = [items[index], items[index + 1]];
      save({ sidebarItems: items });
    });
    const remove = el("button", null, "削除");
    remove.addEventListener("click", () => save({ sidebarItems: state.sidebarItems.filter((item) => item !== id) }));
    controls.append(up, down, remove);
    row.append(controls);
    sidebarBox.append(row);
  });
  const actionBox = $("sidebarActions");
  actionBox.textContent = "";
  const sidebarQuery = ($("sidebarSearch").value || "").trim().toLowerCase();
  const candidates = [
    ...BACCUS_DATA.sidebarItems
      .filter((item) => item.id !== "my" && item.id !== "widgets")
      .map((item) => ({ id: item.id, title: item.name, category: "基本" })),
    ...(BACCUS_DATA.sidebarActions || []).map((item) => ({ id: "act:" + item.key, title: item.title, category: item.category || "" }))
  ].filter((item) => !state.sidebarItems.includes(item.id))
    .filter((item) => !sidebarQuery || (item.category + item.title + item.id).toLowerCase().includes(sidebarQuery));
  for (const item of candidates.slice(0, 160)) {
    const row = el("div", "row");
    row.append(el("span", null, item.title + (item.category ? "（" + item.category + "）" : "")));
    const add = el("button", null, "追加");
    add.addEventListener("click", () => save({ sidebarItems: [...state.sidebarItems, item.id] }));
    row.append(add);
    actionBox.append(row);
  }
  if (!candidates.length) actionBox.append(el("div", "row", "追加できる操作はありません"));

  const styleList = $("styleList");
  styleList.textContent = "";
  for (const style of BACCUS_DATA.styles) {
    const chip = el("button", "chip", style.name);
    chip.setAttribute("selected", String(state.styleId === style.id));
    chip.addEventListener("click", () => save({
      styleId: style.id,
      accent: style.accent,
      cornerRadius: style.cornerRadius,
      spacing: style.spacing,
      fontScale: style.fontScale,
      themeId: style.dark ? "theme.dark" : "theme.white",
      features: { ...state.features,
        addressBarPosition: style.addressBarPosition || "下" }
    }));
    styleList.append(chip);
  }

  const themeList = $("themeList");
  themeList.textContent = "";
  for (const theme of BACCUS_DATA.themes) {
    const card = el("div", "card");
    const swatch = el("div", "swatch");
    swatch.style.background =
      "linear-gradient(135deg," + theme.toolbar + " 55%," + theme.accent + " 55%)";
    card.append(swatch, el("div", null, theme.name));
    card.setAttribute("selected",
      String(!state.themePhotoEnabled && state.themeId === theme.id));
    card.addEventListener("click", () =>
      save({ themeId: theme.id, accent: "", themePhotoEnabled: false }));
    themeList.append(card);
  }

  const iconList = $("iconList");
  iconList.textContent = "";
  for (const icon of BACCUS_DATA.icons) {
    const card = el("div", "card");
    card.setAttribute("selected", String(state.iconVariant === icon.id));
    const img = el("img");
    img.src = "icons/" + icon.id + "-512.png";
    img.alt = icon.name;
    const download = el("button", null, "保存");
    download.addEventListener("click", (event) => {
      event.stopPropagation();
      browser.downloads.download({
        url: browser.runtime.getURL("icons/" + icon.id + "-512.png"),
        filename: "baccus-" + icon.id + ".png"
      });
    });
    card.append(img, el("div", null, icon.name), download);
    card.addEventListener("click", () => save({ iconVariant: icon.id }));
    iconList.append(card);
  }

  renderMyEditors();
  renderHome();
  renderFeatures();
  renderScripts();
}


function itemRow(pinned, items, item, index) {
  const key = pinned ? "pinnedItems" : "myItems";
  const row = el("div", "row");
  const label = baccusItemTitle(item) + "（" + baccusItemCategory(item)
    + ((item.k === "site" || item.k === "rss") ? "・" + item.u : "")
    + "）";
  row.append(el("span", null, label));
  const controls = el("span");
  const up = el("button", null, "↑");
  up.disabled = index === 0;
  up.addEventListener("click", () => {
    const next = [...items];
    [next[index - 1], next[index]] = [next[index], next[index - 1]];
    save({ [key]: next });
  });
  const down = el("button", null, "↓");
  down.disabled = index === items.length - 1;
  down.addEventListener("click", () => {
    const next = [...items];
    [next[index + 1], next[index]] = [next[index], next[index + 1]];
    save({ [key]: next });
  });
  const remove = el("button", null, "削除");
  remove.addEventListener("click", () => save({
    [key]: items.filter((_, i) => i !== index)
  }));
  controls.append(up, down);
  if (item.k === "site" || item.k === "rss") {
    const edit = el("button", null, "編集");
    edit.addEventListener("click", () => {
      const title = prompt("名前", item.t || "");
      if (title == null) return;
      const url = prompt("URL", item.u || "https://");
      if (!url || !url.trim()) return;
      const value = url.trim().includes("://") ? url.trim()
        : "https://" + url.trim();
      const next = [...items];
      next[index] = { k: item.k, t: title.trim() || value, u: value };
      save({ [key]: next });
    });
    controls.append(edit);
  }
  controls.append(remove);
  row.append(controls);
  return row;
}
function renderItemEditor(pinned) {
  const items = pinned ? state.pinnedItems : state.myItems;
  const box = $(pinned ? "pinnedItems" : "myItems");
  const candidateBox = $(pinned ? "pinnedCandidates" : "myCandidates");
  const search = $(pinned ? "pinnedSearch" : "mySearch");
  const q = (search.value || "").trim().toLowerCase();
  box.textContent = "";
  let shown = 0;
  items.forEach((item, index) => {
    const hay = (baccusItemCategory(item) + baccusItemTitle(item)
      + (item.u || "") + (item.v || "")).toLowerCase();
    if (q && !hay.includes(q)) return;
    box.append(itemRow(pinned, items, item, index));
    shown++;
  });
  if (!shown) {
    box.append(el("div", "row", items.length ? "ありません" : "まだありません"));
  }
  candidateBox.textContent = "";
  const candidates = baccusItemCandidates(items).filter((item) => {
    const hay = (baccusItemCategory(item) + baccusItemTitle(item)
      + (item.v || "")).toLowerCase();
    return !q || hay.includes(q);
  });
  for (const item of candidates.slice(0, 160)) {
    const row = el("div", "row");
    row.append(el("span", null,
      baccusItemTitle(item) + "（" + baccusItemCategory(item) + "）"));
    const add = el("button", null, "追加");
    add.addEventListener("click", () => {
      if (pinned && items.length >= 8) return;
      save({ [pinned ? "pinnedItems" : "myItems"]: [...items, item] });
    });
    row.append(add);
    candidateBox.append(row);
  }
  if (!candidates.length) {
    candidateBox.append(el("div", "row", "追加できる項目はありません"));
  }
}
function renderMyEditors() {
  renderItemEditor(false);
  renderItemEditor(true);
}
function addLinkItem(pinned, kind) {
  const items = pinned ? state.pinnedItems : state.myItems;
  if (pinned && items.length >= 8) return;
  const title = prompt("名前", kind === "rss" ? "RSS" : "");
  if (title == null) return;
  const url = prompt(kind === "rss" ? "RSSフィードURL" : "サイトURL",
    "https://");
  if (!url || !url.trim() || url.trim() === "https://") return;
  const value = url.trim().includes("://") ? url.trim()
    : "https://" + url.trim();
  save({
    [pinned ? "pinnedItems" : "myItems"]: [...items,
      { k: kind, t: title.trim() || value, u: value }]
  });
}

const HOME_KEY = "baccus.home.widgets";
const HOME_NEWS_FEED = "https://www3.nhk.or.jp/rss/news/cat0.xml";
function homeWidgets() {
  try {
    const value = JSON.parse(localStorage.getItem(HOME_KEY));
    return Array.isArray(value) ? value : [];
  } catch (e) {
    return [];
  }
}
function saveHomeWidgets(widgets) {
  localStorage.setItem(HOME_KEY, JSON.stringify(widgets));
  renderHome();
}
function homeTypeName(type) {
  return type === "site" ? "サイト" : type === "news" ? "ニュース" : "RSS";
}
function editHomeWidget(widgets, index) {
  const w = widgets[index];
  const title = prompt("タイトル", w.title || "");
  if (title == null) return;
  if (title.trim()) w.title = title.trim();
  if (w.type === "site") {
    const url = prompt("サイトURL", w.url || "https://");
    if (url == null || !url.trim() || url.trim() === "https://") return;
    w.url = url.trim();
  } else {
    const feed = prompt(w.type === "news" ? "ニュースのRSSフィードURL"
      : "RSSフィードURL", w.feed || HOME_NEWS_FEED);
    if (feed == null || !feed.trim() || feed.trim() === "https://") return;
    w.feed = feed.trim();
    const count = prompt("表示件数", String(w.count || 10));
    if (count == null) return;
    const parsed = parseInt(count, 10);
    if (parsed > 0) w.count = Math.min(30, parsed);
  }
  saveHomeWidgets(widgets);
}
function renderHome() {
  const list = $("homeList");
  if (!list) return;
  const widgets = homeWidgets();
  list.textContent = "";
  if (!widgets.length) {
    const row = el("div", "row");
    row.append(el("span", null, "ウィジェットはまだありません"));
    list.append(row);
  }
  widgets.forEach((w, i) => {
    const row = el("div", "row");
    const target = w.type === "site" ? w.url : w.feed;
    row.append(el("span", null,
      (w.title || homeTypeName(w.type)) + "（" + homeTypeName(w.type)
      + "）" + (target ? " " + target : "")));
    const controls = el("span");
    const size = el("select");
    for (const [value, name] of [["", "標準"], ["wide", "横長"],
        ["tall", "縦長"], ["wide tall", "大"]]) {
      const option = el("option", null, name);
      option.value = value;
      size.append(option);
    }
    size.value = w.size || "";
    size.addEventListener("change", () => {
      const next = homeWidgets();
      next[i].size = size.value;
      saveHomeWidgets(next);
    });
    controls.append(size);
    for (const [label, fn] of [
      ["↑", () => {
        if (i === 0) return;
        const next = homeWidgets();
        [next[i - 1], next[i]] = [next[i], next[i - 1]];
        saveHomeWidgets(next);
      }],
      ["↓", () => {
        const next = homeWidgets();
        if (i >= next.length - 1) return;
        [next[i + 1], next[i]] = [next[i], next[i + 1]];
        saveHomeWidgets(next);
      }],
      ["編集", () => editHomeWidget(homeWidgets(), i)],
      ["削除", () => {
        const next = homeWidgets();
        next.splice(i, 1);
        saveHomeWidgets(next);
      }]
    ]) {
      const button = el("button", null, label);
      button.addEventListener("click", fn);
      controls.append(button);
    }
    row.append(controls);
    list.append(row);
  });
}
document.querySelectorAll("[data-home-add]").forEach((button) => {
  button.addEventListener("click", () => {
    const type = button.dataset.homeAdd;
    const widgets = homeWidgets();
    widgets.push(type === "site"
      ? {type, title: "サイト", url: "https://", size: ""}
      : type === "rss"
        ? {type, title: "RSS", feed: "https://", size: "wide", count: 10}
        : {type, title: "ニュース", feed: HOME_NEWS_FEED,
           size: "wide", count: 10});
    editHomeWidget(widgets, widgets.length - 1);
  });
});

function featureValue(feature) {
  return state.features[feature.key] !== undefined
    ? state.features[feature.key] : feature.default;
}

function renderFeatures() {
  const query = $("search").value.trim().toLowerCase();
  const list = $("featureList");
  list.textContent = "";
  const genres = new Map();
  for (const feature of BACCUS_DATA.features) {
    if (query && !(feature.title + feature.category).toLowerCase().includes(query)) continue;
    if (!genres.has(feature.category)) genres.set(feature.category, []);
    genres.get(feature.category).push(feature);
  }
  for (const [genre, features] of genres) {
    const details = el("details");
    if (query) details.open = true;
    details.append(el("summary", null, genre));
    for (const feature of features) {
      const row = el("div", "feature");
      row.append(el("span", null, feature.title));
      const value = featureValue(feature);
      if (feature.type === "b") {
        const box = el("input", "switch");
        box.type = "checkbox";
        box.checked = value === true || value === "true" || value === 1;
        box.addEventListener("change", () =>
          save({ features: { ...state.features, [feature.key]: box.checked } }));
        row.append(box);
      } else if (feature.type === "c" && feature.options) {
        const select = el("select");
        for (const option of feature.options) {
          const node = el("option", null, option);
          node.value = option;
          select.append(node);
        }
        select.value = String(value);
        select.addEventListener("change", () =>
          save({ features: { ...state.features, [feature.key]: select.value } }));
        row.append(select);
      } else if (feature.type === "s") {
        const input = el("input");
        input.type = "range";
        input.min = feature.min;
        input.max = feature.max;
        input.step = "any";
        input.value = value;
        input.addEventListener("change", () =>
          save({ features: { ...state.features, [feature.key]: Number(input.value) } }));
        row.append(input);
      } else {
        const button = el("button", null, "実行");
        button.addEventListener("click", () => runAction(feature.key));
        row.append(button);
      }
      details.append(row);
    }
    list.append(details);
  }
}

async function runAction(key) {
  await browser.runtime.sendMessage({ type: "baccus-action", key });
}

function renderScripts() {
  const templates = $("templateList");
  templates.textContent = "";
  for (const template of BACCUS_DATA.templates) {
    const row = el("div", "row");
    row.append(el("span", null, template.name));
    const add = el("button", null, "追加");
    add.addEventListener("click", async () => {
      const code = await (await fetch("templates/" + template.file)).text();
      const scripts = state.userScripts.filter((s) => s.name !== template.name);
      scripts.push({ name: template.name, code, enabled: true });
      save({ userScripts: scripts });
    });
    const download = el("button", null, "保存");
    download.addEventListener("click", () => browser.downloads.download({
      url: browser.runtime.getURL("templates/" + template.file),
      filename: template.file
    }));
    const buttons = el("span");
    buttons.append(add, download);
    row.append(buttons);
    templates.append(row);
  }
  const list = $("scriptList");
  list.textContent = "";
  for (const script of state.userScripts) {
    const row = el("div", "row");
    row.append(el("span", null, script.name));
    const box = el("input", "switch");
    box.type = "checkbox";
    box.checked = !!script.enabled;
    box.addEventListener("change", () => save({
      userScripts: state.userScripts.map((s) =>
        s.name === script.name ? { ...s, enabled: box.checked } : s)
    }));
    const remove = el("button", null, "削除");
    remove.addEventListener("click", () => save({
      userScripts: state.userScripts.filter((s) => s.name !== script.name)
    }));
    const controls = el("span");
    controls.append(box, remove);
    row.append(controls);
    list.append(row);
  }
}

$("tor").addEventListener("change", () => save({
  tor: $("tor").checked,
  torStatus: $("tor").checked ? "connecting" : "off"
}));
$("jitOff").addEventListener("change", () =>
  save({ jitOff: $("jitOff").checked }));
$("pinnedVisible").addEventListener("change", () =>
  save({ pinnedVisible: $("pinnedVisible").checked }));
$("mySearch").addEventListener("input", render);
$("pinnedSearch").addEventListener("input", render);
$("myAddSite").addEventListener("click", () => addLinkItem(false, "site"));
$("myAddRss").addEventListener("click", () => addLinkItem(false, "rss"));
$("pinnedAddSite").addEventListener("click", () => addLinkItem(true, "site"));
$("pinnedAddRss").addEventListener("click", () => addLinkItem(true, "rss"));
$("openMy").addEventListener("click", () => {
  document.getElementById("my").scrollIntoView();
});
$("openPinned").addEventListener("click", () => {
  document.getElementById("pinned").scrollIntoView();
});
$("myReset").addEventListener("click", () => {
  if (confirm("Myの項目を初期状態に戻しますか")) {
    save({ myItems: baccusDefaultMyItems() });
  }
});
$("toolbarPosition").addEventListener("change", () => save({
  features: { ...state.features, addressBarPosition: $("toolbarPosition").value }
}));
$("tabListButton").addEventListener("change", () =>
  save({ tabListButton: $("tabListButton").checked }));
$("accent").addEventListener("change", () => save({ accent: $("accent").value }));
$("cornerRadius").addEventListener("change", () => save({ cornerRadius: Number($("cornerRadius").value) }));
$("spacing").addEventListener("change", () => save({ spacing: Number($("spacing").value) }));
$("fontScale").addEventListener("change", () => save({ fontScale: Number($("fontScale").value) }));
$("search").addEventListener("input", renderFeatures);
$("sidebarSearch").addEventListener("input", render);
$("dns").addEventListener("click", () =>
  browser.tabs.create({ url: "about:preferences#privacy" }));
async function renderExtensions() {
  const list = $("extList");
  list.textContent = "";
  try {
    const stored = await browser.storage.local.get({ lastExtError: "" });
    if (stored.lastExtError) {
      $("extError").textContent = stored.lastExtError;
      await browser.storage.local.set({ lastExtError: "" });
    }
  } catch (e) {}
  let items = [];
  try {
    items = await browser.management.getAll();
  } catch (e) {
    $("extError").textContent = "拡張機能を取得できませんでした: " + e.message;
    return;
  }
  for (const item of items) {
    if (item.type !== "extension" || item.id === browser.runtime.id) continue;
    const row = el("div", "row");
    const name = el("button", null,
      item.name + " " + (item.version || "")
      + (item.enabled ? "（有効）" : "（無効）"));
    name.title = "タップで設定ページ";
    name.addEventListener("click", async () => {
      if (item.optionsUrl) {
        await browser.tabs.create({ url: item.optionsUrl });
      } else {
        $("extError").textContent =
          item.name + " には設定ページがありません";
      }
    });
    row.append(name);
    const actions = el("span", null);
    const options = el("button", null, "設定");
    options.addEventListener("click", async () => {
      if (item.optionsUrl) {
        await browser.tabs.create({ url: item.optionsUrl });
      } else {
        $("extError").textContent =
          item.name + " には設定ページがありません";
      }
    });
    const popup = el("button", null, "ポップアップ");
    popup.addEventListener("click", async () => {
      try {
        await fetch("https://baccus.invalid/state?d=" + encodeURIComponent(
          JSON.stringify({ type: "ext-popup", id: item.id })),
          { mode: "no-cors", cache: "no-store" });
      } catch (e) {}
      $("extError").textContent =
        "拡張機能パネルを開きました。" + item.name + " を選んでください";
    });
    const permissions = el("button", null, "権限");
    permissions.addEventListener("click", () => {
      const lines = [item.name + " " + (item.version || "")
        + (item.enabled ? "（有効）" : "（無効）")];
      if (item.permissions && item.permissions.length) {
        lines.push("権限: " + item.permissions.join(", "));
      }
      if (item.hostPermissions && item.hostPermissions.length) {
        lines.push("アクセス先: " + item.hostPermissions.join(", "));
      }
      $("extError").textContent = lines.join(" / ");
    });
    const toggle = el("button", null, item.enabled ? "無効にする" : "有効にする");
    toggle.addEventListener("click", async () => {
      try {
        const changed = await browser.management.setEnabled(
          item.id, !item.enabled);
        if (changed && changed.enabled !== !item.enabled) {
          $("extError").textContent = "変更を確認できませんでした: "
            + item.name;
        }
      } catch (e) {
        $("extError").textContent = "変更できませんでした: " + e.message;
      }
      renderExtensions();
    });
    const remove = el("button", null, "削除");
    remove.addEventListener("click", async () => {
      try {
        await fetch("https://baccus.invalid/state?d=" + encodeURIComponent(
          JSON.stringify({ type: "ext-remove", id: item.id })),
          { mode: "no-cors", cache: "no-store" }).catch(() => {});
        await browser.management.uninstall(item.id);
      } catch (e) {
        $("extError").textContent = "削除できませんでした: " + e.message;
      }
      renderExtensions();
    });
    actions.append(options, popup, permissions, toggle, remove);
    row.append(actions);
    list.append(row);
  }
  if (!list.children.length) {
    list.append(el("div", "row", "まだありません"));
  }
}
renderExtensions();
if (browser.management && browser.management.onInstalled) {
  browser.management.onInstalled.addListener(renderExtensions);
  browser.management.onUninstalled.addListener(renderExtensions);
  browser.management.onEnabled.addListener(renderExtensions);
  browser.management.onDisabled.addListener(renderExtensions);
}
$("extFile").addEventListener("change", async () => {
  const file = $("extFile").files[0];
  if (!file) return;
  $("extError").textContent = "追加中… " + file.name;
  try {
    const seed = file.name.toLowerCase()
      .replace(/\.(xpi|crx|zip|baccus-ext)$/, "")
      .replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "") || "extension";
    const before = new Set();
    for (const item of await browser.management.getAll()) {
      if (item.enabled) before.add(item.id);
    }
    const url = URL.createObjectURL(file);
    try {
      await browser.downloads.download({
        url, filename: "baccus-ext/" + seed + ".pkg",
        conflictAction: "overwrite", saveAs: false
      });
    } finally {
      setTimeout(() => URL.revokeObjectURL(url), 60000);
    }
    await fetch("https://baccus.invalid/state?d=" + encodeURIComponent(
      JSON.stringify({ type: "ext-install-file", seed, label: file.name })),
      { mode: "no-cors", cache: "no-store" }).catch(() => {});
    let found = null;
    for (let i = 0; i < 120 && !found; i++) {
      await new Promise((resolve) => setTimeout(resolve, 1000));
      const all = await browser.management.getAll();
      found = all.find((item) => item.enabled
        && item.id !== browser.runtime.id && !before.has(item.id));
    }
    if (!found) {
      throw new Error(file.name + " の追加を確認できませんでした");
    }
    $("extError").textContent = "Baccusに追加しました: "
      + found.name + "（有効）";
    renderExtensions();
  } catch (e) {
    $("extError").textContent = "追加できませんでした: " + e.message;
  }
});
$("welcome").addEventListener("click", () =>
  browser.tabs.create({ url: browser.runtime.getURL("welcome.html") }));
$("github").addEventListener("click", () =>
  browser.tabs.create({ url: "https://github.com/kyrokage-ame/Baccus" }));
$("scriptFile").addEventListener("change", async () => {
  const file = $("scriptFile").files[0];
  if (!file) return;
  $("scriptName").value = file.name.replace(/\.user\.js$|\.js$/, "");
  $("scriptCode").value = await file.text();
});
$("scriptAdd").addEventListener("click", () => {
  const name = $("scriptName").value.trim();
  const code = $("scriptCode").value;
  if (!name || !code.trim()) return;
  const scripts = state.userScripts.filter((s) => s.name !== name);
  scripts.push({ name, code, enabled: true });
  save({ userScripts: scripts });
});

browser.storage.onChanged.addListener((changes, area) => {
  if (area === "local" && changes.torStatus) load();
});

load();

async function processThemePhoto(file) {
  const bitmap = await createImageBitmap(file);
  let width = bitmap.width;
  let height = bitmap.height;
  const scale = Math.min(1, 1024 / Math.max(width, height));
  width = Math.max(1, Math.round(width * scale));
  height = Math.max(1, Math.round(height * scale));
  let dataUrl = "";
  for (let quality = 0.78; quality >= 0.4; quality -= 0.12) {
    const canvas = document.createElement("canvas");
    canvas.width = width;
    canvas.height = height;
    canvas.getContext("2d").drawImage(bitmap, 0, 0, width, height);
    dataUrl = canvas.toDataURL("image/jpeg", quality);
    if (dataUrl.length < 450000) break;
    width = Math.round(width * 0.8);
    height = Math.round(height * 0.8);
  }
  const small = document.createElement("canvas");
  small.width = 32;
  small.height = 32;
  const ctx = small.getContext("2d");
  ctx.drawImage(bitmap, 0, 0, 32, 32);
  const pixels = ctx.getImageData(0, 0, 32, 32).data;
  let lum = 0;
  for (let i = 0; i < pixels.length; i += 4) {
    lum += 0.299 * pixels[i] + 0.587 * pixels[i + 1]
      + 0.114 * pixels[i + 2];
  }
  lum = lum / (32 * 32) / 255;
  await save({ themePhoto: dataUrl, themePhotoEnabled: true,
    themePhotoLum: lum, themePhotoDark: lum < 0.55 });
}
for (const prefix of ["themePhoto", "homeWallpaper"]) {
  $(prefix + "File").addEventListener("change", async () => {
    const file = $(prefix + "File").files[0];
    if (!file) return;
    try {
      await processThemePhoto(file);
    } catch (e) {
      $("extError").textContent = "写真を読み込めませんでした";
    }
    $(prefix + "File").value = "";
  });
  $(prefix + "Enabled").addEventListener("change", () => {
    if ($(prefix + "Enabled").checked && !state.themePhoto) {
      $(prefix + "Enabled").checked = false;
      return;
    }
    save({ themePhotoEnabled: $(prefix + "Enabled").checked });
  });
  for (const [suffix, key] of [["Overlay", "themePhotoOverlay"],
      ["Blur", "themePhotoBlur"], ["Brightness", "themePhotoBrightness"]]) {
    const id = prefix + suffix;
    $(id).addEventListener("input", () => {
      state[key] = Number($(id).value);
      applyPhoto();
    });
    $(id).addEventListener("change", () => {
      const patch = { [key]: Number($(id).value) };
      patch.themePhotoDark = photoDark();
      save(patch);
    });
  }
  $(prefix + "Delete").addEventListener("click", () =>
    save({ themePhoto: "", themePhotoEnabled: false }));
}
for (const button of document.querySelectorAll("#sideNav button")) {
  button.addEventListener("click", () => {
    const target = document.getElementById(button.dataset.target);
    if (target) target.scrollIntoView({ behavior: "smooth" });
  });
}
function markSideNav() {
  let current = "basic";
  for (const button of document.querySelectorAll("#sideNav button")) {
    const target = document.getElementById(button.dataset.target);
    if (target && target.getBoundingClientRect().top <= 90) {
      current = button.dataset.target;
    }
  }
  for (const button of document.querySelectorAll("#sideNav button")) {
    button.setAttribute("selected", String(button.dataset.target === current));
  }
}
document.addEventListener("scroll", markSideNav, { passive: true });
markSideNav();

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
