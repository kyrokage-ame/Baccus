function openWelcome() {
  browser.tabs.create({ url: browser.runtime.getURL("welcome.html") });
}

const startHandled = new Map();
async function startFrom(tabId) {
  const now = Date.now();
  if (tabId != null && now - (startHandled.get(tabId) || 0) < 3000) return;
  if (tabId != null) startHandled.set(tabId, now);
  await browser.tabs.create({ url: "about:blank" });
  if (tabId != null) {
    try { await browser.tabs.remove(tabId); } catch (e) {}
  }
}

browser.runtime.onInstalled.addListener((details) => {
  if (details.reason === "install") openWelcome();
});

browser.browserAction.onClicked.addListener(openWelcome);

browser.runtime.onMessage.addListener((message, sender) => {
  if (message && message.type === "baccus-start") {
    startFrom(sender && sender.tab ? sender.tab.id : null);
  }
});

