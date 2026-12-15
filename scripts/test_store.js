const fs = require("fs");
const path = require("path");
const root = path.dirname(__dirname);
const storeJs = fs.readFileSync(path.join(root, "extensions/framework/store-content.js"), "utf8");
const shimJs = fs.readFileSync(path.join(root, "extensions/framework/baccus-shim.js"), "utf8");

function makeElement(text, attrs) {
  return {
    innerText: text,
    textContent: text,
    style: {},
    attrs: Object.assign({}, attrs || {}),
    listeners: {},
    disabled: false,
    getAttribute(k) { return k in this.attrs ? this.attrs[k] : null; },
    setAttribute(k, v) { this.attrs[k] = v; },
    removeAttribute(k) { delete this.attrs[k]; },
    addEventListener(name, fn) { (this.listeners[name] = this.listeners[name] || []).push(fn); },
    click() {
      (this.listeners.click || []).forEach((fn) =>
        fn({ preventDefault() {}, stopPropagation() {} }));
    }
  };
}

function runStore(hostname, pathname, buttons) {
  const posted = [];
  const body = { children: [], appendChild(el) { this.children.push(el); } };
  let observerCallback = null;
  global.window = {
    webkit: { messageHandlers: { baccusStore: { postMessage(m) { posted.push(m); } } } }
  };
  global.location = { hostname, pathname, href: "https://" + hostname + pathname };
  global.document = {
    readyState: "complete",
    body,
    documentElement: {},
    querySelectorAll() { return buttons; },
    createElement() { return makeElement(""); },
    getElementById(id) { return body.children.find((el) => el.id === id) || null; },
    addEventListener() {}
  };
  global.MutationObserver = class {
    constructor(cb) { observerCallback = cb; }
    observe() {}
  };
  eval(storeJs);
  return { posted, body, window: global.window, location: global.location,
    document: global.document, mutate: () => observerCallback && observerCallback() };
}

let fails = 0;
function check(name, cond) {
  if (!cond) { fails++; console.log("FAIL", name); }
}

let buttons = [makeElement("Add to Firefox")];
let result = runStore("addons.mozilla.org", "/en-US/firefox/addon/ublock-origin/", buttons);
check("amo label", buttons[0].textContent === "Baccusに追加");
buttons[0].click();
check("amo payload", result.posted.length === 1 && result.posted[0].store === "firefox" &&
  result.posted[0].id === "ublock-origin");

buttons = [makeElement("Chromeに追加")];
result = runStore("chromewebstore.google.com",
  "/detail/ublock-origin/cjpalhdlnbpafiamejdnhcphjbkeiagm", buttons);
check("cws label", buttons[0].textContent === "Baccusに追加");
buttons[0].click();
check("cws payload", result.posted.length === 1 && result.posted[0].store === "chrome" &&
  result.posted[0].id === "cjpalhdlnbpafiamejdnhcphjbkeiagm");
const cwsButton = buttons[0];
const cwsResult = result;
cwsResult.mutate();
setTimeout(() => {
  check("cws no duplicate listener", cwsButton.listeners.click.length === 1);
  global.window = cwsResult.window;
  global.location = cwsResult.location;
  global.document = cwsResult.document;
  cwsButton.click();
  check("cws single post per click", cwsResult.posted.length === 2);
  finish();
}, 90);

buttons = [makeElement("PCでChromeにログイン")];
result = runStore("chromewebstore.google.com",
  "/detail/ublock-origin/cjpalhdlnbpafiamejdnhcphjbkeiagm", buttons);
check("cws sign-in replaced", buttons[0].textContent === "Baccusに追加");
buttons[0].click();
check("cws sign-in payload", result.posted.length === 1 && result.posted[0].store === "chrome");

buttons = [makeElement("Add to Chrome", { disabled: "", "aria-disabled": "true" })];
buttons[0].disabled = true;
result = runStore("chromewebstore.google.com",
  "/detail/ublock-origin/cjpalhdlnbpafiamejdnhcphjbkeiagm", buttons);
check("cws disabled cleared", buttons[0].disabled === false && !("disabled" in buttons[0].attrs));

