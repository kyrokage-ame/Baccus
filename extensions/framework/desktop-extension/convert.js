"use strict";
const BACCUS_KNOWN_PERMISSIONS = new Set([
  "activeTab", "alarms", "bookmarks", "browserSettings", "browsingData",
  "captivePortal", "clipboardRead", "clipboardWrite", "contentScripts",
  "contextMenus", "contextualIdentities", "cookies",
  "declarativeNetRequest", "declarativeNetRequestFeedback",
  "declarativeNetRequestWithHostAccess", "dns", "downloads",
  "downloads.open", "find", "geolocation", "history", "identity", "idle",
  "management", "menus", "menus.overrideContext", "nativeMessaging",
  "notifications", "pkcs11", "privacy", "proxy", "scripting", "search",
  "sessions", "storage", "tabGroups", "tabs", "theme", "topSites",
  "unlimitedStorage", "userScripts", "webNavigation", "webRequest",
  "webRequestAuthProvider", "webRequestBlocking", "webRequestFilterResponse",
  "webRequestFilterResponse.serviceWorkerScript"
]);
const BACCUS_CRC_TABLE = (() => {
  const table = new Uint32Array(256);
  for (let n = 0; n < 256; n++) {
    let c = n;
    for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    table[n] = c >>> 0;
  }
  return table;
})();
function baccusCrc32(bytes) {
  let crc = 0xffffffff;
  for (let i = 0; i < bytes.length; i++) {
    crc = BACCUS_CRC_TABLE[(crc ^ bytes[i]) & 0xff] ^ (crc >>> 8);
  }
  return (crc ^ 0xffffffff) >>> 0;
}
function baccusIsExtensionPackage(name, url, contentType) {
  const type = String(contentType || "").toLowerCase();
  if (type.includes("xpinstall") || type.includes("chrome-extension")) {
    return true;
  }
  const value = (String(name || "") + " " + String(url || "")).toLowerCase();
  const path = value.split(/[?#]/)[0].trim();
  return path.endsWith(".xpi") || path.endsWith(".crx")
    || path.endsWith(".baccus-ext") || path.includes(".xpi ")
    || path.includes(".crx ") || path.includes(".baccus-ext ")
    || value.includes("addons.mozilla.org/firefox/downloads/")
    || value.includes("addons.mozilla.org/android/downloads/");
}
async function baccusInflate(bytes) {
  const stream = new Blob([bytes]).stream()
    .pipeThrough(new DecompressionStream("deflate-raw"));
  return new Uint8Array(await new Response(stream).arrayBuffer());
}
async function baccusReadZip(buffer, offset) {
  const view = new DataView(buffer);
  const bytes = new Uint8Array(buffer);
  let eocd = -1;
  for (let i = bytes.length - 22; i >= Math.max(offset, bytes.length - 66000);
       i--) {
    if (view.getUint32(i, true) === 0x06054b50) { eocd = i; break; }
  }
  if (eocd < 0) throw new Error("パッケージを展開できません");
  const count = view.getUint16(eocd + 10, true);
  let at = view.getUint32(eocd + 16, true) + offset;
  const entries = new Map();
  const decoder = new TextDecoder();
  for (let n = 0; n < count; n++) {
    if (view.getUint32(at, true) !== 0x02014b50) break;
    const method = view.getUint16(at + 10, true);
    const size = view.getUint32(at + 20, true);
    const nameLength = view.getUint16(at + 28, true);
    const extraLength = view.getUint16(at + 30, true);
    const commentLength = view.getUint16(at + 32, true);
    const localAt = view.getUint32(at + 42, true) + offset;
    const name = decoder.decode(bytes.subarray(at + 46, at + 46 + nameLength))
      .replace(/\\/g, "/");
    const localNameLength = view.getUint16(localAt + 26, true);
    const localExtraLength = view.getUint16(localAt + 28, true);
    const dataAt = localAt + 30 + localNameLength + localExtraLength;
    const packed = bytes.subarray(dataAt, dataAt + size);
    if (!name.endsWith("/") && !name.startsWith("../")
        && !name.includes("/../") && !name.startsWith("/")) {
      entries.set(name, method === 8 ? await baccusInflate(packed)
        : new Uint8Array(packed));
    }
    at += 46 + nameLength + extraLength + commentLength;
  }
  if (!entries.size) throw new Error("パッケージを展開できません");
  return entries;
}
function baccusWriteZip(entries, prefix) {
  const encoder = new TextEncoder();
  const chunks = [];
  const central = [];
  let offset = 0;
  for (const [rawName, data] of entries) {
    let name = rawName;
    if (prefix) {
      if (!name.startsWith(prefix)) continue;
      name = name.substring(prefix.length);
    }
    if (!name || name.startsWith("META-INF/")
        || name.startsWith("_metadata/")) continue;
    const nameBytes = encoder.encode(name);
    const crc = baccusCrc32(data);
    const local = new DataView(new ArrayBuffer(30));
    local.setUint32(0, 0x04034b50, true);
    local.setUint16(4, 20, true);
    local.setUint16(6, 0x800, true);
    local.setUint32(14, crc, true);
    local.setUint32(18, data.length, true);
    local.setUint32(22, data.length, true);
    local.setUint16(26, nameBytes.length, true);
    chunks.push(new Uint8Array(local.buffer), nameBytes, data);
    const head = new DataView(new ArrayBuffer(46));
    head.setUint32(0, 0x02014b50, true);
    head.setUint16(4, 20, true);
    head.setUint16(6, 20, true);
    head.setUint16(8, 0x800, true);
    head.setUint32(16, crc, true);
    head.setUint32(20, data.length, true);
    head.setUint32(24, data.length, true);
    head.setUint16(28, nameBytes.length, true);
    head.setUint32(42, offset, true);
    central.push(new Uint8Array(head.buffer), nameBytes);
    offset += 30 + nameBytes.length + data.length;
  }
  const centralSize = central.reduce((sum, chunk) => sum + chunk.length, 0);
  const end = new DataView(new ArrayBuffer(22));
  end.setUint32(0, 0x06054b50, true);
  end.setUint16(8, central.length / 2, true);
  end.setUint16(10, central.length / 2, true);
  end.setUint32(12, centralSize, true);
  end.setUint32(16, offset, true);
  return new Blob([...chunks, ...central, new Uint8Array(end.buffer)],
    {type: "application/x-xpinstall"});
}
function baccusZipOffset(bytes) {
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.length);
  let offset = 0;
  for (let layer = 0; layer < 4; layer++) {
    if (offset + 4 > bytes.length) break;
    if (bytes[offset] === 0x50 && bytes[offset + 1] === 0x4b) return offset;
    if (!(bytes[offset] === 0x43 && bytes[offset + 1] === 0x72
        && bytes[offset + 2] === 0x32 && bytes[offset + 3] === 0x34)) break;
    const version = view.getUint32(offset + 4, true);
    if (version === 3) offset += 12 + view.getUint32(offset + 8, true);
    else if (version === 2) {
      offset += 16 + view.getUint32(offset + 8, true)
        + view.getUint32(offset + 12, true);
    } else break;
  }
  throw new Error("対応していないパッケージ形式です。"
    + ".xpi / .crx / .zip / .baccus-ext を選んでください");
}
function baccusExists(entries, prefix, path) {
  if (!path) return false;
  const clean = path.startsWith("/") ? path.substring(1) : path;
  return entries.has(prefix + clean) || entries.has(clean);
}
function baccusFilterExisting(list, entries, prefix) {
  return (list || []).filter((path) => String(path).includes("*")
    || baccusExists(entries, prefix, path));
}
function baccusIsHostPattern(value) {
  return value.includes("://") || value === "<all_urls>"
    || value.startsWith("*://");
}
function baccusFilterPermissions(list) {
  return (list || []).filter((value) =>
    BACCUS_KNOWN_PERMISSIONS.has(value) || baccusIsHostPattern(value));
}
function baccusFilterHosts(list) {
  return (list || []).filter((value) => baccusIsHostPattern(value));
}
function baccusExtensionId(seed, name) {
  let hash = 0x811c9dc5;
  const base0 = seed.toLowerCase().replace(/[^a-z0-9._-]+/g, "-")
    .replace(/^-+|-+$/g, "");
  const text = base0 + ":" + name;
  for (let i = 0; i < text.length; i++) {
    hash ^= text.charCodeAt(i);
    hash = Math.imul(hash, 0x01000193) >>> 0;
  }
  const base = seed.toLowerCase().replace(/[^a-z0-9._-]+/g, "-")
    .replace(/^-+|-+$/g, "");
  return (base.length < 3 ? "extension" : base) + "-"
    + hash.toString(16).padStart(8, "0") + "@baccus";
}
function baccusResolveMessage(value, entries, prefix, fallback) {
  if (!value || !value.startsWith("__MSG_")) return value || fallback;
  const key = value.replace("__MSG_", "").replace("__", "");
  const decoder = new TextDecoder();
  for (const [path, data] of entries) {
    if (!path.includes("_locales/") || !path.endsWith("/messages.json")) {
      continue;
    }
    try {
      const messages = JSON.parse(decoder.decode(data));
      if (messages[key] && messages[key].message) {
        return messages[key].message;
      }
    } catch (e) {}
  }
  return fallback || key;
}
function baccusTransformManifest(m, seed, entries, prefix) {
  for (const key of ["update_url", "key", "minimum_chrome_version",
      "minimum_opera_version", "offline_enabled", "externally_connectable",
      "sandbox", "oauth2", "tts_engine", "nacl_modules",
      "file_browser_handlers", "file_handlers", "side_panel",
      "chrome_url_overrides", "chrome_settings_overrides",
      "system_indicator", "input_components", "differential_fingerprint",
      "bluetooth", "usb_printers", "platforms", "requirements", "kiosk",
      "kiosk_only", "container", "kind", "entry"]) {
    delete m[key];
  }
  let mv = m.manifest_version === 3 ? 3 : 2;
  m.manifest_version = mv;
  if (m.background) {
    if (m.background.service_worker) {
      const worker = m.background.service_worker;
      delete m.background.service_worker;
      delete m.background.type;
      if (baccusExists(entries, prefix, worker)) {
        m.background.scripts = [worker];
      }
    }
    if (m.background.scripts) {
      m.background.scripts = baccusFilterExisting(
        m.background.scripts, entries, prefix);
      if (!m.background.scripts.length) delete m.background.scripts;
    }
    if (m.background.page
        && !baccusExists(entries, prefix, m.background.page)) {
      delete m.background.page;
    }
    if (!Object.keys(m.background).length) delete m.background;
  }
  if (mv === 3 && m.browser_action && !m.action) {
    m.action = m.browser_action;
    delete m.browser_action;
  }
  if (mv === 2 && m.action && !m.browser_action) {
    m.browser_action = m.action;
    delete m.action;
  }
  if (m.content_security_policy
      && typeof m.content_security_policy === "object") {
    const pages = m.content_security_policy.extension_pages || "";
    if (pages) m.content_security_policy = pages;
    else delete m.content_security_policy;
  }
  if (Array.isArray(m.web_accessible_resources)
      && m.web_accessible_resources.length) {
    if (typeof m.web_accessible_resources[0] === "object") {
      const flat = [];
      for (const item of m.web_accessible_resources) {
        for (const resource of item.resources || []) flat.push(resource);
      }
      m.web_accessible_resources = baccusFilterExisting(flat, entries, prefix);
    } else {
      m.web_accessible_resources = baccusFilterExisting(
        m.web_accessible_resources, entries, prefix);
    }
  }
  if (Array.isArray(m.content_scripts)) {
    m.content_scripts = m.content_scripts.filter((cs) => {
      if (cs.js) cs.js = baccusFilterExisting(cs.js, entries, prefix);
      if (cs.css) cs.css = baccusFilterExisting(cs.css, entries, prefix);
      return ((cs.js && cs.js.length) || (cs.css && cs.css.length))
        && cs.matches;
    });
    if (!m.content_scripts.length) delete m.content_scripts;
  }
  if (m.icons) {
    for (const size of Object.keys(m.icons)) {
      if (!baccusExists(entries, prefix, m.icons[size])) delete m.icons[size];
    }
    if (!Object.keys(m.icons).length) delete m.icons;
  }
  if (m.declarative_net_request
      && Array.isArray(m.declarative_net_request.rule_resources)) {
    m.declarative_net_request.rule_resources =
      m.declarative_net_request.rule_resources.filter((rule) =>
        baccusExists(entries, prefix, rule.path));
  }
  const permissions = baccusFilterPermissions(m.permissions);
  const hosts = permissions.filter(baccusIsHostPattern);
  const plain = permissions.filter((value) => !baccusIsHostPattern(value));
  let hostPermissions = baccusFilterHosts(m.host_permissions);
  if (mv === 3) hostPermissions.push(...hosts);
  else plain.push(...hosts, ...hostPermissions);
  if (mv === 2 || !hostPermissions.length) delete m.host_permissions;
  else m.host_permissions = hostPermissions;
  m.permissions = plain;
  if (m.optional_permissions) {
    m.optional_permissions = baccusFilterPermissions(m.optional_permissions);
  }
  if (m.optional_host_permissions) {
    if (mv === 3) {
      m.optional_host_permissions =
        baccusFilterHosts(m.optional_host_permissions);
    } else {
      m.optional_permissions = [...(m.optional_permissions || []),
        ...baccusFilterHosts(m.optional_host_permissions)];
      delete m.optional_host_permissions;
    }
  }
  let locale = m.default_locale || "";
  if (locale && !baccusExists(entries, prefix,
      "_locales/" + locale + "/messages.json")) {
    delete m.default_locale;
    locale = "";
  }
  if (!locale) {
    m.name = baccusResolveMessage(m.name || "", entries, prefix, seed);
    if (m.description) {
      m.description = baccusResolveMessage(m.description, entries, prefix, "");
    }
  }
  m.browser_specific_settings = m.browser_specific_settings || {};
  m.browser_specific_settings.gecko =
    m.browser_specific_settings.gecko || {};
  const gecko = m.browser_specific_settings.gecko;
  if (!gecko.id || (!gecko.id.includes("@")
      && !gecko.id.startsWith("{"))) {
    gecko.id = baccusExtensionId(seed, m.name || seed);
  }
  delete gecko.strict_min_version;
  delete gecko.strict_max_version;
  delete m.browser_specific_settings.safari;
  if (m.browser_specific_settings.gecko_android) {
    delete m.browser_specific_settings.gecko_android.strict_min_version;
    delete m.browser_specific_settings.gecko_android.strict_max_version;
  }
  const version = String(m.version || "").match(/[0-9]+(\.[0-9]+){0,3}/);
  m.version = version ? version[0] : "1.0";
  if (!m.name) m.name = seed;
  return m;
}
async function baccusConvertPackage(buffer, seed) {
  const bytes = new Uint8Array(buffer);
  const entries = await baccusReadZip(buffer, baccusZipOffset(bytes));
  let manifestPath = null;
  for (const name of entries.keys()) {
    if ((name === "manifest.json" || name.endsWith("/manifest.json"))
        && (!manifestPath || name.length < manifestPath.length)) {
      manifestPath = name;
    }
  }
  if (!manifestPath) {
    throw new Error("manifest.jsonがありません。"
      + "拡張機能パッケージではない可能性があります");
  }
  const signed = entries.has("META-INF/mozilla.rsa")
    || entries.has("META-INF/mozilla.sf");
  if (signed && manifestPath === "manifest.json") {
    const manifest = JSON.parse(new TextDecoder().decode(
      entries.get(manifestPath)));
    return {blob: new Blob([buffer], {type: "application/x-xpinstall"}),
      manifest, converted: false};
  }
  if (typeof BaccusConvert !== "undefined"
      && BaccusConvert.convertEntries) {
    const plain = {};
    for (const [name, data] of entries) plain[name] = data;
    const result = BaccusConvert.convertEntries(plain, seed);
    const out = new Map(Object.entries(result.entries));
    return {blob: baccusWriteZip(out, ""), manifest: result.manifest,
      converted: true, warnings: result.warnings};
  }
  const manifest = JSON.parse(new TextDecoder().decode(
    entries.get(manifestPath)));
  if (manifest.app) throw new Error("Chromeアプリ形式は追加できません");
  const prefix = manifestPath.substring(
    0, manifestPath.length - "manifest.json".length);
  baccusTransformManifest(manifest, seed, entries, prefix);
  entries.set(manifestPath,
    new TextEncoder().encode(JSON.stringify(manifest)));
  return {blob: baccusWriteZip(entries, prefix), manifest, converted: true};
}
if (typeof module !== "undefined" && module.exports) {
  module.exports = {baccusConvertPackage, baccusIsExtensionPackage,
    baccusTransformManifest, baccusReadZip};
}
