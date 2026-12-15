// ==UserScript==
// @name        Larger Text
// @namespace   app.kyrokage-ame.baccus
// @version     1.0
// @match       *://*/*
// @run-at      document-end
// ==/UserScript==
(function () {
  "use strict";
  var style = document.createElement("style");
  style.textContent = "body{font-size:18px!important;line-height:1.7!important}";
  (document.head || document.documentElement).appendChild(style);
})();