buttons = [];
result = runStore("addons.opera.com", "/en/extensions/details/ublock/", buttons);
check("opera fallback", result.body.children.length === 1 &&
  result.body.children[0].textContent === "Baccusに追加");
result.body.children[0].click();
check("opera payload", result.posted.length === 1 && result.posted[0].store === "opera" &&
  result.posted[0].id === "ublock");

buttons = [makeElement("入手"), makeElement("入手"), makeElement("サインイン")];
result = runStore("apps.apple.com", "/jp/app/example/id123456789", buttons);
check("safari first get only", buttons[0].textContent === "Baccusに追加" &&
  buttons[1].textContent === "入手");
buttons[0].click();
check("safari payload", result.posted.length === 1 && result.posted[0].store === "safari" &&
  result.posted[0].id === "123456789");

buttons = [makeElement("Add to Chrome")];
result = runStore("example.com", "/detail/x/cjpalhdlnbpafiamejdnhcphjbkeiagm", buttons);
check("non-store untouched", buttons[0].textContent === "Add to Chrome" &&
  result.body.children.length === 0);

buttons = [makeElement("Sign in")];
result = runStore("chromewebstore.google.com", "/", buttons);
check("cws listing sign-in untouched", buttons[0].textContent === "Sign in" &&
  result.body.children.length === 0);

const shadowButton = makeElement("Add to Opera");
const host = makeElement("");
host.shadowRoot = { querySelectorAll: () => [shadowButton] };
result = runStore("addons.opera.com", "/en/extensions/details/ublock/", [host]);
check("shadow dom patched", shadowButton.textContent === "Baccusに追加");

const convert = require(path.join(root, "extensions/framework/convert.js"));
const convertExt = require(path.join(root, "scripts/convert_ext.js"));

const adguardMv2 = {
  manifest_version: 2, name: "__MSG_name__", short_name: "__MSG_short_name__",
  version: "5.6.3.12", default_locale: "en", description: "__MSG_description__",
  content_security_policy: "script-src 'self' 'wasm-unsafe-eval' " +
    "'sha256-GH4MISem+XXlowF3M/QKqtfEOkhzt1IQoYAZCyE46YU='; object-src 'self'",
  icons: { "16": "assets/icons/on-16.png", "128": "assets/icons/on-128.png" },
  content_scripts: [
    { all_frames: true, js: ["pages/content-script-start.js"],
      matches: ["http://*/*", "https://*/*"], match_about_blank: true,
      run_at: "document_start" },
    { all_frames: true, js: ["pages/content-script-end.js"],
      matches: ["http://*/*", "https://*/*"], match_about_blank: true,
      run_at: "document_end" }
  ],
  background: { page: "pages/background.html", persistent: false },
  browser_action: { default_icon: { "19": "assets/icons/on-19.png" },
    default_title: "__MSG_name__", default_popup: "pages/popup.html" },
  web_accessible_resources: ["/web-accessible-resources/*"],
  browser_specific_settings: {
    gecko: { id: "adguardadblocker@adguard.com", strict_min_version: "78.0" },
    gecko_android: { strict_min_version: "113.0" }
  },
  options_ui: { page: "pages/options.html", open_in_tab: true },
  permissions: ["tabs", "<all_urls>", "webRequest", "webRequestBlocking",
    "webNavigation", "storage", "contextMenus", "cookies", "privacy"],
  optional_permissions: ["clipboardRead", "clipboardWrite"]
};
const adguardEntries = ["manifest.json", "assets/icons/on-16.png",
  "assets/icons/on-128.png", "assets/icons/on-19.png",
  "pages/content-script-start.js", "pages/content-script-end.js",
  "pages/background.html", "pages/popup.html", "pages/options.html",
  "web-accessible-resources/redirects/noopjs.js", "_locales/en/messages.json"];
let converted = convert.convertManifest(adguardMv2, adguardEntries, "adguard").manifest;
check("adguard mv2 id kept",
  converted.browser_specific_settings.gecko.id === "adguardadblocker@adguard.com");
check("adguard mv2 strict removed",
  !converted.browser_specific_settings.gecko.strict_min_version &&
  !converted.browser_specific_settings.gecko_android);
