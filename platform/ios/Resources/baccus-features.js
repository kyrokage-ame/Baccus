(function () {
"use strict";
function cfg(){return window.__baccusFeatureConfig||{};} var C = cfg();
var root = document.documentElement;
function v(k, d) { var c=cfg(); return c[k] === undefined ? d : c[k]; }
function on(k) { var x = cfg()[k]; return x === true || x === 1 || x === "1"; }
function num(k, d) { var x = parseFloat(cfg()[k]); return isNaN(x) ? d : x; }
function str(k, d) { var c=cfg(); return typeof c[k] === "string" ? c[k] : (d || ""); }
function post(kind, data) {
  try {
    if (window.BaccusBridge) window.BaccusBridge.postMessage(
      JSON.stringify({name: "baccus", body: Object.assign({kind: kind}, data || {})}));
  } catch (e) {}
}
window.__baccusPost = post;
var css = [];
function add(s) { if (s) { css.push(s); var st=document.getElementById("baccus-style"); if(st){var t=css.join("\n"); if(st.textContent!==t) st.textContent=t;} } }
var dark = str("darkPage", "オフ");
if (dark === "セピア") add("html{filter:sepia(.65) contrast(.95);background:#f4ecd8}");
if (dark === "ダーク") add("html{filter:invert(1) hue-rotate(180deg);background:#111}img,video,canvas{filter:invert(1) hue-rotate(180deg)}");
if (dark === "色反転") add("html{filter:invert(1);background:#000}img,video,canvas{filter:invert(1)}");
if (dark === "モノクロ") add("html{filter:grayscale(1)}");
if (on("highContrast")) add("body{color:#000!important;background:#fff!important}a{color:#00c!important;text-decoration:underline!important}");
var filters = [];
if (num("exp01", 0)) filters.push("hue-rotate(" + num("exp01", 0) + "deg)");
if (num("exp02", 100) !== 100) filters.push("saturate(" + num("exp02", 100) + "%)");
if (num("exp03", 100) !== 100) filters.push("brightness(" + num("exp03", 100) + "%)");
if (num("exp04", 100) !== 100) filters.push("contrast(" + num("exp04", 100) + "%)");
if (num("exp05", 0)) filters.push("blur(" + num("exp05", 0) + "px)");
if (str("disp16") === "赤緑") filters.push("sepia(.4) hue-rotate(-20deg) saturate(1.4)");
if (str("disp16") === "青黄") filters.push("sepia(.4) hue-rotate(40deg) saturate(1.4)");
if (str("disp16") === "モノクロ") filters.push("grayscale(1)");
if (num("disp06", 6500) !== 6500) {
  var warm = Math.max(-.35, Math.min(.35, (6500 - num("disp06", 6500)) / 6500));
  filters.push("sepia(" + Math.abs(warm) + ")" + (warm < 0 ? " hue-rotate(180deg)" : ""));
}
if (filters.length) add("html{filter:" + filters.join(" ") + "}");
var exp07 = str("exp07");
if (exp07 === "傾斜") add("body{transform:skewX(-4deg)}");
if (exp07 === "90度回転") add("body{transform:rotate(90deg)}");
if (exp07 === "180度回転") add("body{transform:rotate(180deg)}");
if (exp07 === "270度回転") add("body{transform:rotate(270deg)}");
if (exp07 === "ミラー") add("body{transform:scaleX(-1)}");
var exp12 = str("exp12");
if (exp12 === "ドット絵化") add("img,video{image-rendering:pixelated!important}");
if (exp12 === "枠線のみ") add("*{outline:1px solid #f0f!important;background:transparent!important;color:transparent!important}");
if (exp12 === "リンク強調") add("a{outline:2px solid #f60!important;background:#ff0!important}");
if (exp12 === "見出しのみ") add("body *{display:none!important}h1,h2,h3,h4,h5,h6{display:block!important}");
var tz = num("textZoom", 100);
if (tz !== 100) add("body{font-size:" + tz + "%!important}");
if (num("font01", 12) !== 12) add("body,p,li,td,span,a{font-size:max(" + num("font01", 12) + "px,1em)}");
if (num("font03", 160) !== 160) add("body,p,li{line-height:" + (num("font03", 160) / 100) + "!important}");
var f04 = str("font04");
if (f04 === "文字間隔" || f04 === "両方") add("body{letter-spacing:.08em!important}");
if (f04 === "単語間隔" || f04 === "両方") add("body{word-spacing:.25em!important}");
if (on("font06")) add("strong,b{font-weight:900!important}");
var f07 = str("font07");
if (f07 === "下線常時表示" || f07 === "両方") add("a{text-decoration:underline!important}");
if (f07 === "訪問済み色分け" || f07 === "両方") add("a:visited{color:#7b1fa2!important}");
var f09 = str("font09");
if (f09 === "等幅") add("body,body *{font-family:ui-monospace,Menlo,monospace!important}");
if (f09 === "明朝") add("body,body *{font-family:'Hiragino Mincho ProN',serif!important}");
if (f09 === "ゴシック") add("body,body *{font-family:'Hiragino Sans',sans-serif!important}");
if (on("font12")) add("@font-face{font-family:__baccus_none;src:local('Arial')}body,body *{font-family:-apple-system,'Hiragino Sans',sans-serif!important}");
if (on("font13")) add("body{font-variant-emoji:emoji}");
if (on("font14")) add("body{hyphens:auto!important}");
if (on("font15")) add("p{text-align:justify!important}");
if (on("font16")) add("p{margin-bottom:1.2em!important}");
if (on("font17")) add("h1{font-size:2.2em!important}h2{font-size:1.8em!important}");
if (on("font18")) add("pre{white-space:pre-wrap!important}");
if (on("font19")) add("::selection{background:#ffd54f!important;color:#000!important}");
if (on("font20")) add("body{-webkit-font-smoothing:antialiased}");
if (on("lang09")) add("ruby{font-size:120%}");
if (on("lang10")) add("body{writing-mode:vertical-rl!important}");
if (str("lang07") === "右から左") add("body{direction:rtl!important}");
if (str("lang07") === "左から右") add("body{direction:ltr!important}");
var hide = str("hideImages");
if (hide === "画像非表示" || hide === "テキストのみ表示") add("img,picture,video,canvas,svg{display:none!important}");
if (hide === "背景画像非表示" || hide === "テキストのみ表示") add("*{background-image:none!important}");
if (on("dataSaver") || on("liteMode") || on("batterySaver")) add("img{content-visibility:auto}");
var imgF = [];
if (num("img11", 100) !== 100) imgF.push("brightness(" + num("img11", 100) + "%)");
if (num("img12", 100) !== 100) imgF.push("saturate(" + num("img12", 100) + "%)");
if (num("img13", 0)) imgF.push("blur(" + num("img13", 0) + "px)");
if (imgF.length) add("img{filter:" + imgF.join(" ") + "}");
var img06 = str("img06");
if (img06 === "角丸" || img06 === "すべて") add("img{border-radius:14px!important}");
if (img06 === "影" || img06 === "すべて") add("img{box-shadow:0 4px 18px rgba(0,0,0,.3)!important}");
if (img06 === "最大幅制限" || img06 === "すべて") add("img{max-width:100%!important;height:auto!important}");
if (img06 === "遅延表示アニメーション" || img06 === "すべて") add("img{animation:baccusFade .5s ease}@keyframes baccusFade{from{opacity:0}to{opacity:1}}");
if (num("media220", 100) !== 100) add("video{filter:brightness(" + num("media220", 100) + "%)}");
if (num("lang16", 18) !== 18) add("video::cue{font-size:" + num("lang16", 18) + "px!important}");
var sub = str("media207");
if (sub === "白地黒文字") add("video::cue{background:#fff!important;color:#000!important}");
if (sub === "黒地白文字") add("video::cue{background:#000!important;color:#fff!important}");
if (sub === "オフ") add("video::cue{display:none!important}");
var anim01 = str("anim01");
if (anim01 === "全停止") add("*,*::before,*::after{animation:none!important;transition:none!important}");
if (anim01 === "半分の速度") add("*,*::before,*::after{animation-duration:2s!important;transition-duration:.6s!important}");
if (str("anim03") === "滑らかに") add("html{scroll-behavior:smooth!important}");
if (str("anim03") === "即時に") add("html{scroll-behavior:auto!important}");
var anim12 = str("anim12");
if (anim12 === "パララックス無効" || anim12 === "すべて") add("*{background-attachment:scroll!important}");
if (anim12 === "ホバー効果無効" || anim12 === "すべて") add("*:hover{transform:none!important}");
if (anim12 === "点滅停止" || anim12 === "すべて") add("blink,marquee{animation:none!important}");
if (anim12 === "マーキー停止" || anim12 === "すべて") add("marquee{display:none!important}");
if (num("anim19", 250) !== 250) add("*,*::before,*::after{animation-duration:" + num("anim19", 250) + "ms!important;transition-duration:" + num("anim19", 250) + "ms!important}");
var ease = {"ゆっくり": "ease-in-out", "速く": "linear", "跳ねる": "cubic-bezier(.34,1.56,.64,1)"}[str("anim20")];
if (ease) add("*,*::before,*::after{animation-timing-function:" + ease + "!important;transition-timing-function:" + ease + "!important}");
if (on("cookieBannerHide")) add("[id*=cookie i],[class*=cookie i],[id*=consent i],[class*=consent i],[aria-label*=cookie i]{display:none!important}");
if (on("blocklist")) add("ins.adsbygoogle,iframe[src*=doubleclick],iframe[src*=googlesyndication],[id*=taboola],[class*=outbrain]{display:none!important}");
if (on("sec17")) add("meta[http-equiv=x-dns-prefetch-control]{display:none}");
if (on("dev13")) add("style,link[rel=stylesheet]{display:none}");
var dev01 = str("dev01");
if (dev01 === "要素の枠線" || dev01 === "すべて") add("*{outline:1px solid rgba(255,0,255,.6)!important}");
if (dev01 === "画像Alt" || dev01 === "すべて") add("img{outline:2px solid #0a0!important}");
if (dev01 === "リンク先URL常時表示" || dev01 === "すべて") add("a::after{content:' (' attr(href) ')';font-size:11px;color:#888}");
if (str("dev16") && str("dev16") !== "端末幅") add("body{max-width:" + str("dev16") + "!important;margin:0 auto!important;outline:1px dashed #888}");
if (str("readerFont") === "明朝") add("article,main{font-family:'Hiragino Mincho ProN',serif!important}");
if (str("readerFont") === "等幅") add("article,main{font-family:ui-monospace,Menlo,monospace!important}");
if (num("readerLineHeight", 16) !== 16) add("article,main,p{line-height:" + (num("readerLineHeight", 16) / 10) + "!important}");
if (on("largeTouchTarget")) add("a,button,input,select,textarea{min-height:48px!important;min-width:48px!important}");
if (num("indev17", 100) !== 100) add("html{cursor:crosshair}");
var style = document.getElementById("baccus-style");
if (!style) { style = document.createElement("style"); style.id = "baccus-style"; root.appendChild(style); }
var cssText = css.join("\n"); if (style.textContent !== cssText) style.textContent = cssText;
Object.keys(C).forEach(function (k) { var val = String(C[k]); if (root.dataset["baccus_" + k] !== val) root.dataset["baccus_" + k] = val; });
function each(sel, fn) { try { document.querySelectorAll(sel).forEach(fn); } catch (e) {} }
window.__baccusStr=str; window.__baccusEach=each; window.__baccusAdd=add;
function applyMedia() {
  var speed = parseFloat(str("videoSpeed", "1.0")) || 1;
  var start = str("media202");
  var limit = str("mediaAutoplayLimit");
  each("video,audio", function (m) {
    m.playbackRate = speed;
    if (start === "ループ再生" || start === "両方") m.loop = true;
    if (start === "ミュート開始" || start === "両方") m.muted = true;
    if (on("media204") && m.tagName === "VIDEO") { m.style.visibility = "hidden"; m.style.height = "40px"; }
    if (limit === "プリロード停止") m.preload = "none";
    if (limit === "動画プレビュー停止" || limit === "全て") { m.autoplay = false; if (m.paused === false && !m.dataset.baccusUserPlay) m.pause(); }
    if (limit === "音声のみ" && m.tagName === "VIDEO") { m.autoplay = false; m.pause(); }
    if (limit === "Wi-Fi時のみ許可" && navigator.connection && navigator.connection.type === "cellular") { m.autoplay = false; m.pause(); }
    if (on("media213")) m.muted = false;
    if (str("media207") === "自動表示" && m.textTracks) for (var i = 0; i < m.textTracks.length; i++) m.textTracks[i].mode = "showing";
    if (str("media207") === "オフ" && m.textTracks) for (var j = 0; j < m.textTracks.length; j++) m.textTracks[j].mode = "disabled";
    if (!m.dataset.baccusBound) {
      m.dataset.baccusBound = "1";
      m.addEventListener("play", function () {
        m.dataset.baccusUserPlay = "1";
        if (on("media208")) { try { var t = localStorage.getItem("baccus.playpos." + location.href); if (t && Math.abs(m.currentTime - parseFloat(t)) > 3) m.currentTime = parseFloat(t); } catch (e) {} }
        if (on("media219") && m.tagName === "VIDEO" && m.requestFullscreen) m.requestFullscreen().catch(function () {});
        if (on("media215") && navigator.mediaSession) {
          navigator.mediaSession.metadata = new MediaMetadata({title: document.title});
          navigator.mediaSession.setActionHandler("play", function () { m.play(); });
          navigator.mediaSession.setActionHandler("pause", function () { m.pause(); });
        }
      });
      m.addEventListener("timeupdate", function () {
        if (on("media208")) { try { localStorage.setItem("baccus.playpos." + location.href, String(m.currentTime)); } catch (e) {} }
      });
    }
  });
  if (on("media213") && window.AudioContext && !window.__baccusMono) {
    try {
      window.__baccusMono = true;
      each("video,audio", function (m) {
        var ctx = new AudioContext();
        var src = ctx.createMediaElementSource(m);
        var merger = ctx.createChannelMerger(1);
        var gain = ctx.createGain();
        src.connect(merger); merger.connect(gain); gain.connect(ctx.destination);
        var bal = num("media214", 50);
        gain.gain.value = 1;
        m.dataset.baccusBalance = String(bal);
      });
    } catch (e) {}
  }
  if (str("media212") !== "オフ" && str("media212") && window.AudioContext && !window.__baccusEq) {
    try {
      window.__baccusEq = true;
      each("video,audio", function (m) {
        var ctx = new AudioContext();
        var src = ctx.createMediaElementSource(m);
        var mode = str("media212");
        var nodes = [src];
        if (mode === "音量均一化" || mode === "ノイズ抑制" || mode === "すべて")
          nodes.push(ctx.createDynamicsCompressor());
        if (mode === "イコライザ" || mode === "すべて") {
          var filter = ctx.createBiquadFilter();
          filter.type = "peaking"; filter.frequency.value = 1000;
          filter.gain.value = 3;
          nodes.push(filter);
        }
        if (mode === "ノイズ抑制" || mode === "すべて") {
          var hp = ctx.createBiquadFilter();
          hp.type = "highpass"; hp.frequency.value = 80;
          nodes.push(hp);
        }
        if (mode === "空間オーディオ" || mode === "すべて") {
          var panner = ctx.createStereoPanner ? ctx.createStereoPanner() : null;
          if (panner) { panner.pan.value = 0.3; nodes.push(panner); }
        }
        for (var ni = 0; ni + 1 < nodes.length; ni++) nodes[ni].connect(nodes[ni + 1]);
        nodes[nodes.length - 1].connect(ctx.destination);
      });
    } catch (e) {}
  }
}
function applyImages() {
  if (on("net06") || on("dataSaver") || on("liteMode")) each("img", function (i) { i.loading = "lazy"; i.decoding = "async"; });
  if (str("net01") === "プリフェッチ" || str("net01") === "両方") each("a[href]", function (a) {
    if (!a.dataset.baccusPrefetch) { a.dataset.baccusPrefetch = "1"; var l = document.createElement("link"); l.rel = "prefetch"; l.href = a.href; document.head.appendChild(l); }
  });
  if (str("net01") === "プリレンダー" || str("net01") === "両方") each("a[href]", function (a) {
    if (!a.dataset.baccusPrerender) { a.dataset.baccusPrerender = "1"; var l = document.createElement("link"); l.rel = "prerender"; l.href = a.href; document.head.appendChild(l); }
  });
  if (on("anim10")) each("img[src$='.gif'],img[src*='.gif?']", function (i) {
    if (!i.dataset.baccusStill) { i.dataset.baccusStill = "1"; var c = document.createElement("canvas"); c.width = i.naturalWidth || 1; c.height = i.naturalHeight || 1; try { c.getContext("2d").drawImage(i, 0, 0); i.src = c.toDataURL(); } catch (e) {} }
  });
  if (str("img18") === "拡大表示") each("link[rel*=icon]", function (l) { l.sizes = "192x192"; });
}
function applyInputs() {
  var cap = str("input05");
  each("input,textarea", function (i) {
    if (cap === "自動大文字化無効" || cap === "両方無効") i.setAttribute("autocapitalize", "off");
    if (cap === "自動修正無効" || cap === "両方無効") { i.setAttribute("autocorrect", "off"); i.setAttribute("autocomplete", "off"); }
    i.spellcheck = on("input07");
    if (on("input04") && !i.getAttribute("list")) {
      var id = "baccus-suggest";
      if (!document.getElementById(id)) {
        var dl = document.createElement("datalist"); dl.id = id;
        try { (JSON.parse(localStorage.getItem("baccus.inputHistory") || "[]")).forEach(function (t) { var o = document.createElement("option"); o.value = t; dl.appendChild(o); }); } catch (e) {}
        document.body.appendChild(dl);
      }
      i.setAttribute("list", id);
    }
    if (!i.dataset.baccusInputBound) {
      i.dataset.baccusInputBound = "1";
      i.addEventListener("change", function () {
        if (on("indev19") && i.value && i.type !== "password") {
          try {
            var h = JSON.parse(localStorage.getItem("baccus.inputHistory") || "[]");
            h = [i.value].concat(h.filter(function (x) { return x !== i.value; })).slice(0, 50);
            localStorage.setItem("baccus.inputHistory", JSON.stringify(h));
          } catch (e) {}
        }
        if (on("pw01") && i.type === "password" && i.value) {
          var user = "";
          var form = i.form;
          if (form) { var u = form.querySelector("input[type=email],input[name*=user i],input[name*=mail i],input[type=text]"); if (u) user = u.value; }
          post("passwordSave", {host: location.host, user: user, password: i.value, url: location.href});
        }
      });
    }
  });
  if (on("input12")) each("input[type=password]", function (i) { i.type = "text"; i.dataset.baccusPwShown = "1"; });
  if (on("pw03")) each("input[type=password]", function (i) {
    if (!i.dataset.baccusGen) {
      i.dataset.baccusGen = "1";
      var b = document.createElement("button"); b.type = "button"; b.textContent = "生成";
      b.style.cssText = "margin-left:6px;padding:4px 10px;border-radius:8px";
      b.onclick = function () {
        var chars = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789!@#$%";
        var out = ""; var buf = new Uint32Array(16); crypto.getRandomValues(buf);
        for (var n = 0; n < 16; n++) out += chars[buf[n] % chars.length];
        i.type = "text"; i.value = out; i.dispatchEvent(new Event("input", {bubbles: true}));
      };
      i.after(b);
    }
  });
  if (on("pw04")) each("input[type=password]", function (i) {
    if (!i.dataset.baccusStrength) {
      i.dataset.baccusStrength = "1";
      var bar = document.createElement("div");
      bar.style.cssText = "height:6px;border-radius:3px;background:#ddd;margin-top:4px;max-width:220px";
      var fill = document.createElement("div");
      fill.style.cssText = "height:100%;width:0;border-radius:3px;background:#e33";
      bar.appendChild(fill); i.after(bar);
      i.addEventListener("input", function () {
        var s = Math.min(100, i.value.length * 6 + (/[A-Z]/.test(i.value) ? 15 : 0) + (/[0-9]/.test(i.value) ? 15 : 0) + (/[^A-Za-z0-9]/.test(i.value) ? 20 : 0));
        fill.style.width = s + "%"; fill.style.background = s < 40 ? "#e33" : s < 70 ? "#fa0" : "#2b2";
      });
    }
  });
  if (on("pay01") || str("pay01") !== "オフ") {
    try {
      var pay = JSON.parse(localStorage.getItem("baccus.payProfile") || "{}");
      each("input[autocomplete*=cc-],input[name*=card i]", function (i) { if (pay.card && !i.value) i.value = pay.card; });
      each("input[autocomplete*=address],input[name*=address i]", function (i) { if (pay.address && !i.value) i.value = pay.address; });
    } catch (e) {}
  }
  if (on("input08")) {
    try {
      var prof = JSON.parse(localStorage.getItem("baccus.formProfile") || "{}");
      each("input[name],input[id]", function (i) {
        var key = (i.name || i.id).toLowerCase();
        if (!i.value && prof[key]) i.value = prof[key];
        if (!i.dataset.baccusFormBound) { i.dataset.baccusFormBound = "1"; i.addEventListener("change", function () {
          if (i.type !== "password" && i.value) { prof[key] = i.value; try { localStorage.setItem("baccus.formProfile", JSON.stringify(prof)); } catch (e) {} }
        }); }
      });
    } catch (e) {}
  }
}
function applyLinks() {
  var open = str("share202");
  each("a[href]", function (a) {
    if (open === "新規タブ" || open === "背景タブ") a.target = "_blank";
    if (open === "プライベート") a.dataset.baccusPrivate = "1";
    if (str("win17") === "リンクを分割側で開く" || str("win17") === "両方") a.dataset.baccusSplit = "1";
  });
  if (str("sea09") === true || on("sea09")) each("form[action*=search i] a, a[href*=search i]", function (a) { a.target = "_blank"; });
}
function applySecurity() {
  if (on("sec13")) window.open = function () { return null; };
  var warn = str("sec06");
  if (warn !== "オフ" && warn) {
    if ((warn === "安全でないフォーム" || warn === "すべて") && location.protocol === "http:") {
      each("form", function (f) { f.style.outline = "3px solid #e33"; });
    }
    if ((warn === "フィッシング" || warn === "すべて") && /xn--/.test(location.hostname)) post("securityWarn", {message: "国際化ドメインです: " + location.hostname});
  }
  if (on("sec15")) each("a[href]", function (a) {
    if (!/^(https?|#|mailto:|tel:)/.test(a.getAttribute("href") || "")) a.dataset.baccusExtProto = "1";
  });
  var perm = str("sec10");
  if (perm === "通知の自動拒否" || perm === "すべて都度確認") {
    if (window.Notification) Notification.requestPermission = function () { return Promise.resolve("denied"); };
  }
  if (perm === "クリップボード読み取り拒否" || perm === "すべて都度確認") {
    if (navigator.clipboard) navigator.clipboard.readText = function () { return Promise.reject(new Error("denied")); };
  }
  if (perm === "位置情報の都度確認" || perm === "すべて都度確認") {
    if (navigator.geolocation) {
      var orig = navigator.geolocation.getCurrentPosition.bind(navigator.geolocation);
      navigator.geolocation.getCurrentPosition = function (ok, ng, opts) {
        if (confirm("位置情報を許可しますか？")) orig(ok, ng, opts);
        else if (ng) ng({code: 1, message: "denied"});
      };
    }
  }
}
function applyDev() {
  if (on("dev04") && !window.__baccusNetLog) {
    window.__baccusNetLog = [];
    var of = window.fetch;
    if (of) window.fetch = function () {
      var url = String(arguments[0] && arguments[0].url || arguments[0]);
      window.__baccusNetLog.push({url: url, time: Date.now()});
      post("netLog", {url: url});
      return of.apply(this, arguments);
    };
  }
  if (str("dev01") === "要素サイズ" || str("dev01") === "すべて") each("img,video,div,section", function (el) {
    if (el.dataset.baccusSize) return; el.dataset.baccusSize = "1";
    var tag = document.createElement("span");
    tag.textContent = el.offsetWidth + "x" + el.offsetHeight;
    tag.style.cssText = "position:absolute;background:#f0f;color:#fff;font-size:10px;z-index:2147483647";
    el.style.position = el.style.position || "relative";
    el.appendChild(tag);
  });
  if (on("devx09")) {
    var issues = [];
    each("img:not([alt])", function () { issues.push("altなし画像"); });
    each("a:empty", function () { issues.push("空リンク"); });
    each("input:not([aria-label]):not([placeholder])", function () { issues.push("ラベルなし入力"); });
    window.__baccusA11y = issues;
    if (issues.length) post("a11y", {count: issues.length, issues: issues.slice(0, 20)});
  }
  if (str("devx17") === "DOM編集" || str("devx17") === "CSS編集") document.designMode = "on";
}
function applyMisc() {
  if (on("voiceOverLabels")) each("button:not([aria-label]),a:not([aria-label])", function (el) {
    var t = (el.textContent || el.title || "").trim();
    if (t) el.setAttribute("aria-label", t.slice(0, 80));
  });
  if (on("media206")) each("video", function (m) {
    if (!m.dataset.baccusDl && (m.currentSrc || m.src)) {
      m.dataset.baccusDl = "1";
      var b = document.createElement("button"); b.textContent = "動画を保存";
      b.style.cssText = "display:block;margin:6px 0;padding:6px 12px;border-radius:8px";
      b.onclick = function () { post("downloadMedia", {url: m.currentSrc || m.src}); };
      m.after(b);
    }
  });
  if (str("media210") !== "オフ" && str("media210")) each("video", function (m) {
    if (m.dataset.baccusCtl) return; m.dataset.baccusCtl = "1";
    var wrap = document.createElement("div");
    if (str("media210") === "10秒送りボタン" || str("media210") === "すべて") {
      var back = document.createElement("button"); back.textContent = "-10秒";
      back.onclick = function () { m.currentTime -= 10; };
      var fwd = document.createElement("button"); fwd.textContent = "+10秒";
      fwd.onclick = function () { m.currentTime += 10; };
      wrap.append(back, fwd);
    }
    if (str("media210") === "音量スライダー" || str("media210") === "すべて") {
      var vol = document.createElement("input"); vol.type = "range"; vol.min = 0; vol.max = 100; vol.value = m.volume * 100;
      vol.oninput = function () { m.volume = vol.value / 100; };
      wrap.append(vol);
    }
    m.after(wrap);
  });
  if (str("media205") && str("media205") !== "自動") each("video", function (m) {
    m.dataset.baccusQuality = str("media205");
    if (str("media205") === "低") m.style.maxWidth = "480px";
  });
  if (on("game01")) { document.body.style.touchAction = "none"; }
  if (str("game02") !== "オフ" && str("game02")) {
    if (!document.getElementById("baccus-game-hud")) {
      var hud = document.createElement("div"); hud.id = "baccus-game-hud";
      hud.style.cssText = "position:fixed;top:8px;left:8px;z-index:2147483647;background:rgba(0,0,0,.6);color:#0f0;padding:4px 8px;border-radius:8px;font-size:12px";
      document.body.appendChild(hud);
      var frames = 0, last = performance.now();
      (function loop() { frames++; var now = performance.now(); if (now - last >= 1000) { hud.textContent = frames + " fps"; frames = 0; last = now; } requestAnimationFrame(loop); })();
    }
  }
  if (on("game19")) each("video", function (m) { m.style.maxWidth = "640px"; });
  if (str("dev09") !== "オフ" && str("dev09")) {
    if (!document.getElementById("baccus-perf-hud")) {
      var hud2 = document.createElement("div"); hud2.id = "baccus-perf-hud";
      hud2.style.cssText = "position:fixed;bottom:8px;left:8px;z-index:2147483647;background:rgba(0,0,0,.65);color:#fff;padding:4px 8px;border-radius:8px;font-size:11px;max-width:70vw";
      document.body.appendChild(hud2);
      var nav = performance.getEntriesByType("navigation")[0];
      var res = performance.getEntriesByType("resource");
      var bytes = res.reduce(function (s, r) { return s + (r.transferSize || 0); }, 0);
      hud2.textContent = str("dev09") + " 読み込み " + (nav ? Math.round(nav.duration) : 0) + "ms / " + Math.round(bytes / 1024) + "KB / " + res.length + "件";
    }
  }
  if (on("net03") || on("net11")) {
    var res2 = performance.getEntriesByType("resource");
    post("netStats", {count: res2.length, bytes: res2.reduce(function (s, r) { return s + (r.transferSize || 0); }, 0)});
  }
  if (str("pay06") !== "オフ" && str("pay06")) each("[class*=price i],[id*=price i]", function (el) {
    el.style.outline = "2px solid #f90";
    el.title = str("pay06");
  });
  if (on("auto17") && !window.__baccusAutoScroll) {
    window.__baccusAutoScroll = setInterval(function () { window.scrollBy(0, num("auto18", 5)); }, 50);
  }
  if (!on("auto17") && window.__baccusAutoScroll) { clearInterval(window.__baccusAutoScroll); window.__baccusAutoScroll = null; }
  if (str("input01") === "検索欄" || str("input01") === "両方") {
    var s = document.querySelector("input[type=search],input[name=q],input[name*=search i]");
    if (s) s.focus();
  }
  if (str("lang12") && str("lang12") !== "自動") {
    var meta = document.querySelector("meta[charset]") || document.createElement("meta");
    meta.setAttribute("charset", str("lang12")); document.head.appendChild(meta);
  }
  if (on("geo10") && navigator.geolocation) {
    navigator.geolocation.getCurrentPosition = function (ok) { ok({coords: {latitude: 35.6812, longitude: 139.7671, accuracy: 100}, timestamp: Date.now()}); };
  }
  if (str("geo15") && str("geo15") !== "自動") root.lang = {"日本": "ja-JP", "米国": "en-US", "欧州": "en-GB"}[str("geo15")] || root.lang;
  if (on("pwa01")) {
    var link = document.querySelector("link[rel=manifest]");
    post("pwaDetect", {manifest: link ? link.href : "", url: location.href, title: document.title});
  }
}
function applyAll() { applyMedia(); applyImages(); applyInputs(); applyLinks(); applySecurity(); applyDev(); applyMisc(); }
applyAll();
if (!window.__baccusFeatureObserver) {
  var timer = null;
  window.__baccusFeatureObserver = new MutationObserver(function (records) {
    if (timer) return;
    var relevant = false;
    for (var i = 0; i < records.length && !relevant; i++) {
      var nodes = records[i].addedNodes;
      for (var j = 0; j < nodes.length; j++) {
        var n = nodes[j];
        if (n.nodeType === 1 && (n.matches("a,input,textarea,video,audio,img,form,button")
            || n.querySelector("a,input,textarea,video,audio,img,form,button"))) {
          relevant = true; break;
        }
      }
    }
    if (!relevant) return;
    timer = setTimeout(function () { timer = null; applyAll(); }, 800);
  });
  window.__baccusFeatureObserver.observe(document.documentElement, {childList: true, subtree: true});
}
if (!window.__baccusGestureBound) {
  window.__baccusGestureBound = true;
  var lastY = window.scrollY, lastTap = 0, touchStart = null;
  window.addEventListener("scroll", function () {
    var y = window.scrollY;
    if (on("autoHideBars")) post("scrollHide", {hide: y > lastY && y > 80});
    if (str("win17") === "同期スクロール" || str("win17") === "両方") post("syncScroll", {y: y});
    lastY = y;
  }, {passive: true});
  document.addEventListener("touchstart", function (e) {
    touchStart = {x: e.touches[0].clientX, y: e.touches[0].clientY, t: Date.now(), n: e.touches.length};
    if (str("twoFingerNewTab") === "2本指で新規タブ" || str("twoFingerNewTab") === "両方") {
      if (e.touches.length === 2) post("gesture", {action: "newTab"});
    }
    if (str("twoFingerNewTab") === "3本指でタブを閉じる" || str("twoFingerNewTab") === "両方") {
      if (e.touches.length === 3) post("gesture", {action: "closeTab"});
    }
    if (str("pullRefresh") === "3本指下スワイプ" && e.touches.length === 3) touchStart.pull = true;
  }, {passive: true});
  document.addEventListener("touchend", function (e) {
    if (!touchStart) return;
    var t = e.changedTouches[0];
    var dx = t.clientX - touchStart.x, dy = t.clientY - touchStart.y;
    var sens = 120 - num("gestureSensitivity", 50);
    if (touchStart.pull && dy > 80) post("gesture", {action: "reload"});
    if (str("pullRefresh") === "引っ張る" && window.scrollY <= 0 && dy > 110 && Math.abs(dx) < 60) post("gesture", {action: "reload"});
    if (on("swipeUpTabGrid") && dy < -140 && Math.abs(dx) < 60) post("gesture", {action: "tabs"});
    if (Math.abs(dx) > Math.max(60, sens) && Math.abs(dy) < 50 && touchStart.x < num("edgeSwipeWidth", 24) + 30) {
      var act = str("edgeSwipeAction");
      if (act === "戻る／進む") post("gesture", {action: dx > 0 ? "back" : "forward"});
      if (act === "タブ切替") post("gesture", {action: dx > 0 ? "prevTab" : "nextTab"});
      if (act === "サイドバー") post("gesture", {action: "sidebar"});
      if (act === "メニュー") post("gesture", {action: "menu"});
    }
    var now = Date.now();
    if (now - lastTap < num("indev14", 300) && Math.abs(dx) < 10 && Math.abs(dy) < 10) {
      var dt = str("doubleTapZoom");
      if (dt === "最上部へ") window.scrollTo({top: 0, behavior: "smooth"});
      else if (dt === "再読み込み") post("gesture", {action: "reload"});
      else if (dt === "拡大／縮小") post("gesture", {action: "zoomToggle"});
    }
    lastTap = now;
    touchStart = null;
  }, {passive: true});
  document.addEventListener("gesturestart", function (e) {
    var pinch = str("pinchTextZoom");
    if (pinch === "タブ一覧") post("gesture", {action: "tabs"});
    if (pinch === "タブを閉じる") post("gesture", {action: "closeTab"});
    if (pinch === "文字サイズ変更") post("gesture", {action: "zoomIn"});
  });
  var longTimer = null;
  document.addEventListener("touchstart", function (e) {
    if (!on("longPressMenu") && str("img01") === "オフ") return;
    var target = e.target;
    longTimer = setTimeout(function () {
      if (target && target.tagName === "IMG") post("imageMenu", {url: target.currentSrc || target.src, alt: target.alt || ""});
      else if (target && target.closest && target.closest("a")) post("linkMenu", {url: target.closest("a").href, text: target.closest("a").textContent.trim().slice(0, 120)});
    }, num("indev13", 500));
  }, {passive: true});
  document.addEventListener("touchend", function () { if (longTimer) clearTimeout(longTimer); }, {passive: true});
  document.addEventListener("touchmove", function () { if (longTimer) clearTimeout(longTimer); }, {passive: true});
  document.addEventListener("selectionchange", function () {
    if (!on("sea06")) return;
    var text = String(window.getSelection() || "").trim();
    if (text.length > 1 && text.length < 200) post("selectionSearch", {text: text});
  });
  document.addEventListener("keydown", function (e) {
    if (str("input20") === "スラッシュ" && e.key === "/") { e.preventDefault(); post("gesture", {action: "find"}); }
    if (str("input20") === "Fキー" && e.key === "f") post("gesture", {action: "find"});
    if (on("win19") && e.key === "s" && (e.metaKey || e.ctrlKey)) { e.preventDefault(); post("gesture", {action: "split"}); }
    if (on("game18") && e.key === "g" && (e.metaKey || e.ctrlKey)) post("gesture", {action: "game"});
    if (on("shot19") && e.key === "p" && e.shiftKey && (e.metaKey || e.ctrlKey)) post("gesture", {action: "screenshot"});
    if (on("print19") && e.key === "p" && (e.metaKey || e.ctrlKey)) { e.preventDefault(); post("gesture", {action: "print"}); }
    if (on("wsx19") && /^[1-9]$/.test(e.key) && e.altKey) post("gesture", {action: "workspace", index: parseInt(e.key, 10) - 1});
    if (str("input19") === "数字キー" && /^[1-9]$/.test(e.key) && (e.metaKey || e.ctrlKey)) post("gesture", {action: "tabIndex", index: parseInt(e.key, 10) - 1});
    if (str("input19") === "矢印キー" && e.altKey && e.key === "ArrowRight") post("gesture", {action: "nextTab"});
    if (str("input19") === "矢印キー" && e.altKey && e.key === "ArrowLeft") post("gesture", {action: "prevTab"});
  });
  var drawing = null;
  document.addEventListener("touchmove", function (e) {
    if (!on("drawingGestures") && str("mouseGestureAssign") === "オフ") return;
    var t = e.touches[0];
    if (!drawing) drawing = [];
    drawing.push({x: t.clientX, y: t.clientY});
    if (str("mouseGestureAssign") === "軌跡表示") {
      var dot = document.createElement("div");
      dot.style.cssText = "position:fixed;width:6px;height:6px;border-radius:3px;background:#06f;z-index:2147483647;left:" + t.clientX + "px;top:" + t.clientY + "px";
      dot.className = "baccus-trail";
      document.body.appendChild(dot);
      setTimeout(function () { dot.remove(); }, 600);
    }
  }, {passive: true});
  document.addEventListener("touchend", function () {
    if (drawing && drawing.length > 8) {
      var a = drawing[0], b = drawing[drawing.length - 1];
      var dx = b.x - a.x, dy = b.y - a.y;
      if (Math.abs(dx) > 120 && Math.abs(dy) < 60) post("gesture", {action: dx > 0 ? "forward" : "back"});
      else if (dy < -120) post("gesture", {action: "tabs"});
      else if (dy > 120) post("gesture", {action: "reload"});
    }
    drawing = null;
  }, {passive: true});
  if (on("rockerGestures")) {
    var down = {};
    document.addEventListener("mousedown", function (e) { down[e.button] = true; if (down[0] && down[2]) post("gesture", {action: "back"}); if (down[2] && down[0]) post("gesture", {action: "forward"}); });
    document.addEventListener("mouseup", function (e) { down[e.button] = false; });
  }
  window.addEventListener("wheel", function (e) {
    if (str("tabBarSwipe") === "ホイール" && e.ctrlKey) post("gesture", {action: e.deltaY > 0 ? "nextTab" : "prevTab"});
    if (str("indev12") === "逆向き") { e.preventDefault(); window.scrollBy(0, -e.deltaY * num("indev11", 50) / 50); }
  }, {passive: false});
  if (on("auto16")) post("dupCheck", {url: location.href, title: document.title});
  if (on("off12")) post("offlineAutoSave", {url: location.href, title: document.title, html: document.documentElement.outerHTML.slice(0, 1500000)});
  if (str("lang05") === "自動翻訳" || str("lang05") === "確認して翻訳" || str("lang05") === "言語検出のみ") {
    var lang = (document.documentElement.lang || "").toLowerCase();
    if (lang && !lang.startsWith("ja")) post("autoTranslate", {lang: lang, mode: str("lang05")});
  }
  if (str("translatePage") === "翻訳バー") {
    if (!document.getElementById("baccus-translate-bar")) {
      var bar = document.createElement("div"); bar.id = "baccus-translate-bar";
      bar.style.cssText = "position:fixed;top:0;left:0;right:0;z-index:2147483647;background:#fff;border-bottom:1px solid #ddd;padding:8px 12px;font-size:14px;display:flex;justify-content:space-between";
      bar.innerHTML = "<span>このページを翻訳</span>";
      var btn = document.createElement("button"); btn.textContent = "翻訳";
      btn.onclick = function () { post("translate", {}); };
      bar.appendChild(btn);
      document.body.appendChild(bar);
    }
  }
}
if (on("gestureConflictGuard")) add("input,textarea,select,[contenteditable]{touch-action:auto}");
if (on("sea08")) {
  var host = location.hostname.replace(/^www\./, "");
  var btn = document.createElement("button");
  btn.textContent = host + "内検索";
  btn.style.cssText = "position:fixed;right:10px;bottom:76px;z-index:2147483647;padding:8px 12px;border-radius:999px;border:1px solid #ddd;background:#fff";
  btn.onclick = function () {
    var q = prompt(host + "内を検索");
    if (q) location.href = "https://duckduckgo.com/?q=" + encodeURIComponent("site:" + host + " " + q);
  };
  document.body.appendChild(btn);
}
if (str("sea11") !== "オフ" && str("sea11")) {
  var q = new URLSearchParams(location.search).get("q") || "";
  if (q) {
    var walker = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
    var nodes = [];
    while (walker.nextNode()) if (walker.currentNode.textContent.includes(q)) nodes.push(walker.currentNode);
    nodes.slice(0, 100).forEach(function (node) {
      var mark = document.createElement("mark");
      mark.textContent = q;
      var after = node.splitText(node.textContent.indexOf(q));
      after.textContent = after.textContent.slice(q.length);
      node.parentNode.insertBefore(mark, after);
    });
    if (str("sea11") === "件数表示" || str("sea11") === "すべて") post("netStats", {url: "find:" + nodes.length});
  }
}
if (on("lang20")) {
  var composing = false;
  document.addEventListener("compositionstart", function () { composing = true; });
  document.addEventListener("compositionend", function () { composing = false; });
  document.addEventListener("keydown", function (e) {
    if (composing && e.key === "Enter") e.preventDefault();
  }, true);
}
if (on("aix06") || on("trx05")) {
  var tbtn = document.createElement("button");
  tbtn.textContent = on("trx05") ? "音声翻訳" : "AI翻訳";
  tbtn.style.cssText = "position:fixed;left:10px;bottom:76px;z-index:2147483647;padding:8px 12px;border-radius:999px;border:1px solid #ddd;background:#fff";
  tbtn.onclick = function () { post("translate", {}); };
  document.body.appendChild(tbtn);
}
if (on("trx12")) {
  try {
    var glossary = JSON.parse(localStorage.getItem("baccus.glossary") || "{}");
    Object.keys(glossary).forEach(function (from) {
      document.body.innerHTML = document.body.innerHTML.split(from).join(glossary[from]);
    });
  } catch (e) {}
}
if (str("blurTheme") === "ブラー" || str("blurTheme") === "ブラー＋ネオン") add("body{backdrop-filter:blur(2px)}");
if (str("blurTheme") === "ネオン" || str("blurTheme") === "ブラー＋ネオン") add("a{color:#0ff!important;text-shadow:0 0 8px #0ff}button{box-shadow:0 0 10px #f0f}");
if (str("anim05") === "フェードイン" || str("anim05") === "すべて") add("body{animation:baccusFade .35s ease}");
if (str("anim05") === "スライドイン" || str("anim05") === "すべて") add("@keyframes baccusSlide{from{transform:translateY(12px);opacity:0}to{transform:none;opacity:1}}body{animation:baccusSlide .35s ease}");
if (str("anim05") === "ズームイン" || str("anim05") === "すべて") add("@keyframes baccusZoom{from{transform:scale(.97);opacity:0}to{transform:none;opacity:1}}body{animation:baccusZoom .35s ease}");
if (str("anim08") === "スピナー" || str("anim08") === "両方") {
  var spin = document.createElement("div");
  spin.textContent = "◌";
  spin.style.cssText = "position:fixed;top:10px;right:10px;z-index:2147483647;font-size:22px;animation:baccusSpin 1s linear infinite";
  var st2 = document.createElement("style");
  st2.textContent = "@keyframes baccusSpin{to{transform:rotate(360deg)}}";
  document.head.appendChild(st2);
  document.body.appendChild(spin);
  window.addEventListener("load", function () { spin.remove(); });
}
if (on("backgroundAudio")) {
  document.addEventListener("visibilitychange", function () {
    if (document.hidden) each("audio,video", function (m) { if (!m.paused) m.play().catch(function () {}); });
  });
}
if (str("media216") !== "オフ" && str("media216")) each("video,audio", function (m) {
  if (m.dataset.baccusMuteBtn) return;
  m.dataset.baccusMuteBtn = "1";
  var b = document.createElement("button");
  b.textContent = "ミュート切替";
  b.onclick = function () { m.muted = !m.muted; };
  m.after(b);
});
if (on("audio11")) {
  var abtn = document.createElement("button");
  abtn.textContent = "音声コマンド";
  abtn.style.cssText = "position:fixed;right:10px;bottom:124px;z-index:2147483647;padding:8px 12px;border-radius:999px;border:1px solid #ddd;background:#fff";
  abtn.onclick = function () { post("gesture", {action: "find"}); };
  document.body.appendChild(abtn);
}
if (str("tts08") === "ハイライト" || str("tts08") === "両方") add("p:first-of-type{background:#fff59d}");
if (str("tts08") === "自動スクロール" || str("tts08") === "両方") window.scrollBy({top: 200, behavior: "smooth"});
if (on("tts16")) post("netStats", {url: "tts-background"});
if (str("img14") !== "元の形式" && str("img14")) each("img", function (i) { i.dataset.baccusSaveFormat = str("img14"); });
if (str("net08") === "スクリプト遅延実行" || str("net08") === "両方") each("script[src]", function (sc) { sc.defer = true; });
if (str("net08") === "フォント先読み停止" || str("net08") === "両方") each("link[rel=preload][as=font]", function (l) { l.remove(); });
if (on("net15")) window.addEventListener("error", function (e) {
  if (e.target && e.target.tagName === "IMG" && !e.target.dataset.baccusRetried) {
    e.target.dataset.baccusRetried = "1";
    setTimeout(function () { e.target.src = e.target.src; }, 1500);
  }
}, true);
if (str("input13") !== "オフ" && str("input13")) each("input,textarea", function (i) {
  if (i.dataset.baccusEditBtn) return;
  i.dataset.baccusEditBtn = "1";
  var b = document.createElement("button");
  b.type = "button";
  b.textContent = str("input13") === "すべて" ? "貼り付け" : str("input13");
  b.onclick = function () {
    if (str("input13") === "コピー") navigator.clipboard.writeText(i.value);
    else if (str("input13") === "全選択") i.select();
    else if (str("input13") === "元に戻す") document.execCommand("undo");
    else navigator.clipboard.readText().then(function (t) { i.value += t; });
  };
  i.after(b);
});
if (str("indev04") !== "オフ" && str("indev04")) root.dataset.baccusInputDevice = str("indev04");
if (str("devx11") === "デバイス") add("body{max-width:390px;margin:0 auto!important;outline:1px dashed #888}");
if (str("devx11") === "センサー") window.addEventListener("deviceorientation", function () {});
if (str("devx11") === "位置") post("netStats", {url: "emulate-location"});
if (on("devx14")) each("video,audio,img", function (m) { m.preload = "none"; if (m.tagName === "IMG") m.loading = "lazy"; });
if (num("cam15", 100) !== 100) add("video{transform:scale(" + (num("cam15", 100) / 100) + ")}");
if (str("geo11") !== "オフ" && str("geo11")) root.dataset.baccusGeoLink = str("geo11");
if (on("disp08")) add("img,video{filter:contrast(1.15) saturate(1.2)}");
if (on("pay03")) each("form", function (f) {
  if (!f.dataset.baccusPayConfirm) {
    f.dataset.baccusPayConfirm = "1";
    f.addEventListener("submit", function (e) {
      if (/pay|checkout|order|購入|決済/i.test(f.action + f.textContent) && !confirm("決済・購入を続けますか？")) e.preventDefault();
    });
  }
});
if (on("pay18")) post("netStats", {url: "pay-excluded:" + location.host});
if (on("game15")) {
  var chat = document.createElement("div");
  chat.textContent = "ゲームチャット";
  chat.style.cssText = "position:fixed;left:10px;bottom:76px;z-index:2147483647;background:rgba(0,0,0,.65);color:#fff;padding:8px 12px;border-radius:12px";
  document.body.appendChild(chat);
}
if (on("pwa10") && navigator.storage && navigator.storage.estimate) {
  navigator.storage.estimate().then(function (est) {
    post("netStats", {url: "pwa-storage", bytes: est.usage || 0, count: est.quota || 0});
  });
}
if (str("print02") || str("print18")) {
  var printCss = document.createElement("style");
  printCss.textContent = "@media print{body{" + (str("print02") === "白黒" ? "filter:grayscale(1);" : "") + (str("print02") === "背景" ? "-webkit-print-color-adjust:exact;" : "") + "}img{" + (str("print18") === "高品質" ? "image-rendering:high-quality;-webkit-print-color-adjust:exact" : str("print18") === "高速" ? "image-rendering:pixelated" : "image-rendering:auto") + "} @page{size:" + (str("print02") === "用紙サイズ" ? "A4" : "auto") + " " + (str("print02") === "向き" ? "landscape" : "portrait") + "}}";
  document.head.appendChild(printCss);
}
if (str("print11")) root.dataset.baccusPdfMode = str("print11");
window.__baccusPwaInfo = function () {
  var link = document.querySelector("link[rel=manifest]");
  var meta = function (name) { var m = document.querySelector("meta[name='" + name + "']"); return m ? m.content : ""; };
  var icon = document.querySelector("link[rel=apple-touch-icon],link[rel=icon]");
  return JSON.stringify({
    manifest: link ? link.href : "",
    title: document.title,
    url: location.href,
    themeColor: meta("theme-color"),
    appleCapable: meta("apple-mobile-web-app-capable"),
    appleTitle: meta("apple-mobile-web-app-title"),
    icon: icon ? icon.href : "",
    displayMode: window.matchMedia("(display-mode: standalone)").matches ? "standalone" : "browser",
    serviceWorker: !!(navigator.serviceWorker && navigator.serviceWorker.controller),
    serviceWorkerSupported: !!navigator.serviceWorker
  });
};
window.__baccusPageText = function () {
  var sel = String(window.getSelection() || "").trim();
  var main = document.querySelector("article,main") || document.body;
  return JSON.stringify({title: document.title, url: location.href, selection: sel, text: (main ? main.innerText : "").slice(0, 120000)});
};
})();

if(!window.__baccusClickBound){window.__baccusClickBound=1;document.addEventListener("click", function (e) {
  var a = e.target.closest ? e.target.closest("a[href]") : null;
  if (a) {
    if (a.dataset.baccusSplit === "1") { e.preventDefault(); window.__baccusPost("splitOpen", {url: a.href}); return; }
    if (a.dataset.baccusPrivate === "1") { e.preventDefault(); window.__baccusPost("privateOpen", {url: a.href}); return; }
    if (a.dataset.baccusExtProto === "1") { e.preventDefault(); window.__baccusPost("extProto", {url: a.href}); return; }
  }
  var img = e.target.closest ? e.target.closest("img") : null;
  if (img && img.dataset.baccusSaveFormat && e.altKey) { window.__baccusPost("saveImage", {url: img.currentSrc || img.src, format: img.dataset.baccusSaveFormat}); }
}, true);
(function () {
  var q = window.__baccusStr("media205");
  if (q && q !== "自動") window.__baccusEach("video", function (m) {
    var w = q === "低" ? 640 : q === "中" ? 854 : 1280;
    m.style.maxWidth = w + "px";
    try {
      var srcs = m.querySelectorAll("source");
      srcs.forEach(function (src) {
        var label = (src.getAttribute("label") || src.dataset.quality || "");
        if (label && ((q === "低" && /360|480/.test(label)) || (q === "中" && /720/.test(label)) || (q === "高" && /1080|1440|2160/.test(label)))) { m.src = src.src; m.load(); }
      });
    } catch (err) {}
  });
  var dev = window.__baccusStr("indev04");
  if (dev && dev !== "オフ") {
    if (dev === "ペン" || dev === "すべて") document.documentElement.style.touchAction = "manipulation";
    if (dev === "視線" || dev === "すべて") window.__baccusAdd("a,button{outline:2px solid rgba(0,122,255,.35);outline-offset:2px}");
    if (dev === "スイッチ" || dev === "すべて") window.__baccusAdd(":focus{outline:3px solid #007aff!important;outline-offset:3px}");
    if (dev === "ゲームパッド" || dev === "すべて") window.addEventListener("gamepadconnected", function () { window.__baccusPost("netStats", {url: "gamepad"}); });
  }
  var geo = window.__baccusStr("geo11");
  if (geo && geo !== "オフ" && navigator.geolocation) {
    navigator.geolocation.getCurrentPosition(function (pos) {
      var tz = Intl.DateTimeFormat().resolvedOptions().timeZone;
      var lang = navigator.language;
      window.__baccusPost("geoLink", {lat: pos.coords.latitude, lon: pos.coords.longitude, tz: tz, lang: lang, mode: geo});
    }, function () {}, {timeout: 5000});
  }
  var pdf = window.__baccusStr("print11");
  if (pdf && /pdf/i.test(location.href)) {
    if (pdf === "注釈") window.__baccusAdd("body{outline:2px solid #ffd60a}");
    if (pdf === "検索") window.__baccusPost("pdfMode", {mode: "search"});
    if (pdf === "共有") window.__baccusPost("pdfMode", {mode: "share"});
    if (pdf === "編集") window.__baccusPost("pdfMode", {mode: "edit"});
  }
})();
}
