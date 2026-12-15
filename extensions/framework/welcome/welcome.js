(function () {
  var pages = document.getElementById("pages");
  var dots = document.getElementById("dots").children;
  function current() {
    return Math.max(0, Math.min(3,
      Math.round(pages.scrollLeft / Math.max(1, pages.clientWidth))));
  }
  function sync() {
    var index = current();
    for (var i = 0; i < dots.length; i++) {
      if (i === index) dots[i].setAttribute("aria-current", "true");
      else dots[i].removeAttribute("aria-current");
    }
  }
  pages.addEventListener("scroll", sync, { passive: true });
  for (var i = 0; i < dots.length; i++) {
    (function (index) {
      dots[index].addEventListener("click", function () {
        pages.scrollTo({ left: index * pages.clientWidth, behavior: "smooth" });
      });
    })(i);
  }
  document.getElementById("start").addEventListener("click", function (event) {
    if (location.protocol === "moz-extension:" &&
        typeof browser !== "undefined" && browser.runtime &&
        browser.runtime.sendMessage) {
      event.preventDefault();
      browser.runtime.sendMessage({ type: "baccus-start" });
    }
  });
  sync();
})();
