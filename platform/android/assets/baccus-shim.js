(function () {
  "use strict";
  if (window.browser && window.browser.runtime && window.browser.runtime.id &&
      !window.__baccusForceShim) {
    if (!window.chrome) window.chrome = window.browser;
    return;
  }
  var listeners = {}, pending = {}, ports = [], nextId = 1;
  var extId = window.__baccusExtId || "baccus-extension";
  function makeEvent(name) {
    return {
      addListener: function (fn) { (listeners[name] = listeners[name] || []).push(fn); },
      removeListener: function (fn) {
        var a = listeners[name] || [], i = a.indexOf(fn);
        if (i >= 0) a.splice(i, 1);
      },
      hasListener: function (fn) { return (listeners[name] || []).indexOf(fn) >= 0; },
      hasListeners: function () { return (listeners[name] || []).length > 0; }
    };
  }
  function dispatch(name, args) {
    var results = [];
    (listeners[name] || []).slice().forEach(function (fn) {
      try { results.push(fn.apply(null, args || [])); }
      catch (e) { results.push(undefined); }
    });
    return results;
  }
  function hasBridge() {
    try {
      return !!((window.webkit && window.webkit.messageHandlers &&
        window.webkit.messageHandlers.baccusExt) || window.BaccusExtBridge);
    } catch (e) { return false; }
  }
  function post(type, payload, id) {
    var message = { type: type, payload: payload || {}, id: id || 0, extId: extId };
    try { window.webkit.messageHandlers.baccusExt.postMessage(message); } catch (e) {}
    try {
      if (window.BaccusExtBridge) {
        window.BaccusExtBridge.postMessage(JSON.stringify(message));
      }
    } catch (e) {}
  }
  function request(type, payload, fallback, cb) {
    var promise;
    if (!hasBridge()) {
      promise = Promise.resolve(fallback);
    } else {
      var id = nextId++;
      promise = new Promise(function (resolve) {
        pending[id] = resolve;
        post(type, payload, id);
        if (typeof setTimeout === "function") {
          setTimeout(function () {
            if (pending[id]) { delete pending[id]; resolve(fallback); }
          }, 3000);
        }
      });
    }
    if (typeof cb === "function") promise.then(function (v) { cb(v); });
    return promise;
  }
  function dual(type, fallback) {
    return function () {
      var args = Array.prototype.slice.call(arguments);
      var cb = typeof args[args.length - 1] === "function" ? args.pop() : null;
      return request(type, { args: args }, fallback, cb);
    };
  }
  function storageArea(area) {
    return {
      QUOTA_BYTES: 10485760,
      get: function (keys, cb) {
        if (typeof keys === "function") { cb = keys; keys = null; }
        return request("storage.get", { area: area, keys: keys }, {}, cb);
      },
      set: function (items, cb) {
        return request("storage.set", { area: area, items: items }, undefined, cb);
      },
      remove: function (keys, cb) {
        return request("storage.remove", { area: area, keys: keys }, undefined, cb);
      },
      clear: function (cb) {
        return request("storage.clear", { area: area }, undefined, cb);
      },
      getBytesInUse: function (keys, cb) {
        if (typeof keys === "function") { cb = keys; keys = null; }
        return request("storage.getBytesInUse", { area: area, keys: keys }, 0, cb);
      },
      setAccessLevel: function (options, cb) {
        return request("storage.setAccessLevel",
          { area: area, options: options }, undefined, cb);
      },
      onChanged: makeEvent("storage." + area + ".onChanged")
    };
  }
  function actionApi(name) {
    var state = { badgeText: "", title: "", popup: "" };
    function setter(key, type) {
      return function (details, cb) {
        details = details || {};
        if (details[key] !== undefined) state[key] = details[key];
        else if (details.text !== undefined) state[key] = details.text;
        else if (details.title !== undefined) state[key] = details.title;
        else if (details.popup !== undefined) state[key] = details.popup;
        return request(type, details, undefined, cb);
      };
    }
    function getter(key, type) {
      return function (details, cb) {
        if (typeof details === "function") { cb = details; details = {}; }
        return request(type, details || {}, state[key], cb);
      };
    }
    return {
      setBadgeText: setter("badgeText", name + ".setBadgeText"),
      getBadgeText: getter("badgeText", name + ".getBadgeText"),
      setBadgeBackgroundColor: dual(name + ".setBadgeBackgroundColor", undefined),
      getBadgeBackgroundColor: dual(name + ".getBadgeBackgroundColor", [0, 0, 0, 0]),
      setBadgeTextColor: dual(name + ".setBadgeTextColor", undefined),
      setTitle: setter("title", name + ".setTitle"),
      getTitle: getter("title", name + ".getTitle"),
      setPopup: setter("popup", name + ".setPopup"),
      getPopup: getter("popup", name + ".getPopup"),
      setIcon: dual(name + ".setIcon", undefined),
      enable: dual(name + ".enable", undefined),
      disable: dual(name + ".disable", undefined),
      isEnabled: dual(name + ".isEnabled", true),
      openPopup: dual(name + ".openPopup", undefined),
      onClicked: makeEvent(name + ".onClicked")
    };
  }
  function connect(info) {
    var name = typeof info === "string" ? info : (info && info.name) || "";
    var port = {
      name: name,
      sender: { id: extId },
      onMessage: makeEvent("port." + name + ".onMessage"),
      onDisconnect: makeEvent("port." + name + ".onDisconnect"),
      postMessage: function (message) {
        post("runtime.portMessage", { name: name, message: message });
      },
      disconnect: function () {
        var i = ports.indexOf(port);
        if (i >= 0) ports.splice(i, 1);
        post("runtime.portDisconnect", { name: name });
      }
    };
    ports.push(port);
    post("runtime.connect", { name: name });
    return port;
  }
  var enabledRulesets = [], dynamicRules = [], sessionRules = [];
  function rulesetApi(getList, setList, type) {
    return {
      update: function (options, cb) {
        options = options || {};
        var remove = options.removeRuleIds || [];
        setList(getList().filter(function (r) {
          return remove.indexOf(r.id) < 0;
        }).concat(options.addRules || []));
        return request(type, options, undefined, cb);
      },
      get: function (cb) { return request(type + ".get", {}, getList(), cb); }
    };
  }
  var dynamicApi = rulesetApi(function () { return dynamicRules; },
    function (v) { dynamicRules = v; }, "dnr.updateDynamicRules");
  var sessionApi = rulesetApi(function () { return sessionRules; },
    function (v) { sessionRules = v; }, "dnr.updateSessionRules");
  function privacySetting(name) {
    return {
      get: function (details, cb) {
        if (typeof details === "function") { cb = details; details = {}; }
        return request("privacy.get", { name: name, details: details || {} },
          { levelOfControl: "controllable_by_this_extension", value: null }, cb);
      },
      set: function (details, cb) {
        return request("privacy.set", { name: name, details: details }, undefined, cb);
      },
      clear: function (details, cb) {
        if (typeof details === "function") { cb = details; details = {}; }
        return request("privacy.clear", { name: name, details: details || {} },
          undefined, cb);
      },
      onChange: makeEvent("privacy." + name + ".onChange")
    };
  }
  var api = {
    runtime: {
      id: extId,
      lastError: undefined,
      getManifest: function () { return window.__baccusManifest || {}; },
      getURL: function (path) {
        return "baccus-ext://" + extId + "/" + String(path || "").replace(/^\//, "");
      },
      getPlatformInfo: function (cb) {
        return request("runtime.getPlatformInfo", {},
          { os: "ios", arch: "arm64", nacl_arch: "arm64" }, cb);
      },
      getBrowserInfo: function (cb) {
        return request("runtime.getBrowserInfo", {},
          { name: "Baccus", vendor: "Baccus", version: "1.0", buildID: "" }, cb);
      },
      getContexts: dual("runtime.getContexts", []),
      sendMessage: function () {
        var args = Array.prototype.slice.call(arguments);
        var cb = typeof args[args.length - 1] === "function" ? args.pop() : null;
        var message = args.length > 1 ? args[1] : args[0];
        return request("runtime.sendMessage", { message: message }, undefined, cb);
      },
      connect: connect,
      connectNative: function (name) { return connect({ name: name }); },
      sendNativeMessage: dual("runtime.sendNativeMessage", undefined),
      openOptionsPage: dual("runtime.openOptionsPage", undefined),
      setUninstallURL: dual("runtime.setUninstallURL", undefined),
      reload: function () { post("runtime.reload", {}); },
      restart: function () { post("runtime.reload", {}); },
      onMessage: makeEvent("runtime.onMessage"),
      onMessageExternal: makeEvent("runtime.onMessageExternal"),
      onConnect: makeEvent("runtime.onConnect"),
      onConnectExternal: makeEvent("runtime.onConnectExternal"),
      onInstalled: makeEvent("runtime.onInstalled"),
      onStartup: makeEvent("runtime.onStartup"),
      onSuspend: makeEvent("runtime.onSuspend"),
      onUpdateAvailable: makeEvent("runtime.onUpdateAvailable"),
      onBrowserUpdateAvailable: makeEvent("runtime.onBrowserUpdateAvailable")
    },
    i18n: {
      getMessage: function (key, substitutions) {
        var messages = window.__baccusMessages || {};
        var item = messages[key];
        var text = typeof item === "string" ? item
          : item && item.message ? item.message : "";
        if (!text) return "";
        var subs = substitutions === undefined ? []
          : Array.isArray(substitutions) ? substitutions : [substitutions];
        subs.forEach(function (value, i) {
          text = text.replace(new RegExp("\\$" + (i + 1), "g"), String(value));
        });
        return text;
      },
      getUILanguage: function () {
        return (window.navigator && window.navigator.language) || "ja";
      },
      getAcceptLanguages: function (cb) {
        return request("i18n.getAcceptLanguages", {}, [api.i18n.getUILanguage()], cb);
      },
      detectLanguage: function (text, cb) {
        return request("i18n.detectLanguage", { text: text },
          { isReliable: false, languages: [] }, cb);
      }
    },
    storage: {
      local: storageArea("local"), sync: storageArea("sync"),
      session: storageArea("session"), managed: storageArea("managed"),
      onChanged: makeEvent("storage.onChanged")
    },
    tabs: {
      query: dual("tabs.query", []), get: dual("tabs.get", {}),
      getCurrent: dual("tabs.getCurrent", undefined),
      create: dual("tabs.create", {}), update: dual("tabs.update", {}),
      remove: dual("tabs.remove", undefined), reload: dual("tabs.reload", undefined),
      duplicate: dual("tabs.duplicate", {}), move: dual("tabs.move", []),
      highlight: dual("tabs.highlight", {}),
      sendMessage: dual("tabs.sendMessage", undefined),
      executeScript: dual("tabs.executeScript", []),
      insertCSS: dual("tabs.insertCSS", undefined),
      removeCSS: dual("tabs.removeCSS", undefined),
      captureVisibleTab: dual("tabs.captureVisibleTab", ""),
      detectLanguage: dual("tabs.detectLanguage", "und"),
      goBack: dual("tabs.goBack", undefined),
      goForward: dual("tabs.goForward", undefined),
      onCreated: makeEvent("tabs.onCreated"), onUpdated: makeEvent("tabs.onUpdated"),
      onRemoved: makeEvent("tabs.onRemoved"),
      onActivated: makeEvent("tabs.onActivated"), onMoved: makeEvent("tabs.onMoved"),
      onAttached: makeEvent("tabs.onAttached"),
      onDetached: makeEvent("tabs.onDetached"),
      onHighlighted: makeEvent("tabs.onHighlighted"),
      onReplaced: makeEvent("tabs.onReplaced"),
      onZoomChange: makeEvent("tabs.onZoomChange")
    },
    windows: {
      get: dual("windows.get", {}), getCurrent: dual("windows.getCurrent", {}),
      getLastFocused: dual("windows.getLastFocused", {}),
      getAll: dual("windows.getAll", []), create: dual("windows.create", {}),
      update: dual("windows.update", {}), remove: dual("windows.remove", undefined),
      onCreated: makeEvent("windows.onCreated"),
      onRemoved: makeEvent("windows.onRemoved"),
      onFocusChanged: makeEvent("windows.onFocusChanged"),
      onBoundsChanged: makeEvent("windows.onBoundsChanged")
    },
    webRequest: {
      MAX_HANDLER_BEHAVIOR_CHANGED_CALLS_PER_10_MINUTES: 20,
      handlerBehaviorChanged: function (cb) {
        return request("webRequest.handlerBehaviorChanged", {}, undefined, cb);
      },
      onBeforeRequest: makeEvent("webRequest.onBeforeRequest"),
      onBeforeSendHeaders: makeEvent("webRequest.onBeforeSendHeaders"),
      onSendHeaders: makeEvent("webRequest.onSendHeaders"),
      onHeadersReceived: makeEvent("webRequest.onHeadersReceived"),
      onAuthRequired: makeEvent("webRequest.onAuthRequired"),
      onBeforeRedirect: makeEvent("webRequest.onBeforeRedirect"),
      onResponseStarted: makeEvent("webRequest.onResponseStarted"),
      onCompleted: makeEvent("webRequest.onCompleted"),
      onErrorOccurred: makeEvent("webRequest.onErrorOccurred"),
      onActionIgnored: makeEvent("webRequest.onActionIgnored")
    },
    declarativeNetRequest: {
      DYNAMIC_RULESET_ID: "_dynamic", SESSION_RULESET_ID: "_session",
      GUARANTEED_MINIMUM_STATIC_RULES: 30000,
      MAX_NUMBER_OF_STATIC_RULESETS: 50,
      MAX_NUMBER_OF_ENABLED_STATIC_RULESETS: 10,
      MAX_NUMBER_OF_DYNAMIC_RULES: 30000, MAX_NUMBER_OF_SESSION_RULES: 5000,
      MAX_NUMBER_OF_DYNAMIC_AND_SESSION_RULES: 5000,
      MAX_NUMBER_OF_REGEX_RULES: 1000,
      MAX_NUMBER_OF_DISABLED_STATIC_RULES: 5000,
      GETMATCHEDRULES_QUOTA_INTERVAL: 600000,
      MAX_GETMATCHEDRULES_CALLS_PER_INTERVAL: 20,
      updateDynamicRules: dynamicApi.update, getDynamicRules: dynamicApi.get,
      updateSessionRules: sessionApi.update, getSessionRules: sessionApi.get,
      updateEnabledRulesets: function (options, cb) {
        options = options || {};
        enabledRulesets = enabledRulesets.filter(function (id) {
          return (options.disableRulesetIds || []).indexOf(id) < 0;
        }).concat(options.enableRulesetIds || []);
        enabledRulesets = enabledRulesets.filter(function (id, i) {
          return enabledRulesets.indexOf(id) === i;
        });
        return request("dnr.updateEnabledRulesets", options, undefined, cb);
      },
      getEnabledRulesets: function (cb) {
        return request("dnr.getEnabledRulesets", {}, enabledRulesets.slice(), cb);
      },
      getAvailableStaticRuleCount: dual("dnr.getAvailableStaticRuleCount", 30000),
      getDisabledRuleIds: dual("dnr.getDisabledRuleIds", []),
      updateStaticRules: dual("dnr.updateStaticRules", undefined),
      getMatchedRules: dual("dnr.getMatchedRules", { rulesMatchedInfo: [] }),
      isRegexSupported: function (options, cb) {
        var supported = true;
        try { new RegExp((options && options.regex) || ""); }
        catch (e) { supported = false; }
        return request("dnr.isRegexSupported", options || {},
          { isSupported: supported }, cb);
      },
      testMatchOutcome: dual("dnr.testMatchOutcome", { matchedRules: [] }),
      setExtensionActionOptions: dual("dnr.setExtensionActionOptions", undefined),
      onRuleMatchedDebug: makeEvent("declarativeNetRequest.onRuleMatchedDebug")
    },
    scripting: {
      executeScript: dual("scripting.executeScript", []),
      insertCSS: dual("scripting.insertCSS", undefined),
      removeCSS: dual("scripting.removeCSS", undefined),
      registerContentScripts: dual("scripting.registerContentScripts", undefined),
      unregisterContentScripts: dual("scripting.unregisterContentScripts", undefined),
      getRegisteredContentScripts: dual("scripting.getRegisteredContentScripts", []),
      updateContentScripts: dual("scripting.updateContentScripts", undefined)
    },
    userScripts: {
      register: dual("userScripts.register", {}),
      unregister: dual("userScripts.unregister", undefined),
      getScripts: dual("userScripts.getScripts", []),
      update: dual("userScripts.update", undefined),
      configureWorld: dual("userScripts.configureWorld", undefined),
      getWorldConfigurations: dual("userScripts.getWorldConfigurations", []),
      resetWorldConfiguration: dual("userScripts.resetWorldConfiguration", undefined),
      onBeforeScript: makeEvent("userScripts.onBeforeScript")
    },
    cookies: {
      get: dual("cookies.get", null), getAll: dual("cookies.getAll", []),
      set: dual("cookies.set", null), remove: dual("cookies.remove", null),
      getAllCookieStores: dual("cookies.getAllCookieStores", []),
      onChanged: makeEvent("cookies.onChanged")
    },
    contextMenus: {
      create: function (properties, cb) {
        request("contextMenus.create", properties || {}, undefined, cb);
        return (properties && properties.id) || "";
      },
      update: dual("contextMenus.update", undefined),
      remove: dual("contextMenus.remove", undefined),
      removeAll: dual("contextMenus.removeAll", undefined),
      onClicked: makeEvent("contextMenus.onClicked"),
      onShown: makeEvent("contextMenus.onShown"),
      onHidden: makeEvent("contextMenus.onHidden")
    },
    webNavigation: {
      getFrame: dual("webNavigation.getFrame", null),
      getAllFrames: dual("webNavigation.getAllFrames", []),
      onBeforeNavigate: makeEvent("webNavigation.onBeforeNavigate"),
      onCommitted: makeEvent("webNavigation.onCommitted"),
      onDOMContentLoaded: makeEvent("webNavigation.onDOMContentLoaded"),
      onCompleted: makeEvent("webNavigation.onCompleted"),
      onErrorOccurred: makeEvent("webNavigation.onErrorOccurred"),
      onCreatedNavigationTarget: makeEvent("webNavigation.onCreatedNavigationTarget"),
      onReferenceFragmentUpdated: makeEvent("webNavigation.onReferenceFragmentUpdated"),
      onTabReplaced: makeEvent("webNavigation.onTabReplaced"),
      onHistoryStateUpdated: makeEvent("webNavigation.onHistoryStateUpdated")
    },
    permissions: {
      contains: dual("permissions.contains", true),
      getAll: dual("permissions.getAll", { permissions: [], origins: [] }),
      request: dual("permissions.request", true),
      remove: dual("permissions.remove", true),
      onAdded: makeEvent("permissions.onAdded"),
      onRemoved: makeEvent("permissions.onRemoved")
    },
    alarms: {
      create: function (name, info) {
        if (typeof name === "object") { info = name; name = ""; }
        post("alarms.create", { name: name || "", info: info || {} });
      },
      get: dual("alarms.get", undefined), getAll: dual("alarms.getAll", []),
      clear: dual("alarms.clear", true), clearAll: dual("alarms.clearAll", true),
      onAlarm: makeEvent("alarms.onAlarm")
    },
    notifications: {
      create: dual("notifications.create", ""),
      update: dual("notifications.update", false),
      clear: dual("notifications.clear", false),
      getAll: dual("notifications.getAll", {}),
      getPermissionLevel: dual("notifications.getPermissionLevel", "granted"),
      onClicked: makeEvent("notifications.onClicked"),
      onClosed: makeEvent("notifications.onClosed"),
      onButtonClicked: makeEvent("notifications.onButtonClicked")
    },
    history: {
      search: dual("history.search", []), getVisits: dual("history.getVisits", []),
      addUrl: dual("history.addUrl", undefined),
      deleteUrl: dual("history.deleteUrl", undefined),
      deleteRange: dual("history.deleteRange", undefined),
      deleteAll: dual("history.deleteAll", undefined),
      onVisited: makeEvent("history.onVisited"),
      onVisitRemoved: makeEvent("history.onVisitRemoved")
    },
    bookmarks: {
      get: dual("bookmarks.get", []),
      getChildren: dual("bookmarks.getChildren", []),
      getRecent: dual("bookmarks.getRecent", []),
      getTree: dual("bookmarks.getTree", []),
      getSubTree: dual("bookmarks.getSubTree", []),
      search: dual("bookmarks.search", []), create: dual("bookmarks.create", {}),
      move: dual("bookmarks.move", {}), update: dual("bookmarks.update", {}),
      remove: dual("bookmarks.remove", undefined),
      removeTree: dual("bookmarks.removeTree", undefined),
      onCreated: makeEvent("bookmarks.onCreated"),
      onRemoved: makeEvent("bookmarks.onRemoved"),
      onChanged: makeEvent("bookmarks.onChanged"),
      onMoved: makeEvent("bookmarks.onMoved")
    },
    downloads: {
      download: dual("downloads.download", 0), search: dual("downloads.search", []),
      pause: dual("downloads.pause", undefined),
      resume: dual("downloads.resume", undefined),
      cancel: dual("downloads.cancel", undefined),
      erase: dual("downloads.erase", []), open: dual("downloads.open", undefined),
      show: dual("downloads.show", undefined),
      onCreated: makeEvent("downloads.onCreated"),
      onChanged: makeEvent("downloads.onChanged"),
      onDeterminingFilename: makeEvent("downloads.onDeterminingFilename")
    },
    management: {
      get: dual("management.get", {}), getAll: dual("management.getAll", []),
      getSelf: function (cb) {
        var manifest = window.__baccusManifest || {};
        return request("management.getSelf", {}, {
          id: extId, name: manifest.name || "", version: manifest.version || "1.0",
          enabled: true, type: "extension", installType: "normal"
        }, cb);
      },
      setEnabled: dual("management.setEnabled", undefined),
      uninstallSelf: dual("management.uninstallSelf", undefined),
      onInstalled: makeEvent("management.onInstalled"),
      onUninstalled: makeEvent("management.onUninstalled"),
      onEnabled: makeEvent("management.onEnabled"),
      onDisabled: makeEvent("management.onDisabled")
    },
    extension: {
      getURL: function (path) { return api.runtime.getURL(path); },
      getViews: function () { return []; },
      getBackgroundPage: dual("extension.getBackgroundPage", null),
      isAllowedIncognitoAccess: dual("extension.isAllowedIncognitoAccess", false),
      isAllowedFileSchemeAccess: dual("extension.isAllowedFileSchemeAccess", false),
      setUpdateUrlData: function () {},
      lastError: undefined
    },
    privacy: {
      network: {
        networkPredictionEnabled: privacySetting("network.networkPredictionEnabled"),
        webRTCIPHandlingPolicy: privacySetting("network.webRTCIPHandlingPolicy"),
        webRTCMultipleRoutesEnabled: privacySetting("network.webRTCMultipleRoutesEnabled"),
        webRTCNonProxiedUdpEnabled: privacySetting("network.webRTCNonProxiedUdpEnabled")
      },
      services: {
        autofillEnabled: privacySetting("services.autofillEnabled"),
        passwordSavingEnabled: privacySetting("services.passwordSavingEnabled"),
        searchSuggestEnabled: privacySetting("services.searchSuggestEnabled"),
        spellingServiceEnabled: privacySetting("services.spellingServiceEnabled")
      },
      websites: {
        thirdPartyCookiesAllowed: privacySetting("websites.thirdPartyCookiesAllowed"),
        hyperlinkAuditingEnabled: privacySetting("websites.hyperlinkAuditingEnabled"),
        referrersEnabled: privacySetting("websites.referrersEnabled"),
        doNotTrackEnabled: privacySetting("websites.doNotTrackEnabled"),
        protectedContentEnabled: privacySetting("websites.protectedContentEnabled")
      }
    },
    browsingData: {
      remove: dual("browsingData.remove", undefined),
      removeCache: dual("browsingData.removeCache", undefined),
      removeCookies: dual("browsingData.removeCookies", undefined),
      removeHistory: dual("browsingData.removeHistory", undefined),
      removeLocalStorage: dual("browsingData.removeLocalStorage", undefined),
      settings: dual("browsingData.settings", { options: {}, dataToRemove: {} })
    },
    commands: {
      getAll: dual("commands.getAll", []),
      onCommand: makeEvent("commands.onCommand")
    },
    omnibox: {
      setDefaultSuggestion: function (suggestion) {
        post("omnibox.setDefaultSuggestion", suggestion || {});
      },
      onInputStarted: makeEvent("omnibox.onInputStarted"),
      onInputChanged: makeEvent("omnibox.onInputChanged"),
      onInputEntered: makeEvent("omnibox.onInputEntered"),
      onInputCancelled: makeEvent("omnibox.onInputCancelled")
    },
    identity: {
      getRedirectURL: function (path) {
        return "baccus-ext://" + extId + "/" + String(path || "");
      },
      launchWebAuthFlow: dual("identity.launchWebAuthFlow", "")
    },
    topSites: { get: dual("topSites.get", []) },
    sessions: {
      getRecentlyClosed: dual("sessions.getRecentlyClosed", []),
      restore: dual("sessions.restore", {}),
      onChanged: makeEvent("sessions.onChanged")
    },
    search: { query: dual("search.query", undefined) },
    sidebarAction: {
      open: dual("sidebar.open", undefined), close: dual("sidebar.close", undefined),
      toggle: dual("sidebar.toggle", undefined),
      setPanel: dual("sidebar.setPanel", undefined),
      getPanel: dual("sidebar.getPanel", ""),
      setTitle: dual("sidebar.setTitle", undefined),
      getTitle: dual("sidebar.getTitle", ""),
      setIcon: dual("sidebar.setIcon", undefined),
      isOpen: dual("sidebar.isOpen", false)
    },
    theme: {
      getCurrent: dual("theme.getCurrent", {}),
      update: dual("theme.update", undefined),
      reset: dual("theme.reset", undefined),
      onUpdated: makeEvent("theme.onUpdated")
    },
    action: actionApi("action"),
    browserAction: actionApi("browserAction"),
    pageAction: actionApi("pageAction")
  };
  api.menus = api.contextMenus;
  api.browserAction.onClicked = api.action.onClicked;
  window.browser = api;
  window.chrome = api;
  window.safari = {
    extension: {
      baseURI: "baccus-ext://" + extId + "/",
      settings: {}, secureSettings: {}, displayName: "",
      dispatchMessage: function (name, message) {
        post("safari.dispatchMessage", { name: name, message: message });
      }
    },
    self: {
      addEventListener: function (name, fn) {
        makeEvent("safari." + name).addListener(fn);
      },
      removeEventListener: function (name, fn) {
        makeEvent("safari." + name).removeListener(fn);
      },
      tab: { dispatchMessage: function (name, message) {
        post("safari.dispatchMessage", { name: name, message: message });
      } }
    },
    application: {
      addEventListener: function (name, fn) {
        makeEvent("safari." + name).addListener(fn);
      },
      activeBrowserWindow: null
    }
  };
  window.opr = { sidebarAction: api.sidebarAction };
  window.__baccusExtResolve = function (id, value) {
    var resolve = pending[id];
    if (resolve) { delete pending[id]; resolve(value); }
  };
  window.__baccusExtDispatch = dispatch;
  window.__baccusExtMessage = function (message, sender) {
    var response;
    dispatch("runtime.onMessage", [message, sender || { id: extId },
      function (value) { response = value; }]);
    return response;
  };
  window.__baccusExtPortMessage = function (name, message) {
    ports.forEach(function (port) {
      if (!name || port.name === name) {
        dispatch("port." + port.name + ".onMessage", [message, port]);
      }
    });
  };
  window.__baccusSchemeAction = function (url) {
    var m = /^([A-Za-z][A-Za-z0-9+\-]*):/.exec(url || "");
    if (!m) return "search";
    var scheme = m[1].toLowerCase();
    var map = { http: "engine", https: "engine", file: "engine", data: "engine",
      blob: "engine", "view-source": "engine", about: "engine", resource: "engine",
      chrome: "engine", "moz-extension": "engine", jar: "engine",
      javascript: "engine", ftp: "ftp", ftps: "ftp", gopher: "gopher",
      ipfs: "gateway", ipns: "gateway", dweb: "gateway", urn: "notice",
      ws: "notice", wss: "notice", mid: "notice", cid: "notice" };
    return map[scheme] || "external";
  };
  window.__baccusExtPost = post;
})();