check("adguard mv2 webRequestBlocking kept",
  converted.permissions.includes("webRequestBlocking") &&
  converted.permissions.includes("<all_urls>"));
check("adguard mv2 war normalized",
  converted.web_accessible_resources[0] === "web-accessible-resources/*");
check("adguard mv2 background page kept",
  converted.background.page === "pages/background.html" &&
  converted.background.persistent === false);
check("adguard mv2 options_ui kept",
  converted.options_ui.page === "pages/options.html");
check("adguard mv2 content scripts kept",
  converted.content_scripts.length === 2 &&
  converted.content_scripts[0].run_at === "document_start");

const operaMv2 = Object.assign({}, adguardMv2, {
  version: "5.6.2.9", options_ui: undefined, options_page: "pages/options.html",
  devtools_page: "pages/devtools.html", minimum_opera_version: "67",
  update_url: "https://extension-updates.opera.com/api/omaha/update/",
  developer: { name: "adguard" },
  background: { page: "pages/background.html", persistent: true },
  browser_specific_settings: undefined,
  permissions: ["tabs", "<all_urls>", "webRequest", "webRequestBlocking",
    "webNavigation", "storage", "unlimitedStorage", "contextMenus", "cookies"],
  optional_permissions: ["privacy"]
});
converted = convert.convertManifest(operaMv2,
  adguardEntries.concat(["pages/devtools.html"]), "adguard").manifest;
check("opera options_page converted",
  converted.options_ui.page === "pages/options.html" && !converted.options_page);
check("opera keys removed", !converted.update_url &&
  !converted.minimum_opera_version && !converted.developer);
check("opera devtools kept", converted.devtools_page === "pages/devtools.html");
check("opera gecko id generated",
  /@baccus$/.test(converted.browser_specific_settings.gecko.id));

const ruleResources = [];
const mv3Entries = adguardEntries.concat([
  "pages/background.js", "pages/devtools.html",
  "assets/fonts/Roboto-Flex-Regular.woff2"]);
for (let i = 1; i <= 60; i++) {
  ruleResources.push({ id: "ruleset_" + i, enabled: i <= 15,
    path: "filters/declarative/ruleset_" + i + "/ruleset_" + i + ".json" });
  mv3Entries.push(ruleResources[i - 1].path);
}
const adguardMv3 = {
  manifest_version: 3, name: "__MSG_name__", version: "5.6.2.12",
  default_locale: "en", minimum_chrome_version: "121",
  content_security_policy: {
    extension_pages: "script-src 'self' 'wasm-unsafe-eval'; object-src 'self'" },
  action: { default_icon: { "19": "assets/icons/on-19.png" },
    default_title: "__MSG_name__", default_popup: "pages/popup.html" },
  background: { service_worker: "pages/background.js", type: "module" },
  host_permissions: ["<all_urls>"],
  web_accessible_resources: [
    { resources: ["web-accessible-resources/*"],
      matches: ["http://*/*", "https://*/*"], use_dynamic_url: true },
    { resources: ["assets/fonts/Roboto-Flex-Regular.woff2"],
      matches: ["http://*/*", "https://*/*"], use_dynamic_url: true }
  ],
  options_page: "pages/options.html",
  devtools_page: "pages/devtools.html",
  content_scripts: adguardMv2.content_scripts,
  permissions: ["tabs", "webRequest", "webNavigation", "storage",
    "unlimitedStorage", "contextMenus", "cookies", "declarativeNetRequest",
    "declarativeNetRequestFeedback", "scripting", "userScripts", "offscreen"],
  optional_permissions: ["privacy", "https://example.com/*"],
  declarative_net_request: { rule_resources: ruleResources }
};
const mv3Result = convert.convertManifest(adguardMv3, mv3Entries,
  "bgnkhhnnamicmpeenaelnjfhikgbkllg");
converted = mv3Result.manifest;
check("adguard mv3 background scripts",
  converted.background.scripts[0] === "pages/background.js" &&
  !converted.background.service_worker);
check("adguard mv3 background type kept", converted.background.type === "module");
check("adguard mv3 csp object kept",
  typeof converted.content_security_policy === "object" &&
  converted.content_security_policy.extension_pages.includes("wasm-unsafe-eval"));
