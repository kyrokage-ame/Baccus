(function () {
  var port = browser.runtime.connectNative("baccus");
  window.BaccusStoreBridge = {
    postMessage: function (json) {
      try { port.postMessage({ type: "store", json: String(json || "") }); } catch (e) {}
    }
  };
  function inject(code) {
    var script = document.createElement("script");
    script.textContent = code;
    (document.documentElement || document.head || document.body).appendChild(script);
    script.remove();
  }
  port.onMessage.addListener(function (message) {
    if (!message || message.type !== "inject" || !message.scripts) return;
    message.scripts.forEach(function (code) {
      try { inject(code); } catch (e) {}
    });
  });
  window.addEventListener("message", function (event) {
    if (event.source !== window || !event.data || !event.data.__baccusBridge) return;
    try {
      port.postMessage({ type: event.data.kind, json: String(event.data.json || "") });
    } catch (e) {}
  });
  port.postMessage({ type: "ready", url: location.href });
})();
