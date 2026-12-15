// ==UserScript==
// @name        Scroll Top Button
// @namespace   app.kyrokage-ame.baccus
// @version     1.0
// @match       *://*/*
// @run-at      document-end
// ==/UserScript==
(function () {
  "use strict";
  var button = document.createElement("button");
  button.textContent = "\u2191";
  button.style.cssText = "position:fixed;right:16px;bottom:16px;"
    + "width:44px;height:44px;border:0;border-radius:50%;"
    + "background:#0060df;color:#fff;font-size:20px;z-index:2147483647";
  button.addEventListener("click", function () {
    window.scrollTo({ top: 0, behavior: "smooth" });
  });
  document.body.appendChild(button);
})();