check("adguard mv3 war object kept",
  typeof converted.web_accessible_resources[0] === "object" &&
  converted.web_accessible_resources[0].resources[0] ===
    "web-accessible-resources/*" &&
  !("use_dynamic_url" in converted.web_accessible_resources[0]) &&
  converted.web_accessible_resources.length === 2);
check("adguard mv3 host permissions kept",
  converted.host_permissions.includes("<all_urls>") &&
  !converted.permissions.includes("<all_urls>"));
check("adguard mv3 dnr feedback kept",
  converted.permissions.includes("declarativeNetRequestFeedback") &&
  converted.permissions.includes("userScripts") &&
  !converted.permissions.includes("offscreen"));
check("adguard mv3 optional host split",
  converted.optional_host_permissions.includes("https://example.com/*") &&
  !converted.optional_permissions.includes("https://example.com/*"));
check("adguard mv3 options converted",
  converted.options_ui.page === "pages/options.html");
check("adguard mv3 rulesets capped",
  converted.declarative_net_request.rule_resources.length === 50 &&
  converted.declarative_net_request.rule_resources
    .filter((r) => r.enabled).length === 10);
check("adguard mv3 warnings", mv3Result.warnings.length >= 2);

const safariManifest = {
  manifest_version: 3, name: "Example", version: "1.0",
  background: { service_worker: "background.js" },
  action: { default_popup: "popup.html" },
  content_scripts: [{ matches: ["*://*/*"], js: ["content.js"],
    run_at: "document_start" }],
  permissions: ["storage", "nativeMessaging"],
  host_permissions: ["*://*/*"],
  browser_specific_settings: { safari: { strict_min_version: "15.4" } }
};
converted = convert.convertManifest(safariManifest,
  ["manifest.json", "background.js", "popup.html", "content.js"],
  "example").manifest;
check("safari background converted",
  converted.background.scripts[0] === "background.js");
check("safari settings removed",
  !converted.browser_specific_settings.safari &&
  /@baccus$/.test(converted.browser_specific_settings.gecko.id));
check("manifest path resources preferred",
  convert.findManifestPath(["manifest.json", "Resources/manifest.json",
    "Resources/test/manifest.json"],
    { "manifest.json": { kind: "theme", name: "x", version: "1.0" },
      "Resources/manifest.json": safariManifest }) ===
    "Resources/manifest.json");
check("manifest jsonc parsed",
  convert.parseManifest("\uFEFF{\"name\":\"x\",// note\n\"version\":\"1.0\",}")
    .name === "x");
check("match pattern port stripped",
  convert.fixMatchPattern("https://*.example.com:8443/*") ===
    "https://*.example.com/*");
check("match pattern chrome scheme dropped",
  convert.fixMatchPattern("chrome-extension://abc/*") === null);

const dnrClean = convert.sanitizeDnrRules([
  { id: 1, priority: 1, action: { type: "block" },
    condition: { urlFilter: "||ads.example^", resourceTypes: ["script"] } },
  { id: 1, action: { type: "redirect",
      redirect: { extensionPath: "web-accessible-resources/redirects/noopjs.js" } },
    condition: { urlFilter: "||tracker.example^",
      resourceTypes: ["script", "webtransport"], unknownKey: true } },
  { id: 3, action: { type: "block" },
    condition: { urlFilter: "||x.example^", resourceTypes: ["webbundle"] } },
  { id: 4, action: { type: "modifyHeaders",
      requestHeaders: [{ header: "cookie", operation: "remove" }] },
    condition: { regexFilter: "[" } }
]);
check("dnr rules sanitized", dnrClean.rules.length === 2 &&
  dnrClean.dropped === 2 && dnrClean.rules[1].id !== 1 &&
  dnrClean.rules[1].action.redirect.extensionPath.startsWith("/") &&
  !("unknownKey" in dnrClean.rules[1].condition) &&
  dnrClean.rules[1].condition.resourceTypes.length === 1);

