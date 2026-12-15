// ==UserScript==
// @name        Same Tab Links
// @namespace   app.kyrokage-ame.baccus
// @version     1.0
// @match       *://*/*
// @run-at      document-end
// ==/UserScript==
(function () {
  "use strict";
  document.querySelectorAll("a[target='_blank']").forEach(function (a) {
    a.removeAttribute("target");
  });
})();
