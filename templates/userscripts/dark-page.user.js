// ==UserScript==
// @name        Dark Page
// @namespace   app.kyrokage-ame.baccus
// @version     1.0
// @match       *://*/*
// @run-at      document-end
// ==/UserScript==
(function () {
  "use strict";
  var style = document.createElement("style");
  style.textContent = "html{background:#111!important}"
    + "body{background:#111!important;color:#e8e8e8!important}"
    + "a{color:#7ab8ff!important}"
    + "img,video{filter:brightness(.85)}";
  (document.head || document.documentElement).appendChild(style);
})();