function crx3(zip) {
  const header = Buffer.alloc(12);
  header.write("Cr24", 0, "ascii");
  header.writeUInt32LE(3, 4);
  header.writeUInt32LE(4, 8);
  return Buffer.concat([header, Buffer.alloc(4), zip]);
}
function crx2(zip) {
  const header = Buffer.alloc(16);
  header.write("Cr24", 0, "ascii");
  header.writeUInt32LE(2, 4);
  header.writeUInt32LE(4, 8);
  header.writeUInt32LE(4, 12);
  return Buffer.concat([header, Buffer.alloc(8), zip]);
}
const fs2 = require("fs");
const os = require("os");
const tmpDir = fs2.mkdtempSync(path.join(os.tmpdir(), "baccus-ext-"));
const mv3PackageEntries = {
  "manifest.json": Buffer.from(JSON.stringify(Object.assign({}, adguardMv3, {
    declarative_net_request: { rule_resources: [
      { id: "ruleset_2", enabled: true,
        path: "filters/declarative/ruleset_2/ruleset_2.json" }] }
  }))),
  "pages/background.js": Buffer.from("chrome.runtime.onInstalled.addListener(()=>{});"),
  "pages/popup.html": Buffer.from("<html></html>"),
  "pages/options.html": Buffer.from("<html></html>"),
  "pages/devtools.html": Buffer.from("<html></html>"),
  "pages/content-script-start.js": Buffer.from("void 0;"),
  "pages/content-script-end.js": Buffer.from("void 0;"),
  "assets/icons/on-19.png": Buffer.from([137, 80, 78, 71]),
  "assets/fonts/Roboto-Flex-Regular.woff2": Buffer.from([119, 79, 70, 50]),
  "web-accessible-resources/redirects/noopjs.js": Buffer.from("void 0;"),
  "_locales/en/messages.json": Buffer.from(JSON.stringify({
    name: { message: "AdGuard AdBlocker" } })),
  "filters/declarative/ruleset_2/ruleset_2.json": Buffer.from(JSON.stringify([
    { id: 1, action: { type: "block" },
      condition: { urlFilter: "||ads.example^", resourceTypes: ["script"] } },
    { id: 2, action: { type: "block" },
      condition: { urlFilter: "||x.example^", resourceTypes: ["webtransport"] } }
  ])),
  "_metadata/verified_contents.json": Buffer.from("{}")
};
const zipBytes = convertExt.zipWrite(mv3PackageEntries);
check("crx3 offset", convert.crxZipOffset(crx3(zipBytes)) === 16);
check("crx2 offset", convert.crxZipOffset(crx2(zipBytes)) === 24);
check("nested crx offset",
  convert.crxZipOffset(crx3(crx2(zipBytes))) === 16 + 24);
const crxPath = path.join(tmpDir, "adguard.crx");
const xpiPath = path.join(tmpDir, "adguard.xpi");
fs2.writeFileSync(crxPath, crx3(crx2(zipBytes)));
const cliResult = convertExt.convertFile(crxPath, xpiPath,
  { seed: "bgnkhhnnamicmpeenaelnjfhikgbkllg" });
const outEntries = convertExt.zipRead(fs2.readFileSync(xpiPath), 0);
const outManifest = JSON.parse(outEntries["manifest.json"].toString("utf8"));
const outRules = JSON.parse(
  outEntries["filters/declarative/ruleset_2/ruleset_2.json"].toString("utf8"));
check("cli crx converted", cliResult.manifest.manifest_version === 3 &&
  outManifest.background.scripts[0] === "pages/background.js" &&
  !outEntries["_metadata/verified_contents.json"]);
check("cli dnr rules cleaned", outRules.length === 1);
const safariDir = path.join(tmpDir, "safari");
fs2.mkdirSync(path.join(safariDir, "Resources"), { recursive: true });
fs2.writeFileSync(path.join(safariDir, "Resources", "manifest.json"),
  JSON.stringify(safariManifest));
fs2.writeFileSync(path.join(safariDir, "Resources", "background.js"), "void 0;");
fs2.writeFileSync(path.join(safariDir, "Resources", "popup.html"), "<html></html>");
fs2.writeFileSync(path.join(safariDir, "Resources", "content.js"), "void 0;");
fs2.writeFileSync(path.join(safariDir, "Info.plist"), "<plist></plist>");
const safariOut = path.join(tmpDir, "safari.xpi");
convertExt.convertFile(safariDir, safariOut, { seed: "example" });
const safariEntries = convertExt.zipRead(fs2.readFileSync(safariOut), 0);
check("cli safari directory converted",
  !!safariEntries["manifest.json"] && !!safariEntries["background.js"] &&
  !safariEntries["Info.plist"] &&
  JSON.parse(safariEntries["manifest.json"].toString("utf8"))
    .background.scripts[0] === "background.js");

