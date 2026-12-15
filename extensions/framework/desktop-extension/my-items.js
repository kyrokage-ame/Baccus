const BACCUS_DEFAULT_RSS = {
  k: "rss",
  t: "NHKニュース",
  u: "https://www3.nhk.or.jp/rss/news/cat0.xml"
};
function baccusDefaultMyItems() {
  const items = [{ k: "act", v: "net17" }];
  for (const item of BACCUS_DATA.webMenu || []) {
    items.push({ k: "act", v: item.key });
  }
  return items;
}
function baccusDefaultPinnedItems() {
  return [{ ...BACCUS_DEFAULT_RSS }];
}
function baccusItemTitle(item) {
  if (!item) return "";
  if (item.k === "act") {
    if (item.v === "net17") return "Tor";
    const menu = (BACCUS_DATA.webMenu || []).find((x) => x.key === item.v);
    if (menu) return menu.title;
    const action = (BACCUS_DATA.sidebarActions || [])
      .find((x) => x.key === item.v);
    if (action) return action.title;
    const feature = (BACCUS_DATA.features || []).find((x) => x.key === item.v);
    return feature ? feature.title : item.v;
  }
  if (item.k === "sec") {
    if (item.v === "my" || item.v === "widgets") return "My";
    const found = (BACCUS_DATA.sidebarItems || [])
      .find((x) => x.id === item.v);
    return found ? found.name : item.v;
  }
  return item.t || item.u || (item.k === "rss" ? "RSS" : "サイト");
}
function baccusItemCategory(item) {
  if (!item) return "My";
  if (item.k === "act") {
    if (item.v === "net17") return "Tor";
    const menu = (BACCUS_DATA.webMenu || []).find((x) => x.key === item.v);
    if (menu) return menu.category;
    const action = (BACCUS_DATA.sidebarActions || [])
      .find((x) => x.key === item.v);
    if (action && action.category) return action.category;
    const feature = (BACCUS_DATA.features || []).find((x) => x.key === item.v);
    return feature ? feature.category : "My";
  }
  if (item.k === "sec") return "サイドバー";
  if (item.k === "rss") return "RSS";
  return "サイト";
}
function baccusSameItem(a, b) {
  if (!a || !b || a.k !== b.k) return false;
  if (a.k === "site" || a.k === "rss") return a.u === b.u;
  return a.v === b.v;
}
function baccusItemCandidates(current) {
  const all = [];
  for (const item of BACCUS_DATA.sidebarItems || []) {
    all.push({ k: "sec", v: item.id });
  }
  all.push({ k: "sec", v: "my" });
  all.push({ k: "act", v: "net17" });
  for (const item of BACCUS_DATA.sidebarActions || []) {
    all.push({ k: "act", v: item.key });
  }
  return all.filter((candidate) =>
    !(current || []).some((item) => baccusSameItem(candidate, item)));
}
async function baccusEnsureMyItems() {
  const stored = await browser.storage.local.get({
    myItems: null,
    pinnedItems: null,
    pinnedVisible: true,
    sidebarItems: ["tabs", "bookmarks", "history", "settings"]
  });
  const patch = {};
  if (!Array.isArray(stored.myItems)) patch.myItems = baccusDefaultMyItems();
  if (!Array.isArray(stored.pinnedItems)) {
    patch.pinnedItems = baccusDefaultPinnedItems();
  }
  const sidebar = (stored.sidebarItems || [])
    .filter((id) => id !== "my" && id !== "widgets");
  if (sidebar.length !== (stored.sidebarItems || []).length) {
    patch.sidebarItems = sidebar;
  }
  if (Object.keys(patch).length) await browser.storage.local.set(patch);
  return { ...stored, ...patch, sidebarItems: sidebar };
}
async function baccusFetchRss(feedUrl) {
  const response = await fetch(feedUrl, { cache: "no-store" });
  if (!response.ok) throw new Error(String(response.status));
  const text = await response.text();
  const doc = new DOMParser().parseFromString(text, "text/xml");
  const entries = [];
  for (const node of doc.querySelectorAll("item, entry")) {
    const title = node.querySelector("title")?.textContent?.trim() || "";
    let link = node.querySelector("link")?.getAttribute("href")
      || node.querySelector("link")?.textContent?.trim() || "";
    if (title && link) entries.push({ title, link });
    if (entries.length >= 50) break;
  }
  return entries;
}
