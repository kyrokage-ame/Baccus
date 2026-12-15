const list = document.getElementById("list");
function el(tag, cls, text) {
  const node = document.createElement(tag);
  if (cls) node.className = cls;
  if (text != null) node.textContent = text;
  return node;
}
async function runItem(item) {
  await browser.runtime.sendMessage({ type: "baccus-pinned-run", item });
  window.close();
}
async function showRss(item) {
  list.textContent = "";
  const card = el("div", "card");
  card.append(el("div", "head", baccusItemTitle(item)));
  const loading = el("button", null, "読み込み中");
  card.append(loading);
  list.append(card);
  try {
    const entries = await baccusFetchRss(item.u);
    loading.remove();
    if (!entries.length) throw new Error("empty");
    for (const entry of entries) {
      const button = el("button");
      button.append(el("span", null, entry.title));
      button.addEventListener("click", async () => {
        await browser.tabs.create({ url: entry.link });
        window.close();
      });
      card.append(button);
    }
    const open = el("button");
    open.append(el("span", null, "フィードを開く"));
    open.addEventListener("click", async () => {
      await browser.tabs.create({ url: item.u });
      window.close();
    });
    card.append(open);
  } catch (e) {
    loading.textContent = "読み込めませんでした。フィードを開く";
    loading.addEventListener("click", async () => {
      await browser.tabs.create({ url: item.u });
      window.close();
    });
  }
}
async function load() {
  const stored = await baccusEnsureMyItems();
  const items = stored.pinnedVisible === false ? [] : stored.pinnedItems;
  if (items.length === 1 && items[0].k === "rss") {
    await showRss(items[0]);
    return;
  }
  list.textContent = "";
  if (!items.length) {
    list.append(el("div", "empty", "固定ボタンはありません"));
    return;
  }
  const card = el("div", "card");
  for (const item of items) {
    const button = el("button");
    button.append(el("span", null, baccusItemTitle(item)),
      el("span", null, baccusItemCategory(item)));
    button.addEventListener("click", () => {
      if (item.k === "rss") showRss(item);
      else runItem(item);
    });
    card.append(button);
  }
  list.append(card);
}
load();