async function finish() {
  const posted = [];
  global.window = {
    __baccusExtId: "adguard-dd4f7c20@baccus",
    __baccusManifest: { name: "AdGuard AdBlocker", version: "5.6.2.9" },
    __baccusMessages: { name: { message: "AdGuard AdBlocker" },
      blocked: { message: "Blocked $1" } },
    navigator: { language: "ja" },
    webkit: { messageHandlers: { baccusExt: {
      postMessage(m) { posted.push(m); }
    } } }
  };
  global.document = {};
  eval(shimJs);
  const w = global.window;
  check("shim globals", !!(w.browser && w.chrome && w.safari && w.opr));
  check("shim apis", !!(w.browser.webRequest &&
    w.browser.declarativeNetRequest && w.browser.i18n &&
    w.browser.contextMenus && w.browser.webNavigation &&
    w.browser.permissions && w.browser.scripting && w.browser.userScripts));
  check("shim runtime id", w.browser.runtime.id === "adguard-dd4f7c20@baccus" &&
    w.browser.runtime.getURL("/pages/popup.html") ===
      "baccus-ext://adguard-dd4f7c20@baccus/pages/popup.html");
  check("shim i18n", w.browser.i18n.getMessage("name") === "AdGuard AdBlocker" &&
    w.browser.i18n.getMessage("blocked", ["3"]) === "Blocked 3");
  w.browser.webRequest.onBeforeRequest.addListener(
    (details) => details.url.includes("ads.example") ? { cancel: true } : {},
    { urls: ["<all_urls>"] }, ["blocking"]);
  const wr = w.__baccusExtDispatch("webRequest.onBeforeRequest",
    [{ url: "https://ads.example/banner.js" }]);
  check("shim webrequest dispatch", wr[0] && wr[0].cancel === true);
  w.browser.runtime.onMessage.addListener((message, sender, sendResponse) => {
    sendResponse({ echo: message.value });
  });
  check("shim message dispatch",
    w.__baccusExtMessage({ value: 7 }).echo === 7);
  const port = w.browser.runtime.connect({ name: "popup" });
  let portValue = null;
  port.onMessage.addListener((message) => { portValue = message.value; });
  w.__baccusExtPortMessage("popup", { value: 9 });
  check("shim port dispatch", portValue === 9);
  const storagePromise = w.browser.storage.local.get(["settings"]);
  const storagePost = posted[posted.length - 1];
  w.__baccusExtResolve(storagePost.id, { settings: { enabled: true } });
  const storageValue = await storagePromise;
  check("shim storage resolve", storageValue.settings.enabled === true &&
    storagePost.type === "storage.get" &&
    storagePost.extId === "adguard-dd4f7c20@baccus");
  const dnrPromise = w.browser.declarativeNetRequest.updateEnabledRulesets(
    { enableRulesetIds: ["ruleset_2"] });
  const enabledPost = posted[posted.length - 1];
  w.__baccusExtResolve(enabledPost.id, undefined);
  await dnrPromise;
  check("shim dnr update posted", enabledPost.type ===
    "dnr.updateEnabledRulesets");
  const badgePromise = w.browser.action.setBadgeText({ text: "3" });
  const badgePost = posted[posted.length - 1];
  w.__baccusExtResolve(badgePost.id, undefined);
  await badgePromise;
  check("shim action posted", badgePost.type === "action.setBadgeText");
  const realBrowser = { runtime: { id: "real@baccus" } };
  global.window = { browser: realBrowser };
  eval(shimJs);
  check("shim keeps real api", global.window.browser === realBrowser &&
    global.window.chrome === realBrowser);
  console.log(fails === 0 ? "store test: ok" : "store test: fail (" + fails + ")");
  process.exit(fails === 0 ? 0 : 1);
}
