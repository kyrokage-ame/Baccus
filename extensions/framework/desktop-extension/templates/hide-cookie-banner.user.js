// ==UserScript==
// @name        Hide Cookie Banner
// @namespace   app.kyrokage-ame.baccus
// @version     1.0
// @match       *://*/*
// @run-at      document-end
// ==/UserScript==
(function () {
  "use strict";
  var style = document.createElement("style");
  style.textContent = "[id*=cookie i],[class*=cookie i],"
    + "[id*=consent i],[class*=consent i],"
    + "[id*=gdpr i],[class*=gdpr i]{display:none!important}";
  (document.head || document.documentElement).appendChild(style);
})();
