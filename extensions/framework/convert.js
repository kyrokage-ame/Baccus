(function (root) {
  "use strict";
  var KNOWN_PERMISSIONS = {};
  ("activeTab alarms bookmarks browserSettings browsingData captivePortal " +
   "clipboardRead clipboardWrite contentScripts contextMenus contextualIdentities " +
   "cookies declarativeNetRequest declarativeNetRequestFeedback " +
   "declarativeNetRequestWithHostAccess dns downloads downloads.open find " +
   "geolocation history identity idle management menus menus.overrideContext " +
   "nativeMessaging notifications pkcs11 privacy proxy scripting search sessions " +
   "storage tabGroups tabs theme topSites unlimitedStorage userScripts " +
   "webNavigation webRequest webRequestAuthProvider webRequestBlocking " +
   "webRequestFilterResponse webRequestFilterResponse.serviceWorkerScript"
  ).split(" ").forEach(function (p) { KNOWN_PERMISSIONS[p] = true; });
  var REMOVE_KEYS = ("update_url key minimum_chrome_version minimum_opera_version " +
   "minimum_edge_version offline_enabled sandbox oauth2 tts_engine nacl_modules " +
   "file_browser_handlers file_handlers chrome_settings_overrides system_indicator " +
   "input_components differential_fingerprint bluetooth usb_printers platforms " +
   "requirements kiosk kiosk_only container kind entry developer import export " +
   "content_capabilities converted_from_user_script current_locale " +
   "display_in_launcher display_in_new_tab_page event_rules gcm_sender_id " +
   "natively_connectable replacement_web_app signature sockets spellcheck " +
   "url_handlers webview file_system_provider_capabilities side_panel").split(" ");
  var RESOURCE_TYPES = {};
  ("main_frame sub_frame stylesheet script image font object xmlhttprequest " +
   "ping csp_report media websocket other").split(" ").forEach(function (t) {
    RESOURCE_TYPES[t] = true;
  });
  var CONDITION_KEYS = {};
  ("urlFilter regexFilter isUrlFilterCaseSensitive initiatorDomains " +
   "excludedInitiatorDomains requestDomains excludedRequestDomains domainType " +
   "resourceTypes excludedResourceTypes requestMethods excludedRequestMethods " +
   "tabIds excludedTabIds responseHeaders excludedResponseHeaders").split(" ")
    .forEach(function (k) { CONDITION_KEYS[k] = true; });
  var ACTION_TYPES = {};
  ("block redirect allow allowAllRequests upgradeScheme modifyHeaders").split(" ")
    .forEach(function (t) { ACTION_TYPES[t] = true; });

  function isObj(v) { return v !== null && typeof v === "object" && !Array.isArray(v); }
  function clone(v) { return JSON.parse(JSON.stringify(v)); }
  function dedupe(arr) {
    var seen = {}, out = [];
    (arr || []).forEach(function (v) {
      var k = typeof v === "string" ? v : JSON.stringify(v);
      if (!seen[k]) { seen[k] = true; out.push(v); }
    });
    return out;
  }
  function cleanPath(p) {
    if (typeof p !== "string") return p;
    p = p.replace(/\\/g, "/");
    while (p.indexOf("./") === 0) p = p.slice(2);
    while (p.charAt(0) === "/") p = p.slice(1);
    return p;
  }
  function parseManifest(text) {
    if (typeof text !== "string") text = String(text || "");
    text = text.replace(/^\uFEFF/, "");
    try { return JSON.parse(text); } catch (e) {}
    var out = "", inStr = false, esc = false, i, c, n;
    for (i = 0; i < text.length; i++) {
      c = text[i]; n = text[i + 1] || "";
      if (inStr) {
        out += c;
        if (esc) esc = false;
        else if (c === "\\") esc = true;
        else if (c === '"') inStr = false;
      } else if (c === '"') { inStr = true; out += c; }
      else if (c === "/" && n === "/") {
        while (i < text.length && text[i] !== "\n") i++;
        out += "\n";
      } else if (c === "/" && n === "*") {
        i += 2;
        while (i < text.length && !(text[i] === "*" && text[i + 1] === "/")) i++;
        i++;
      } else out += c;
    }
    out = out.replace(/,\s*([}\]])/g, "$1");
    return JSON.parse(out);
  }
  function crxZipOffset(bytes) {
    if (!bytes || bytes.length < 16) return -1;
    if (bytes[0] === 0x50 && bytes[1] === 0x4b) return 0;
    if (!(bytes[0] === 0x43 && bytes[1] === 0x72 && bytes[2] === 0x32 &&
          bytes[3] === 0x34)) return -1;
    function le32(o) {
      return (bytes[o] & 255) | ((bytes[o + 1] & 255) << 8) |
        ((bytes[o + 2] & 255) << 16) | ((bytes[o + 3] & 255) << 24);
    }
    var offset = 0;
    for (var layer = 0; layer < 4; layer++) {
      if (offset + 16 > bytes.length) return -1;
      if (bytes[offset] === 0x50 && bytes[offset + 1] === 0x4b) return offset;
      if (!(bytes[offset] === 0x43 && bytes[offset + 1] === 0x72 &&
            bytes[offset + 2] === 0x32 && bytes[offset + 3] === 0x34)) return -1;
      var version = le32(offset + 4);
      if (version === 3) offset += 12 + le32(offset + 8);
      else if (version === 2) offset += 16 + le32(offset + 8) + le32(offset + 12);
      else return -1;
      if (offset < 0 || offset + 4 > bytes.length) return -1;
    }
    return -1;
  }
  function findManifestPath(paths, manifests) {
    var best = null, bestScore = -Infinity;
    (paths || []).forEach(function (raw) {
      var p = String(raw).replace(/\\/g, "/");
      if (!(p === "manifest.json" || p.slice(-14) === "/manifest.json")) return;
      if (p.indexOf("__MACOSX/") >= 0 || p.indexOf("/._") >= 0) return;
      var score = 100 - p.split("/").length * 4;
      if (/(^|\/)Resources\/manifest\.json$/.test(p)) score += 30;
      if (/(^|\/)(test|tests|example|examples|sample|samples|demo)\//i.test(p)) score -= 60;
      var m = manifests && manifests[p];
      if (isObj(m)) {
        if (m.name) score += 10;
        if (m.version) score += 10;
        if (m.background || m.content_scripts || m.action || m.browser_action) score += 20;
        if (m.manifest_version === 2 || m.manifest_version === 3) score += 10;
        if (m.kind) score -= 40;
      }
      if (score > bestScore) { bestScore = score; best = p; }
    });
    return best;
  }
  function isHostPattern(p) {
    return typeof p === "string" &&
      (p === "<all_urls>" || /^[a-z*][a-z0-9+.-]*:\/\//i.test(p));
  }
  function fixMatchPattern(p) {
    if (typeof p !== "string") return null;
    p = p.trim();
    if (p === "<all_urls>") return p;
    var m = /^(\*|https?|wss?|ftp|file):\/\/([^/]*)(\/.*)?$/i.exec(p);
    if (!m) return null;
    var scheme = m[1].toLowerCase(), host = m[2], path = m[3] || "/*";
    if (scheme === "file") return "file://" + host + path;
    host = host.replace(/:\*$/, "").replace(/:\d+$/, "");
    if (!host) return null;
    if (host !== "*" && host.indexOf("*.") !== 0 && host.indexOf("*") >= 0) {
      host = host.replace(/\*/g, "");
      if (!host || host.charAt(0) === ".") host = "*" + host;
    }
    return scheme + "://" + host + path;
  }
  function fixPatterns(arr) {
    return dedupe((arr || []).map(fixMatchPattern).filter(Boolean));
  }
  function hash8(s) {
    var h = 0x811c9dc5;
    for (var i = 0; i < s.length; i++) {
      h ^= s.charCodeAt(i);
      h = Math.imul(h, 0x01000193) >>> 0;
    }
    return ("0000000" + h.toString(16)).slice(-8);
  }
  function extensionId(seed, name) {
    var base = String(seed || "extension").toLowerCase()
      .replace(/[^a-z0-9._-]+/g, "-").replace(/^-+|-+$/g, "");
    if (base.length < 3) base = "extension";
    return base + "-" + hash8(base + ":" + String(name || "")) + "@baccus";
  }
  function sanitizeVersion(v) {
    var m = /[0-9]+(\.[0-9]+){0,3}/.exec(String(v || ""));
    return m ? m[0] : "1.0";
  }
  function sanitizeDnrRules(rules) {
    var out = [], dropped = 0, ids = {}, maxId = 0;
    (Array.isArray(rules) ? rules : []).forEach(function (rule) {
      if (!isObj(rule) || !isObj(rule.action) || !ACTION_TYPES[rule.action.type] ||
          !isObj(rule.condition)) { dropped++; return; }
      var r = clone(rule), c = r.condition, key;
      for (key in c) if (!CONDITION_KEYS[key]) delete c[key];
      if (c.urlFilter && c.regexFilter) delete c.regexFilter;
      if (c.regexFilter) {
        try { new RegExp(c.regexFilter); } catch (e) { dropped++; return; }
      }
      ["resourceTypes", "excludedResourceTypes"].forEach(function (k) {
        if (Array.isArray(c[k])) {
          var had = c[k].length;
          c[k] = c[k].filter(function (t) { return RESOURCE_TYPES[t]; });
          if (had && !c[k].length && k === "resourceTypes") r.__drop = true;
          if (!c[k].length) delete c[k];
        }
      });
      if (r.__drop) { dropped++; return; }
      if (c.domainType && c.domainType !== "firstParty" &&
          c.domainType !== "thirdParty") delete c.domainType;
      ["requestMethods", "excludedRequestMethods"].forEach(function (k) {
        if (Array.isArray(c[k])) {
          c[k] = c[k].map(function (x) { return String(x).toLowerCase(); })
            .filter(function (x) {
              return /^(get|post|put|delete|head|options|patch|other)$/.test(x);
            });
          if (!c[k].length) delete c[k];
        }
      });
      if (r.action.type === "redirect" && isObj(r.action.redirect)) {
        var rd = r.action.redirect;
        if (rd.extensionPath) rd.extensionPath = "/" + cleanPath(rd.extensionPath);
        if (!rd.url && !rd.extensionPath && !rd.regexSubstitution && !rd.transform) {
          dropped++; return;
        }
      }
      if (r.action.type === "modifyHeaders") {
        var ok = true;
        ["requestHeaders", "responseHeaders"].forEach(function (k) {
          if (Array.isArray(r.action[k])) {
            r.action[k] = r.action[k].filter(function (h) {
              return isObj(h) && h.header &&
                /^(append|set|remove)$/.test(h.operation || "");
            });
            if (!r.action[k].length) delete r.action[k];
          }
        });
        if (!r.action.requestHeaders && !r.action.responseHeaders) ok = false;
        if (!ok) { dropped++; return; }
      }
      var id = Math.floor(Number(r.id));
      if (!(id >= 1) || ids[id]) id = maxId + 1;
      while (ids[id]) id++;
      r.id = id; ids[id] = true;
      if (id > maxId) maxId = id;
      var prio = Math.floor(Number(r.priority));
      if (prio >= 1) r.priority = prio; else delete r.priority;
      out.push(r);
    });
    return { rules: out, dropped: dropped };
  }

  function convertManifest(input, entryNames, seed, opts) {
    opts = opts || {};
    var warnings = [];
    function warn(s) { warnings.push(s); }
    if (!isObj(input)) throw new Error("manifest.json is not an object");
    if (input.app) throw new Error("Chrome app形式は追加できません");
    var m = clone(input);
    var entries = {};
    (entryNames || []).forEach(function (n) {
      entries[cleanPath(String(n).replace(/\\/g, "/"))] = true;
    });
    var hasEntries = Object.keys(entries).length > 0;
    function exists(p) {
      if (!hasEntries || typeof p !== "string" || !p) return !!p;
      var c = cleanPath(p);
      if (entries[c]) return true;
      if (c.indexOf("*") >= 0) {
        var prefix = c.slice(0, c.indexOf("*"));
        return Object.keys(entries).some(function (e) {
          return e.indexOf(prefix) === 0;
        });
      }
      return false;
    }
    function filterFiles(arr) {
      return dedupe((Array.isArray(arr) ? arr : [])
        .filter(function (p) { return typeof p === "string"; })
        .map(cleanPath).filter(exists));
    }
    REMOVE_KEYS.forEach(function (k) {
      if (k in m) {
        if (k === "side_panel" && isObj(m.side_panel) && m.side_panel.default_path &&
            !m.sidebar_action) {
          m.sidebar_action = { default_panel: cleanPath(m.side_panel.default_path),
            default_title: m.name || "" };
        }
        delete m[k];
      }
    });
    var mv = m.manifest_version === 3 ? 3 : 2;
    m.manifest_version = mv;
    if (isObj(m.author)) m.author = m.author.name || m.author.email || "";
    if (!m.author) delete m.author;
    if (m.incognito && m.incognito !== "spanning") delete m.incognito;
    if (isObj(m.applications) && !m.browser_specific_settings) {
      m.browser_specific_settings = m.applications;
    }
    delete m.applications;

    var bg = isObj(m.background) ? m.background : null;
    if (bg) {
      delete bg.preferred_environment;
      if (bg.service_worker) {
        var sw = cleanPath(bg.service_worker);
        delete bg.service_worker;
        if (exists(sw)) bg.scripts = [sw];
        else warn("background service_worker missing: " + sw);
      }
      if (Array.isArray(bg.scripts)) {
        bg.scripts = filterFiles(bg.scripts);
        if (!bg.scripts.length) delete bg.scripts;
      }
      if (bg.page) {
        bg.page = cleanPath(bg.page);
        if (!exists(bg.page)) { warn("background page missing: " + bg.page); delete bg.page; }
      }
      if (bg.page && bg.scripts) delete bg.scripts;
      if (bg.type && bg.type !== "module") delete bg.type;
      if (bg.type === "module" && !bg.scripts) delete bg.type;
      if (mv === 3) delete bg.persistent;
      if (!bg.page && !bg.scripts) { delete m.background; warn("background removed"); }
      else m.background = bg;
    }

    function cleanAction(a) {
      if (!isObj(a)) return null;
      var out = clone(a);
      delete out.chrome_style;
      if (typeof out.default_icon === "string") {
        out.default_icon = cleanPath(out.default_icon);
        if (!exists(out.default_icon)) delete out.default_icon;
      } else if (isObj(out.default_icon)) {
        var icons = {};
        Object.keys(out.default_icon).forEach(function (size) {
          var p = cleanPath(out.default_icon[size]);
          if (exists(p)) icons[size] = p;
        });
        if (Object.keys(icons).length) out.default_icon = icons;
        else delete out.default_icon;
      }
      if (out.default_popup) {
        out.default_popup = cleanPath(out.default_popup);
        if (!exists(out.default_popup)) {
          warn("popup missing: " + out.default_popup);
          delete out.default_popup;
        }
      }
      if (Array.isArray(out.show_matches)) out.show_matches = fixPatterns(out.show_matches);
      if (Array.isArray(out.hide_matches)) out.hide_matches = fixPatterns(out.hide_matches);
      if (Array.isArray(out.theme_icons)) {
        out.theme_icons = out.theme_icons.filter(function (t) {
          return isObj(t) && exists(t.light) && exists(t.dark);
        });
        if (!out.theme_icons.length) delete out.theme_icons;
      }
      return out;
    }
    if (mv === 3) {
      var act = cleanAction(m.action || m.browser_action || m.page_action);
      delete m.browser_action; delete m.page_action;
      if (act) m.action = act; else delete m.action;
    } else {
      var ba = cleanAction(m.browser_action || m.action);
      delete m.action;
      if (ba) m.browser_action = ba; else delete m.browser_action;
      var pa = cleanAction(m.page_action);
      if (pa) m.page_action = pa; else delete m.page_action;
    }
    if (isObj(m.commands)) {
      var from = mv === 3 ? "_execute_browser_action" : "_execute_action";
      var to = mv === 3 ? "_execute_action" : "_execute_browser_action";
      if (m.commands[from] && !m.commands[to]) m.commands[to] = m.commands[from];
      delete m.commands[from];
      Object.keys(m.commands).forEach(function (name) {
        var cmd = m.commands[name];
        if (isObj(cmd) && isObj(cmd.suggested_key)) {
          ["chromeos", "ios", "android"].forEach(function (k) {
            delete cmd.suggested_key[k];
          });
        }
      });
    }
    if (m.options_page && !m.options_ui) {
      m.options_ui = { page: cleanPath(m.options_page), open_in_tab: true };
    }
    delete m.options_page;
    if (isObj(m.options_ui)) {
      delete m.options_ui.chrome_style;
      if (m.options_ui.page) {
        m.options_ui.page = cleanPath(m.options_ui.page);
        if (!exists(m.options_ui.page)) {
          warn("options page missing: " + m.options_ui.page);
          delete m.options_ui;
        }
      } else delete m.options_ui;
    }
    if (m.devtools_page) {
      m.devtools_page = cleanPath(m.devtools_page);
      if (!exists(m.devtools_page)) {
        warn("devtools page missing: " + m.devtools_page);
        delete m.devtools_page;
      }
    }
    if (isObj(m.sidebar_action)) {
      delete m.sidebar_action.chrome_style;
      if (m.sidebar_action.default_panel) {
        m.sidebar_action.default_panel = cleanPath(m.sidebar_action.default_panel);
        if (!exists(m.sidebar_action.default_panel)) delete m.sidebar_action;
      }
      if (m.sidebar_action && typeof m.sidebar_action.default_icon === "string") {
        m.sidebar_action.default_icon = cleanPath(m.sidebar_action.default_icon);
        if (!exists(m.sidebar_action.default_icon)) {
          delete m.sidebar_action.default_icon;
        }
      }
    }
    if (isObj(m.chrome_url_overrides)) {
      var nt = m.chrome_url_overrides.newtab;
      if (nt && exists(nt)) m.chrome_url_overrides = { newtab: cleanPath(nt) };
      else delete m.chrome_url_overrides;
    }
    if (isObj(m.externally_connectable)) {
      var ec = {};
      if (Array.isArray(m.externally_connectable.ids)) ec.ids = m.externally_connectable.ids;
      if (Array.isArray(m.externally_connectable.matches)) {
        ec.matches = fixPatterns(m.externally_connectable.matches);
      }
      if (ec.ids || (ec.matches && ec.matches.length)) m.externally_connectable = ec;
      else delete m.externally_connectable;
    }
    if (isObj(m.storage) && m.storage.managed_schema &&
        !exists(m.storage.managed_schema)) delete m.storage;
    if (isObj(m.user_scripts) && m.user_scripts.api_script &&
        !exists(m.user_scripts.api_script)) delete m.user_scripts;

    var csp = m.content_security_policy;
    function cleanCspString(s) {
      if (mv === 3 && typeof s === "string") {
        return s.replace(/'unsafe-eval'/g, "").replace(/\s+/g, " ").trim();
      }
      return s;
    }
    if (typeof csp === "string") {
      if (mv === 3) m.content_security_policy = { extension_pages: cleanCspString(csp) };
      else m.content_security_policy = cleanCspString(csp);
    } else if (isObj(csp)) {
      if (mv === 3) {
        if (csp.extension_pages) {
          m.content_security_policy = { extension_pages: cleanCspString(csp.extension_pages) };
        } else delete m.content_security_policy;
      } else if (csp.extension_pages) {
        m.content_security_policy = cleanCspString(csp.extension_pages);
      } else delete m.content_security_policy;
    } else if (csp !== undefined) delete m.content_security_policy;

    if (Array.isArray(m.web_accessible_resources)) {
      if (mv === 3) {
        var warOut = [];
        m.web_accessible_resources.forEach(function (item) {
          if (typeof item === "string") {
            var r = cleanPath(item);
            if (exists(r)) warOut.push({ resources: [r], matches: ["*://*/*"] });
          } else if (isObj(item)) {
            var resources = filterFiles(item.resources);
            if (!resources.length) return;
            var entry = { resources: resources };
            var matches = fixPatterns(item.matches);
            if (matches.length) entry.matches = matches;
            if (Array.isArray(item.extension_ids) && item.extension_ids.length) {
              entry.extension_ids = item.extension_ids;
            }
            if (!entry.matches && !entry.extension_ids) entry.matches = ["*://*/*"];
            warOut.push(entry);
          }
        });
        if (warOut.length) m.web_accessible_resources = warOut;
        else delete m.web_accessible_resources;
      } else {
        var flat = [];
        m.web_accessible_resources.forEach(function (item) {
          if (typeof item === "string") flat.push(item);
          else if (isObj(item) && Array.isArray(item.resources)) {
            flat = flat.concat(item.resources);
          }
        });
        flat = filterFiles(flat);
        if (flat.length) m.web_accessible_resources = flat;
        else delete m.web_accessible_resources;
      }
    }

    if (Array.isArray(m.content_scripts)) {
      var keptCs = [];
      m.content_scripts.forEach(function (cs) {
        if (!isObj(cs)) return;
        var out = clone(cs);
        delete out.match_origin_as_fallback;
        out.matches = fixPatterns(out.matches);
        if (Array.isArray(out.exclude_matches)) {
          out.exclude_matches = fixPatterns(out.exclude_matches);
          if (!out.exclude_matches.length) delete out.exclude_matches;
        }
        if (Array.isArray(out.js)) out.js = filterFiles(out.js);
        if (Array.isArray(out.css)) out.css = filterFiles(out.css);
        if (out.world && out.world !== "MAIN" && out.world !== "ISOLATED") delete out.world;
        if (out.run_at && ["document_start", "document_end", "document_idle"]
            .indexOf(out.run_at) < 0) delete out.run_at;
        var hasJs = Array.isArray(out.js) && out.js.length;
        var hasCss = Array.isArray(out.css) && out.css.length;
        if (!hasJs) delete out.js;
        if (!hasCss) delete out.css;
        if ((hasJs || hasCss) && out.matches.length) keptCs.push(out);
        else warn("content_script dropped");
      });
      if (keptCs.length) m.content_scripts = keptCs;
      else delete m.content_scripts;
    }
    if (isObj(m.icons)) {
      var keptIcons = {};
      Object.keys(m.icons).forEach(function (size) {
        var p = cleanPath(m.icons[size]);
        if (exists(p)) keptIcons[size] = p;
      });
      if (Object.keys(keptIcons).length) m.icons = keptIcons;
      else delete m.icons;
    }

    function filterPermissions(arr) {
      var plain = [], hosts = [];
      (Array.isArray(arr) ? arr : []).forEach(function (p) {
        if (typeof p !== "string") return;
        if (isHostPattern(p)) {
          var fixed = fixMatchPattern(p);
          if (fixed) hosts.push(fixed);
        } else if (!KNOWN_PERMISSIONS[p]) {
          warn("permission dropped: " + p);
        } else if (mv === 2 && p.indexOf("declarativeNetRequest") === 0) {
          warn("permission dropped in MV2: " + p);
        } else if (mv === 2 && p === "scripting") {
          warn("permission dropped in MV2: " + p);
        } else plain.push(p);
      });
      return { plain: dedupe(plain), hosts: dedupe(hosts) };
    }
    var perms = filterPermissions(m.permissions);
    var hostPerms = dedupe(fixPatterns(m.host_permissions).concat(
      mv === 3 ? perms.hosts : []));
    m.permissions = mv === 3 ? perms.plain
      : dedupe(perms.plain.concat(perms.hosts, fixPatterns(m.host_permissions)));
    if (mv === 3) {
      if (hostPerms.length) m.host_permissions = hostPerms;
      else delete m.host_permissions;
    } else delete m.host_permissions;
    var opt = filterPermissions(m.optional_permissions);
    var optHosts = dedupe(fixPatterns(m.optional_host_permissions).concat(opt.hosts));
    if (mv === 3) {
      m.optional_permissions = opt.plain;
      if (optHosts.length) m.optional_host_permissions = optHosts;
      else delete m.optional_host_permissions;
    } else {
      m.optional_permissions = dedupe(opt.plain.concat(optHosts));
      delete m.optional_host_permissions;
    }
    if (!m.optional_permissions.length) delete m.optional_permissions;
    if (!m.permissions.length) delete m.permissions;

    if (mv === 2) {
      if (m.declarative_net_request) {
        delete m.declarative_net_request;
        warn("declarative_net_request dropped in MV2");
      }
    } else if (isObj(m.declarative_net_request)) {
      var rules = Array.isArray(m.declarative_net_request.rule_resources)
        ? m.declarative_net_request.rule_resources : [];
      var seenIds = {}, keptRules = [];
      rules.forEach(function (rule) {
        if (!isObj(rule) || !rule.id || seenIds[rule.id]) return;
        var p = cleanPath(rule.path || "");
        if (!exists(p)) { warn("ruleset missing: " + p); return; }
        seenIds[rule.id] = true;
        keptRules.push({ id: String(rule.id), enabled: !!rule.enabled, path: p });
      });
      var maxStatic = opts.maxStaticRulesets || 50;
      var maxEnabled = opts.maxEnabledRulesets || 10;
      if (keptRules.length > maxStatic) {
        var enabledFirst = keptRules.filter(function (r) { return r.enabled; })
          .concat(keptRules.filter(function (r) { return !r.enabled; }));
        var droppedIds = enabledFirst.slice(maxStatic).map(function (r) { return r.id; });
        keptRules = enabledFirst.slice(0, maxStatic);
        warn("rulesets dropped over limit " + maxStatic + ": " + droppedIds.join(","));
      }
      var enabledCount = 0;
      keptRules.forEach(function (r) {
        if (r.enabled) {
          enabledCount++;
          if (enabledCount > maxEnabled) {
            r.enabled = false;
            warn("ruleset disabled over enabled limit: " + r.id);
          }
        }
      });
      if (keptRules.length) {
        m.declarative_net_request = { rule_resources: keptRules };
        m.permissions = dedupe((m.permissions || []).concat(["declarativeNetRequest"]));
      } else delete m.declarative_net_request;
    }

    var messages = opts.messages || {};
    function resolveMsg(value, fallback) {
      if (typeof value !== "string" || value.indexOf("__MSG_") !== 0) {
        return value || fallback;
      }
      var key = value.replace(/^__MSG_/, "").replace(/__$/, "");
      var item = messages[key];
      if (item && item.message) return item.message;
      if (typeof item === "string") return item;
      return fallback || key;
    }
    var locale = typeof m.default_locale === "string" ? m.default_locale : "";
    if (locale && hasEntries && !entries["_locales/" + locale + "/messages.json"]) {
      warn("default_locale missing: " + locale);
      delete m.default_locale;
      locale = "";
    }
    if (!locale) {
      m.name = resolveMsg(m.name, seed || "extension");
      if (m.description) m.description = resolveMsg(m.description, "");
      if (m.short_name) m.short_name = resolveMsg(m.short_name, "");
      ["action", "browser_action", "page_action", "sidebar_action"].forEach(function (k) {
        if (isObj(m[k]) && m[k].default_title) {
          m[k].default_title = resolveMsg(m[k].default_title, m.name);
        }
      });
    }
    if (!m.name) m.name = seed || "extension";
    m.version = sanitizeVersion(m.version);

    var specific = isObj(m.browser_specific_settings)
      ? m.browser_specific_settings : {};
    delete specific.safari;
    var gecko = isObj(specific.gecko) ? specific.gecko : {};
    var gid = typeof gecko.id === "string" ? gecko.id : "";
    if (!gid || (gid.indexOf("@") < 0 && gid.charAt(0) !== "{")) {
      gecko.id = extensionId(seed, m.name);
    }
    delete gecko.strict_min_version;
    delete gecko.strict_max_version;
    specific.gecko = gecko;
    if (isObj(specific.gecko_android)) {
      delete specific.gecko_android.strict_min_version;
      delete specific.gecko_android.strict_max_version;
      if (!Object.keys(specific.gecko_android).length) delete specific.gecko_android;
    }
    m.browser_specific_settings = specific;
    return { manifest: m, warnings: warnings };
  }

  function decodeText(bytes) {
    if (typeof bytes === "string") return bytes;
    if (typeof TextDecoder !== "undefined") return new TextDecoder().decode(bytes);
    if (typeof Buffer !== "undefined") return Buffer.from(bytes).toString("utf8");
    var s = "";
    for (var i = 0; i < bytes.length; i++) s += String.fromCharCode(bytes[i]);
    return decodeURIComponent(escape(s));
  }
  function encodeText(text) {
    if (typeof TextEncoder !== "undefined") return new TextEncoder().encode(text);
    if (typeof Buffer !== "undefined") return Buffer.from(text, "utf8");
    var bin = unescape(encodeURIComponent(text)), out = new Uint8Array(bin.length);
    for (var i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
    return out;
  }
  function convertEntries(entries, seed, opts) {
    opts = opts || {};
    var names = Object.keys(entries).map(function (n) {
      return n.replace(/\\/g, "/");
    });
    var byName = {};
    Object.keys(entries).forEach(function (n) {
      byName[n.replace(/\\/g, "/")] = entries[n];
    });
    var manifests = {};
    names.forEach(function (n) {
      if (n === "manifest.json" || n.slice(-14) === "/manifest.json") {
        try { manifests[n] = parseManifest(decodeText(byName[n])); } catch (e) {}
      }
    });
    var manifestPath = findManifestPath(names, manifests);
    if (!manifestPath) throw new Error("manifest.jsonがありません");
    var prefix = manifestPath.slice(0, manifestPath.length - "manifest.json".length);
    var out = {};
    names.forEach(function (n) {
      if (prefix && n.indexOf(prefix) !== 0) return;
      var rel = n.slice(prefix.length);
      if (!rel || rel.slice(-1) === "/") return;
      if (rel.indexOf("META-INF/") === 0 || rel.indexOf("_metadata/") === 0 ||
          rel.indexOf("__MACOSX/") === 0 || rel === ".DS_Store" ||
          rel.indexOf("/.DS_Store") >= 0) return;
      out[rel] = byName[n];
    });
    var messages = {};
    Object.keys(out).forEach(function (n) {
      if (/^_locales\/[^/]+\/messages\.json$/.test(n)) {
        try {
          var parsed = parseManifest(decodeText(out[n]));
          Object.keys(parsed).forEach(function (k) {
            if (!(k in messages)) messages[k] = parsed[k];
          });
        } catch (e) {}
      }
    });
    var manifest = manifests[manifestPath];
    var result = convertManifest(manifest, Object.keys(out), seed,
      Object.assign({}, opts, { messages: messages }));
    var warnings = result.warnings.slice();
    var dnr = result.manifest.declarative_net_request;
    if (dnr && Array.isArray(dnr.rule_resources)) {
      dnr.rule_resources.forEach(function (rule) {
        try {
          var rules = JSON.parse(decodeText(out[rule.path]));
          var clean = sanitizeDnrRules(rules);
          out[rule.path] = encodeText(JSON.stringify(clean.rules));
          if (clean.dropped) {
            warnings.push("dnr rules dropped in " + rule.id + ": " + clean.dropped);
          }
        } catch (e) {
          warnings.push("dnr rules unreadable: " + rule.path);
        }
      });
    }
    var bgScripts = result.manifest.background &&
      result.manifest.background.scripts;
    if (Array.isArray(bgScripts)) {
      bgScripts.forEach(function (p) {
        if (out[p] && decodeText(out[p]).indexOf("importScripts(") >= 0) {
          warnings.push("background uses importScripts: " + p);
        }
      });
    }
    out["manifest.json"] = encodeText(JSON.stringify(result.manifest));
    return { entries: out, manifest: result.manifest, warnings: warnings,
      manifestPath: manifestPath };
  }

  var api = {
    parseManifest: parseManifest,
    crxZipOffset: crxZipOffset,
    findManifestPath: findManifestPath,
    fixMatchPattern: fixMatchPattern,
    extensionId: extensionId,
    sanitizeVersion: sanitizeVersion,
    sanitizeDnrRules: sanitizeDnrRules,
    convertManifest: convertManifest,
    convertEntries: convertEntries
  };
  root.BaccusConvert = api;
  if (typeof module !== "undefined" && module.exports) module.exports = api;
})(typeof window !== "undefined" ? window : globalThis);
