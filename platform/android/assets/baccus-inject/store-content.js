(function () {
  var host = location.hostname;
  var store = null;
  if (host.indexOf("addons.mozilla.org") >= 0) store = "firefox";
  else if (host.indexOf("chromewebstore.google.com") >= 0 || host.indexOf("chrome.google.com") >= 0) store = "chrome";
  else if (host.indexOf("addons.opera.com") >= 0) store = "opera";
  else if (host.indexOf("apps.apple.com") >= 0) store = "safari";
  if (!store) return;

  var desktopUa = {
    chrome: "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0.0.0 Safari/537.36",
    opera: "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0.0.0 Safari/537.36 OPR/124.0.0.0"
  };
  if (desktopUa[store]) {
    try {
      Object.defineProperty(navigator, "userAgent", { get: function () { return desktopUa[store]; } });
    } catch (e) {}
    try {
      Object.defineProperty(navigator, "userAgentData", {
        get: function () {
          return {
            brands: [{ brand: "Chromium", version: "140" }, { brand: "Google Chrome", version: "140" }],
            mobile: false,
            platform: "Windows",
            getHighEntropyValues: function () {
              return Promise.resolve({ platform: "Windows", mobile: false, architecture: "x86", bitness: "64" });
            }
          };
        }
      });
    } catch (e) {}
  }

  function detailPage() {
    var p = location.pathname || "";
    return p.indexOf("/detail/") >= 0 || p.indexOf("/addon/") >= 0 ||
      p.indexOf("/extensions/details/") >= 0 || p.indexOf("/app/") >= 0;
  }

  function extractId() {
    var p = location.pathname || "";
    var m = null;
    if (store === "firefox") m = p.match(/\/addon\/([^/]+)/);
    else if (store === "chrome") m = p.match(/\/detail\/(?:[^/]+\/)?([a-z]{32})/);
    else if (store === "opera") m = p.match(/\/extensions\/details\/([^/]+)/);
    else if (store === "safari") m = p.match(/\/id(\d+)/);
    return m ? m[1] : "";
  }

  function install() {
    var payload = { store: store, url: location.href, id: extractId(), title: document.title || "" };
    try { window.webkit.messageHandlers.baccusStore.postMessage(payload); } catch (e) {}
    try {
      if (window.BaccusStoreBridge) window.BaccusStoreBridge.postMessage(JSON.stringify(payload));
    } catch (e) {}
    try {
      if (typeof browser !== "undefined" && browser.runtime
          && browser.runtime.sendMessage) {
        browser.runtime.sendMessage({ type: "baccus-store", payload: payload });
      }
    } catch (e) {}
  }

  var installText = /add to (firefox|chrome|opera|edge)|追加|インストール|install/i;
  var getText = /^(get|入手|無料)$/i;
  var blockedText = /sign in|log in|ログイン|利用できません|not available|available on|デスクトップ|only on/i;

  function label(el) {
    var text = "";
    try { text = (el.innerText || el.textContent || ""); } catch (e) {}
    var aria = "";
    try { aria = el.getAttribute("aria-label") || ""; } catch (e) {}
    return (text + " " + aria).replace(/\s+/g, " ").trim();
  }

  function collect(rootEl, out, depth) {
    if (!rootEl || depth > 4) return out;
    var nodes = [];
    try { nodes = rootEl.querySelectorAll("button,a,[role=button]"); } catch (e) {}
    for (var i = 0; i < nodes.length; i++) {
      out.push(nodes[i]);
      if (nodes[i].shadowRoot) collect(nodes[i].shadowRoot, out, depth + 1);
    }
    return out;
  }

  function patchElement(el) {
    if (el.getAttribute && el.getAttribute("data-baccus-store")) return true;
    el.textContent = "Baccusに追加";
    try { el.setAttribute("data-baccus-store", store); } catch (e) {}
    try { el.setAttribute("aria-label", "Baccusに追加"); } catch (e) {}
    try { el.removeAttribute("disabled"); } catch (e) {}
    try { el.removeAttribute("aria-disabled"); } catch (e) {}
    el.disabled = false;
    el.addEventListener("click", function (ev) {
      ev.preventDefault();
      ev.stopPropagation();
      install();
    }, true);
    return true;
  }

  function patch() {
    if (!document.body) return;
    var candidates = collect(document, [], 0);
    var found = false;
    var getPatched = false;
    for (var i = 0; i < candidates.length; i++) {
      var el = candidates[i];
      if (el.id === "baccus-add-button") { found = true; continue; }
      var text = label(el);
      if (!text || text.length > 80) continue;
      if (el.getAttribute && el.getAttribute("data-baccus-store")) { found = true; continue; }
      if (installText.test(text)) {
        patchElement(el);
        found = true;
      } else if (getText.test(text) && !getPatched) {
        patchElement(el);
        found = true;
        getPatched = true;
      } else if (detailPage() && blockedText.test(text)) {
        patchElement(el);
        found = true;
      }
    }
    if (!found && detailPage() && !document.getElementById("baccus-add-button")) {
      var button = document.createElement("button");
      button.id = "baccus-add-button";
      button.textContent = "Baccusに追加";
      button.style.cssText = "position:fixed;right:16px;bottom:88px;z-index:2147483647;"
        + "background:#ffffff;color:#15141a;border:1px solid #e0e0e6;border-radius:12px;"
        + "padding:10px 16px;font-size:14px;font-weight:600;box-shadow:0 4px 16px rgba(0,0,0,.12)";
      button.addEventListener("click", function (ev) {
        ev.preventDefault();
        ev.stopPropagation();
        install();
      }, true);
      document.body.appendChild(button);
    }
  }

  document.addEventListener("click", function (ev) {
    var a = ev.target && ev.target.closest ? ev.target.closest("a") : null;
    if (!a || !a.href) return;
    var href = String(a.href).toLowerCase();
    var path = href.split(/[?#]/)[0];
    if (path.endsWith(".xpi") || path.endsWith(".crx")
        || path.endsWith(".baccus-ext")
        || href.indexOf("addons.mozilla.org/firefox/downloads/") >= 0
        || href.indexOf("addons.mozilla.org/android/downloads/") >= 0) {
      ev.preventDefault();
      ev.stopPropagation();
      install();
    }
  }, true);

  var scheduled = false;
  function schedule() {
    if (scheduled) return;
    scheduled = true;
    setTimeout(function () { scheduled = false; patch(); }, 50);
  }

  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", patch);
  else patch();
  try {
    new MutationObserver(schedule).observe(document.documentElement, { childList: true, subtree: true });
  } catch (e) {}
})();
