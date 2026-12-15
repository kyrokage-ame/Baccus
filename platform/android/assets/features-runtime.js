"use strict";
(function () {
  if (window.__baccusRuntime) {
    window.__baccusRuntime.apply();
    return;
  }
  const DEFAULTS = {"bottomTabBar":true,"addressBarPosition":"下","toolbarHeight":64.0,"buttonSize":56.0,"autoHideBars":false,"fullscreen":false,"safeAreaPadding":0.0,"tabListBar":true,"tabGroups":"グループ","pinnedTabs":true,"tabSearch":true,"swipeCloseTab":true,"undoCloseTab":true,"duplicateTab":true,"tabFreezeMinutes":5.0,"tabLimit":20.0,"privateTabColor":true,"containerTabs":false,"tabCountBadge":true,"tabBarSwipe":"タブバー横スワイプ","pullRefresh":"引っ張る","drawingGestures":false,"twoFingerNewTab":"オフ","longPressMenu":true,"pinchTextZoom":"オフ","edgeSwipeWidth":24.0,"edgeSwipeAction":"戻る／進む","swipeUpTabGrid":false,"doubleTapZoom":"拡大／縮小","mouseGestureAssign":"オフ","rockerGestures":false,"gestureSensitivity":50.0,"gestureVibration":false,"gestureConflictGuard":true,"shakeAction":"戻す","readerButton":true,"readerFont":"システム","readerLineHeight":16.0,"darkPage":"オフ","textZoom":100.0,"hideImages":"オフ","desktopSite":false,"trackerBlock":"標準","blocklist":true,"cookieBannerHide":true,"userAgent":"標準","appSwitcherBlur":false,"fingerprintReduction":false,"sec01":"オフ","sec05":false,"sec06":"オフ","sec10":"オフ","sec13":false,"sec15":false,"sec16":false,"sec17":false,"pw01":false,"pw02":false,"pw03":false,"pw04":false,"pw05":false,"pw12":false,"pw13":5.0,"pw16":false,"pw17":false,"pw18":false,"pw19":false,"bookmarkBar":false,"bookmarkFolders":"両方","historySearch":true,"readingList":true,"speedDial":"スピードダイヤル","startWallpaper":"グラデーション","start201":4.0,"start202":96.0,"start203":8.0,"start204":"オフ","start211":0.0,"start212":20.0,"start214":"手動編集","start216":false,"start220":false,"searchEngine":"DuckDuckGo","pasteAndGo":true,"domainHighlight":true,"sea01":"なし","sea06":false,"sea08":false,"sea09":false,"sea11":"オフ","translatePage":"翻訳ボタン","lang03":"日本語","lang05":"オフ","lang07":"自動","lang09":false,"lang10":false,"lang12":"自動","lang18":"オフ","lang19":"日本語優先","lang20":false,"aix06":false,"trx05":false,"trx11":false,"trx12":false,"trx18":"標準","font01":12.0,"font03":160.0,"font04":"オフ","font06":false,"font07":"オフ","font09":"オフ","font12":false,"font13":false,"font14":false,"font15":false,"font16":false,"font17":false,"font18":false,"font19":false,"font20":false,"blurTheme":"ブラー＋ネオン","accentColor":"オレンジ","cornerRadius":16.0,"borderWidth":2.0,"shadowStrength":5.0,"iconStyle":"記号","uiFontSize":17.0,"haptics":"中","anim01":"通常","anim03":"標準","anim05":"オフ","anim08":"オフ","anim10":false,"anim12":"オフ","anim19":250.0,"anim20":"標準","exp01":0.0,"exp02":100.0,"exp03":100.0,"exp04":100.0,"exp05":0.0,"exp07":"オフ","exp12":"オフ","panel01":false,"panel02":"左","panel03":72.0,"panel04":"ブックマーク","panel12":40.0,"panel14":false,"panel19":"オフ","side01":"オフ","side04":false,"side18":100.0,"sidebarEdgeHandle":"両方","sidebarDragResize":true,"sidebarOverlayMode":"自動","sidebarLabelShow":"アイコンのみ","sidebarReorder":true,"sidebarHoverDelay":300.0,"sidebarGestureAssign":"開閉","sidebarPerSitePanel":false,"sidebarPanelZoom":100.0,"sidebarPanelDesktopUa":false,"win01":"オフ","win02":50.0,"win04":false,"win11":false,"win12":"オフ","win15":"オフ","win17":"オフ","win19":false,"win20":false,"workspaces":false,"wsx01":"オフ","wsx03":false,"wsx08":false,"wsx09":false,"wsx10":"オフ","wsx14":false,"wsx15":false,"wsx16":false,"wsx19":false,"videoSpeed":"1.0","backgroundAudio":false,"mediaAutoplayLimit":"全て","lang16":18.0,"media202":"オフ","media204":false,"media205":"自動","media206":false,"media207":"標準","media208":false,"media210":"オフ","media212":"オフ","media213":false,"media214":50.0,"media215":false,"media216":"オフ","media219":false,"media220":100.0,"audio11":false,"lang14":"日本語","tts01":"ページ全体","tts03":100.0,"tts04":"標準","tts08":"オフ","tts11":100.0,"tts12":100.0,"tts13":"オフ","tts15":0.0,"tts16":false,"tts17":false,"tts18":"段落","img01":"オフ","img06":"オフ","img11":100.0,"img12":100.0,"img13":0.0,"img14":"元の形式","img18":"オフ","share202":"標準","share205":"URL","share207":"オフ","share219":"毎回確認","sharex12":false,"sharex14":false,"file02":false,"file03":"名前","file09":"両方","file11":false,"file13":"オフ","file15":false,"file17":false,"file18":"オフ","clearOnExit":false,"data208":"オフ","sync01":"オフ","sync05":"オフ","sync10":7.0,"sync11":24.0,"sync12":"オフ","sync17":"オフ","net01":"オフ","net03":false,"net04":"標準","net06":false,"net08":"オフ","net11":false,"net15":false,"net16":30.0,"net19":"常時","net20":"常時","offlineSave":"ページ","off09":false,"off12":false,"off15":false,"off17":false,"auto01":"前回タブ復元","auto04":0.0,"auto05":false,"auto06":false,"auto07":false,"auto08":90.0,"auto09":"オフ","auto11":"オフ","auto13":false,"auto14":false,"auto15":0.0,"auto16":false,"auto17":false,"auto18":5.0,"macro06":"オフ","macro10":"フォーム入力","macro17":"オフ","input01":"オフ","input03":false,"input04":false,"input05":"標準","input07":false,"input08":false,"input12":false,"input13":"オフ","input19":"標準","input20":"標準","indev04":"オフ","indev11":50.0,"indev12":"標準","indev13":500.0,"indev14":300.0,"indev17":100.0,"indev19":false,"notify01":"オフ","notify07":false,"notify08":"オフ","notify10":5.0,"notify18":"バナー","notify19":"オフ","notx06":"オフ","notx13":"オフ","notx15":"オフ","userscripts":false,"dev01":"オフ","dev04":false,"dev09":"オフ","dev12":false,"dev13":false,"dev16":"端末幅","devx09":false,"devx11":"オフ","devx14":false,"devx17":"オフ","aix01":"ページ","aix04":"文章校正","aix07":"コード","aix11":"タブ整理","aix17":"要点抽出","img16":"PNG","shot01":"画面","shot05":false,"shot12":"編集","shot16":false,"shot19":false,"cam01":"QR","cam09":"オフ","cam13":"オフ","cam15":100.0,"geo01":false,"geo03":"位置検索","geo08":false,"geo09":false,"geo10":false,"geo11":"オフ","geo15":"自動","geo16":"標準","disp01":"オフ","disp04":"自動","disp05":60.0,"disp06":6500.0,"disp07":"オフ","disp08":false,"disp16":"オフ","pay01":"オフ","pay03":false,"pay06":"オフ","pay09":"オフ","pay11":"オフ","pay15":false,"pay16":false,"pay17":false,"pay18":false,"game01":false,"game02":"オフ","game15":false,"game18":false,"game19":false,"wid01":"検索","extx01":"メール","extx09":"プリンター","pwa01":false,"pwa05":false,"pwa06":false,"pwa08":false,"pwa09":false,"pwa10":false,"pwa12":"オフ","pwa15":"自動","print02":"印刷範囲","print11":"編集","print16":false,"print18":"標準","print19":false,"liteMode":false,"dataSaver":false,"memoryMeter":false,"batterySaver":false,"highContrast":false,"voiceOverLabels":true,"largeTouchTarget":false,"handedness":"右利き"};
  let values = Object.assign({}, DEFAULTS, window.__baccusFeatures || {});
  const isExt = typeof browser !== "undefined" && browser.storage
    && browser.runtime && browser.runtime.id;
  const bridgeWaiters = new Map();
  let bridgeSeq = 0;
  const store = {
    get(key, fallback) {
      try {
        const raw = localStorage.getItem("baccus." + key);
        return raw == null ? fallback : JSON.parse(raw);
      } catch (e) { return fallback; }
    },
    set(key, value) {
      try { localStorage.setItem("baccus." + key, JSON.stringify(value)); }
      catch (e) {}
    }
  };
  function v(key) { return values[key]; }
  function on(key) {
    const x = values[key];
    return x === true || (typeof x === "string" && x !== "オフ" && x !== "")
      || (typeof x === "number" && x !== 0);
  }
  function num(key, fallback) {
    const x = Number(values[key]);
    return Number.isFinite(x) ? x : fallback;
  }
  function esc(s) {
    return String(s == null ? "" : s).replace(/[&<>"']/g, (c) => ({
      "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;"
    }[c]));
  }
  function bridge(kind, data) {
    const json = typeof data === "string" ? data : JSON.stringify(data || {});
    if (isExt) {
      try {
        return browser.runtime.sendMessage(
          { type: "baccus-feature", kind, json }).catch(() => null);
      } catch (e) { return Promise.resolve(null); }
    }
    try {
      window.postMessage({ __baccusBridge: 1, kind, json }, "*");
    } catch (e) {}
    return Promise.resolve(null);
  }
  function bridgeAsk(kind, data) {
    if (isExt) return bridge(kind, data);
    const id = "b" + (++bridgeSeq);
    return new Promise((resolve) => {
      bridgeWaiters.set(id, resolve);
      bridge(kind, Object.assign({}, data || {}, { _id: id }));
      setTimeout(() => {
        if (bridgeWaiters.delete(id)) resolve(null);
      }, 15000);
    });
  }
  window.__baccusBridgeReply = function (id, data) {
    const resolve = bridgeWaiters.get(id);
    if (resolve) {
      bridgeWaiters.delete(id);
      resolve(data);
    }
  };
  function toast(message) {
    let box = document.getElementById("baccus-toast");
    if (!box) {
      box = document.createElement("div");
      box.id = "baccus-toast";
      box.style.cssText = "position:fixed;left:50%;bottom:84px;"
        + "transform:translateX(-50%);z-index:2147483647;background:#fff;"
        + "color:#15141a;border:1px solid #d8d8de;border-radius:12px;"
        + "padding:9px 14px;font:13px -apple-system,sans-serif;"
        + "box-shadow:0 6px 24px rgba(0,0,0,.16);max-width:86vw";
      (document.body || document.documentElement).appendChild(box);
    }
    box.textContent = message;
    box.style.display = "block";
    clearTimeout(box.__t);
    box.__t = setTimeout(() => { box.style.display = "none"; }, 3600);
  }
  function panel(title) {
    closePanel();
    const wrap = document.createElement("div");
    wrap.id = "baccus-panel";
    const left = String(v("handedness") || "").includes("左");
    wrap.style.cssText = "position:fixed;top:0;" + (left ? "left:0;" : "right:0;")
      + "height:100%;width:min(340px,88vw);z-index:2147483646;"
      + "background:#f2f2f7;color:#15141a;overflow-y:auto;"
      + "font:" + Math.max(12, num("uiFontSize", 17) - 3)
      + "px -apple-system,'Hiragino Sans',sans-serif;"
      + "box-shadow:0 0 28px rgba(0,0,0,.22);padding:14px 12px 28px;"
      + "box-sizing:border-box";
    const head = document.createElement("div");
    head.style.cssText = "display:flex;align-items:center;gap:8px;"
      + "padding:2px 4px 10px";
    const name = document.createElement("div");
    name.textContent = title;
    name.style.cssText = "flex:1;font-size:16px;font-weight:600;"
      + "overflow:hidden;text-overflow:ellipsis;white-space:nowrap";
    const close = document.createElement("button");
    close.textContent = "×";
    close.setAttribute("aria-label", "閉じる");
    close.style.cssText = "border:0;background:#e9e9ee;border-radius:999px;"
      + "width:30px;height:30px;font-size:17px;cursor:pointer";
    close.addEventListener("click", closePanel);
    head.append(name, close);
    const card = document.createElement("div");
    card.style.cssText = "background:#fff;border-radius:"
      + Math.max(8, num("cornerRadius", 16)) + "px;padding:6px 12px";
    wrap.append(head, card);
    (document.body || document.documentElement).appendChild(wrap);
    return { wrap, card };
  }
  function closePanel() {
    const old = document.getElementById("baccus-panel");
    if (old) old.remove();
  }
  function row(card, label, sub, click) {
    const item = document.createElement(click ? "button" : "div");
    item.style.cssText = "display:block;width:100%;text-align:left;"
      + "border:0;border-top:1px solid #f0f0f4;background:transparent;"
      + "padding:9px 2px;color:#15141a;font:inherit;box-sizing:border-box;"
      + (click ? "cursor:pointer" : "");
    if (!card.children.length) item.style.borderTop = "0";
    const main = document.createElement("div");
    main.textContent = label;
    main.style.cssText = "overflow:hidden;text-overflow:ellipsis";
    item.appendChild(main);
    if (sub) {
      const small = document.createElement("div");
      small.textContent = sub;
      small.style.cssText = "color:#6e6e73;font-size:12px;margin-top:2px;"
        + "word-break:break-all";
      item.appendChild(small);
    }
    if (click) item.addEventListener("click", click);
    card.appendChild(item);
    return item;
  }
  function textPanel(title, text, actions) {
    const p = panel(title);
    const body = document.createElement("div");
    body.textContent = text;
    body.style.cssText = "white-space:pre-wrap;word-break:break-word;"
      + "line-height:1.55;padding:8px 2px;max-height:62vh;overflow-y:auto";
    p.card.appendChild(body);
    for (const action of actions || []) {
      row(p.card, action[0], null, action[1]);
    }
    return p;
  }
  function ask(title, initial, type) {
    return new Promise((resolve) => {
      const p = panel(title);
      const input = document.createElement(
        type === "area" ? "textarea" : "input");
      if (type && type !== "area") input.type = type;
      input.value = initial || "";
      input.style.cssText = "width:100%;box-sizing:border-box;border:1px solid "
        + "#d8d8de;border-radius:10px;padding:9px;font:inherit;margin:8px 0";
      if (type === "area") input.rows = 8;
      p.card.appendChild(input);
      row(p.card, "OK", null, () => {
        const value = input.value;
        closePanel();
        resolve(value);
      });
      row(p.card, "キャンセル", null, () => {
        closePanel();
        resolve(null);
      });
      setTimeout(() => input.focus(), 30);
    });
  }
  function choose(title, items) {
    return new Promise((resolve) => {
      const p = panel(title);
      items.forEach((item, index) => {
        row(p.card, item.label || String(item), item.sub || null, () => {
          closePanel();
          resolve(index);
        });
      });
      row(p.card, "キャンセル", null, () => {
        closePanel();
        resolve(-1);
      });
    });
  }
  function confirmPanel(title, message) {
    return new Promise((resolve) => {
      const p = panel(title);
      row(p.card, message, null, null);
      row(p.card, "実行", null, () => { closePanel(); resolve(true); });
      row(p.card, "キャンセル", null, () => { closePanel(); resolve(false); });
    });
  }
  async function copyText(text, label) {
    try {
      await navigator.clipboard.writeText(text);
      toast((label || "コピー") + "しました");
    } catch (e) {
      const area = document.createElement("textarea");
      area.value = text;
      document.body.appendChild(area);
      area.select();
      try { document.execCommand("copy"); toast("コピーしました"); }
      catch (err) { toast("コピーできませんでした"); }
      area.remove();
    }
  }
  function download(name, content, type) {
    const blob = content instanceof Blob ? content
      : new Blob([content], { type: type || "text/plain;charset=utf-8" });
    const url = URL.createObjectURL(blob);
    const a = document.createElement("a");
    a.href = url;
    a.download = name;
    document.body.appendChild(a);
    a.click();
    a.remove();
    setTimeout(() => URL.revokeObjectURL(url), 30000);
  }
  function pageText() {
    const clone = document.body ? document.body.cloneNode(true) : null;
    if (!clone) return "";
    clone.querySelectorAll("script,style,noscript,nav,header,footer,aside,"
      + "#baccus-panel,#baccus-toast").forEach((n) => n.remove());
    return (clone.innerText || clone.textContent || "")
      .replace(/\n{3,}/g, "\n\n").trim();
  }
  function mainText() {
    const node = document.querySelector("article,main,[role=main]");
    const text = node ? (node.innerText || "") : "";
    return text.length > 400 ? text.trim() : pageText();
  }
  function sentences(text) {
    return text.split(/(?<=[。！？.!?])\s+|\n+/)
      .map((s) => s.trim()).filter((s) => s.length > 12);
  }
  function summarize(text, count) {
    const list = sentences(text);
    if (!list.length) return text.slice(0, 600);
    const freq = new Map();
    for (const word of text.toLowerCase().match(/[\p{L}\p{N}]{2,}/gu) || []) {
      freq.set(word, (freq.get(word) || 0) + 1);
    }
    return list.map((s, i) => {
      let score = 0;
      for (const word of s.toLowerCase().match(/[\p{L}\p{N}]{2,}/gu) || []) {
        score += Math.min(6, freq.get(word) || 0);
      }
      return { s, i, score: score / Math.max(20, s.length) };
    }).sort((a, b) => b.score - a.score).slice(0, count || 5)
      .sort((a, b) => a.i - b.i).map((x) => x.s).join("\n");
  }
  function keywords(text, count) {
    const stop = new Set(["こと", "もの", "ため", "これ", "それ", "あれ",
      "する", "ある", "いる", "なる", "れる", "られる", "です", "ます",
      "the", "and", "for", "with", "that", "this", "from"]);
    const freq = new Map();
    for (const word of text.toLowerCase().match(/[\p{L}\p{N}]{2,}/gu) || []) {
      if (!stop.has(word)) freq.set(word, (freq.get(word) || 0) + 1);
    }
    return [...freq.entries()].sort((a, b) => b[1] - a[1])
      .slice(0, count || 20).map(([w, c]) => w + " (" + c + ")").join("\n");
  }
  function langCode(name) {
    return { "日本語": "ja", "英語": "en", "韓国語": "ko",
      "中国語": "zh-CN" }[name] || "ja";
  }
  async function translateText(text, target) {
    const glossary = store.get("glossary", {});
    let out = text;
    if (on("trx12")) {
      for (const [from, to] of Object.entries(glossary)) {
        out = out.split(from).join(to);
      }
    }
    const quality = v("trx18");
    const size = quality === "品質優先" ? 350
      : quality === "速度優先" ? 900 : 550;
    const chunks = [];
    let rest = out;
    while (rest.length) {
      let cut = Math.min(size, rest.length);
      if (cut < rest.length) {
        const at = Math.max(rest.lastIndexOf("。", cut),
          rest.lastIndexOf(". ", cut), rest.lastIndexOf("\n", cut));
        if (at > size * 0.4) cut = at + 1;
      }
      chunks.push(rest.slice(0, cut));
      rest = rest.slice(cut);
    }
    const results = [];
    for (const chunk of chunks.slice(0, 24)) {
      const url = "https://api.mymemory.translated.net/get?q="
        + encodeURIComponent(chunk) + "&langpair=autodetect|"
        + encodeURIComponent(target || langCode(v("lang03")));
      const response = await fetch(url);
      const data = await response.json();
      results.push(data && data.responseData
        ? data.responseData.translatedText : chunk);
    }
    return results.join("\n");
  }
  function recordHistory(key, item) {
    const list = store.get(key, []);
    list.unshift(Object.assign({ time: Date.now(), url: location.href,
      title: document.title }, item || {}));
    store.set(key, list.slice(0, 100));
  }
  function accent() {
    return { "オレンジ": "#ff9500", "ブルー": "#007aff",
      "パープル": "#af52de", "グリーン": "#34c759",
      "ピンク": "#ff2d55" }[v("accentColor")] || "#007aff";
  }
  const timers = [];
  function every(ms, fn) {
    const id = setInterval(fn, ms);
    timers.push(id);
    return id;
  }
  function buildCss() {
    let css = "";
    const filters = [];
    const dark = v("darkPage");
    if (dark === "セピア") filters.push("sepia(.65) contrast(.95)");
    if (dark === "ダーク") filters.push("invert(1) hue-rotate(180deg)");
    if (dark === "色反転") filters.push("invert(1)");
    if (dark === "モノクロ") filters.push("grayscale(1)");
    if (on("auto11") && (v("auto11") === "夜間にダーク"
        || v("auto11") === "時刻で切替")) {
      const hour = new Date().getHours();
      if (hour >= 19 || hour < 6) filters.push("invert(1) hue-rotate(180deg)");
    }
    if (num("exp01", 0)) filters.push("hue-rotate(" + num("exp01", 0) + "deg)");
    if (num("exp02", 100) !== 100) filters.push("saturate(" + num("exp02", 100) + "%)");
    if (num("exp03", 100) !== 100) filters.push("brightness(" + num("exp03", 100) + "%)");
    if (num("exp04", 100) !== 100) filters.push("contrast(" + num("exp04", 100) + "%)");
    if (num("exp05", 0)) filters.push("blur(" + num("exp05", 0) + "px)");
    const temp = num("disp06", 6500);
    if (temp !== 6500) {
      filters.push("sepia(" + Math.min(.55, Math.abs(6500 - temp) / 9000) + ")"
        + (temp > 6500 ? " hue-rotate(180deg) saturate(.4)" : ""));
    }
    if (v("disp16") === "赤緑") filters.push("url(#baccus-cvd-rg)");
    if (v("disp16") === "青黄") filters.push("url(#baccus-cvd-by)");
    if (v("disp16") === "モノクロ") filters.push("grayscale(1)");
    if (filters.length) {
      css += "html{filter:" + filters.join(" ") + "!important}";
      if (dark === "ダーク" || dark === "色反転") {
        css += "img,video,canvas,iframe{filter:invert(1) hue-rotate(180deg)!important}";
      }
    }
    const zoom = num("textZoom", 100);
    if (zoom !== 100) css += "body{font-size:" + zoom + "%!important}";
    if (num("font01", 12) !== 12) {
      css += "body,p,li,td,span,a{font-size:max(" + num("font01", 12)
        + "px,1em)!important}";
    }
    if (num("font03", 160) !== 160) {
      css += "body,p,li{line-height:" + (num("font03", 160) / 100) + "!important}";
    }
    if (on("font04")) {
      if (v("font04") !== "単語間隔") css += "body{letter-spacing:.04em!important}";
      if (v("font04") !== "文字間隔") css += "body{word-spacing:.12em!important}";
    }
    if (on("font06")) css += "strong,b{font-weight:900!important}";
    if (on("font07")) {
      if (v("font07") !== "訪問済み色分け") {
        css += "a{text-decoration:underline!important}";
      }
      if (v("font07") !== "下線常時表示") {
        css += "a:visited{color:#7d3cff!important}";
      }
    }
    if (on("font09")) {
      const family = v("font09") === "等幅" ? "ui-monospace,monospace"
        : v("font09") === "明朝" ? "'Hiragino Mincho ProN',serif"
        : "'Hiragino Sans',sans-serif";
      css += "*{font-family:" + family + "!important}";
    }
    if (on("font12")) css += "@font-face{font-family:__baccus_off;src:local(Arial)}";
    if (on("font13")) css += "body{font-variant-emoji:emoji}";
    if (on("font14")) css += "body{hyphens:auto!important}";
    if (on("font15")) css += "p{text-align:justify!important}";
    if (on("font16")) css += "p{margin-bottom:1.2em!important}";
    if (on("font17")) css += "h1{font-size:2.2em!important}h2{font-size:1.8em!important}";
    if (on("font18")) css += "pre{white-space:pre-wrap!important}";
    if (on("font19")) css += "::selection{background:" + accent() + "!important;color:#fff!important}";
    if (on("font20")) css += "body{-webkit-font-smoothing:antialiased;text-rendering:optimizeLegibility}";
    if (on("lang09")) css += "ruby{font-size:120%}rt{font-size:72%}";
    if (on("lang10")) css += "body{writing-mode:vertical-rl!important}";
    if (v("lang07") === "右から左") css += "html{direction:rtl!important}";
    if (v("lang07") === "左から右") css += "html{direction:ltr!important}";
    const hide = v("hideImages");
    if (hide === "画像非表示" || hide === "テキストのみ表示"
        || on("dataSaver") || on("liteMode") || on("batterySaver")) {
      if (hide !== "オフ" || on("dataSaver")) {
        css += "img,picture,video{visibility:hidden!important}";
      }
    }
    if (hide === "背景画像非表示" || hide === "テキストのみ表示") {
      css += "*{background-image:none!important}";
    }
    if (on("readerButton")) {
      css += "#baccus-reader-button{display:flex!important}";
    }
    if (on("translatePage")) {
      css += "#baccus-translate-bar{display:flex!important}";
    }
    if (v("anim01") === "全停止" || on("batterySaver") || on("game19")) {
      css += "*,*::before,*::after{animation:none!important;transition:none!important;scroll-behavior:auto!important}";
    } else if (v("anim01") === "半分の速度") {
      css += "*,*::before,*::after{animation-duration:calc(var(--baccus-anim,250ms)*2)!important;transition-duration:calc(var(--baccus-anim,250ms)*2)!important}";
    }
    if (v("anim03") === "滑らかに") css += "html{scroll-behavior:smooth!important}";
    if (v("anim03") === "即時に") css += "html{scroll-behavior:auto!important}";
    if (on("anim12")) {
      const mode = v("anim12");
      if (mode === "すべて" || mode === "パララックス無効") {
        css += "*{background-attachment:scroll!important;transform:none!important}";
      }
      if (mode === "すべて" || mode === "ホバー効果無効") {
        css += "*:hover{transform:none!important;transition:none!important}";
      }
      if (mode === "すべて" || mode === "点滅停止") {
        css += "blink,marquee{animation:none!important}";
      }
      if (mode === "すべて" || mode === "マーキー停止") {
        css += "marquee{animation:none!important}";
      }
    }
    const animMs = num("anim19", 250);
    const easing = { "ゆっくり": "ease-in-out", "速く": "ease-out",
      "跳ねる": "cubic-bezier(.34,1.56,.64,1)" }[v("anim20")] || "ease";
    css += ":root{--baccus-anim:" + animMs + "ms;--baccus-ease:" + easing + "}";
    if (on("anim05")) {
      css += "body{animation:baccus-in " + animMs + "ms " + easing + "}"
        + "@keyframes baccus-in{from{opacity:0}to{opacity:1}}";
    }
    const transform = { "傾斜": "skewX(-4deg)", "90度回転": "rotate(90deg)",
      "180度回転": "rotate(180deg)", "270度回転": "rotate(270deg)",
      "ミラー": "scaleX(-1)" }[v("exp07")];
    if (transform) css += "body{transform:" + transform + "!important;transform-origin:center top}";
    if (v("exp12") === "ドット絵化") css += "img,video{image-rendering:pixelated!important;filter:contrast(1.4) saturate(1.4)}";
    if (v("exp12") === "枠線のみ") css += "*{outline:1px solid #888!important;background:transparent!important;color:transparent!important}img,video{visibility:hidden!important}";
    if (v("exp12") === "リンク強調") css += "a{outline:2px solid " + accent() + "!important;background:#fff3cd!important}";
    if (v("exp12") === "見出しのみ") css += "body *:not(h1):not(h2):not(h3):not(h4){display:none!important}h1,h2,h3,h4{display:block!important}";
    if (on("dev01")) {
      const mode = v("dev01");
      if (mode === "すべて" || mode === "要素の枠線") css += "*{outline:1px solid rgba(255,0,80,.45)!important}";
      if (mode === "すべて" || mode === "画像Alt") css += "img::after{content:attr(alt)}";
      if (mode === "すべて" || mode === "リンク先URL常時表示") css += "a[href]::after{content:' [' attr(href) ']';font-size:11px;color:#c00}";
    }
    if (on("dev13")) css += "style,link[rel=stylesheet]{display:none!important}";
    if (v("dev16") && v("dev16") !== "端末幅") {
      css += "body{max-width:" + v("dev16") + "!important;margin:0 auto!important;outline:1px solid #999}";
    }
    if (on("highContrast")) {
      css += "body{background:#000!important;color:#fff!important}a{color:#ffff00!important}button,input,select,textarea{background:#000!important;color:#fff!important;border:2px solid #fff!important}";
    }
    if (on("largeTouchTarget")) {
      css += "button,a,input,select,textarea,[role=button]{min-height:48px!important;min-width:48px!important}";
    }
    if (num("img11", 100) !== 100 || num("img12", 100) !== 100 || num("img13", 0)) {
      css += "img{filter:brightness(" + num("img11", 100) + "%) saturate("
        + num("img12", 100) + "%) blur(" + num("img13", 0) + "px)!important}";
    }
    if (on("img06")) {
      const mode = v("img06");
      if (mode === "すべて" || mode === "角丸") css += "img{border-radius:12px!important}";
      if (mode === "すべて" || mode === "影") css += "img{box-shadow:0 4px 18px rgba(0,0,0,.28)!important}";
      if (mode === "すべて" || mode === "最大幅制限") css += "img{max-width:100%!important;height:auto!important}";
      if (mode === "すべて" || mode === "遅延表示アニメーション") css += "img{animation:baccus-in .5s ease}";
    }
    if (num("lang16", 18) !== 18) {
      css += "video::cue{font-size:" + num("lang16", 18) + "px!important}";
    }
    if (v("media207") === "白地黒文字") css += "video::cue{background:#fff!important;color:#000!important}";
    if (v("media207") === "黒地白文字") css += "video::cue{background:#000!important;color:#fff!important}";
    if (v("media207") === "オフ") css += "video::cue{opacity:0!important}";
    if (num("media220", 100) !== 100) {
      css += "video{filter:brightness(" + num("media220", 100) + "%)!important}";
    }
    if (on("media204")) css += "video{opacity:0!important;height:44px!important}";
    if (on("sec17")) css += "link[rel=dns-prefetch],link[rel=preconnect]{display:none}";
    if (on("input12")) css += "input[type=password]{-webkit-text-security:none}";
    if (num("indev17", 100) !== 100) {
      css += "html{cursor:url(\"data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='"
        + Math.round(num("indev17", 100) / 4) + "' height='"
        + Math.round(num("indev17", 100) / 4)
        + "'%3E%3Ccircle cx='50%25' cy='50%25' r='40%25' fill='" 
        + encodeURIComponent(accent()) + "'/%3E%3C/svg%3E\") 8 8,auto}";
    }
    if (on("print02")) {
      css += "@media print{body{font-size:12pt}}";
    }
    if (v("blurTheme") && v("blurTheme") !== "標準") {
      css += "#baccus-panel,#baccus-toast{backdrop-filter:blur(18px);background:rgba(255,255,255,.86)!important}";
      if (String(v("blurTheme")).includes("ネオン")) {
        css += "#baccus-panel{box-shadow:0 0 24px " + accent() + "}";
      }
    }
    css += "#baccus-panel button{min-height:" + (on("largeTouchTarget") ? 48 : 36) + "px}";
    return css;
  }
  function ensureSvgFilters() {
    if (document.getElementById("baccus-svg-filters")) return;
    const svg = document.createElementNS("http://www.w3.org/2000/svg", "svg");
    svg.id = "baccus-svg-filters";
    svg.setAttribute("style", "position:absolute;width:0;height:0");
    svg.innerHTML = "<filter id='baccus-cvd-rg'><feColorMatrix values='0.367 0.861 -0.228 0 0 0.280 0.673 0.047 0 0 -0.012 0.043 0.969 0 0 0 0 0 1 0'/></filter>"
      + "<filter id='baccus-cvd-by'><feColorMatrix values='1.255 -0.076 -0.179 0 0 -0.078 0.931 0.148 0 0 0.005 0.691 0.304 0 0 0 0 0 1 0'/></filter>";
    (document.body || document.documentElement).appendChild(svg);
  }
  function floatingButton(id, label, bottom, click) {
    let button = document.getElementById(id);
    if (!button) {
      button = document.createElement("button");
      button.id = id;
      button.textContent = label;
      button.style.cssText = "position:fixed;right:14px;bottom:" + bottom
        + "px;z-index:2147483645;display:none;align-items:center;"
        + "height:38px;padding:0 14px;border:0;border-radius:999px;"
        + "background:#fff;color:#15141a;box-shadow:0 4px 18px rgba(0,0,0,.2);"
        + "font:14px -apple-system,sans-serif;cursor:pointer";
      button.addEventListener("click", click);
      (document.body || document.documentElement).appendChild(button);
    }
    return button;
  }
  let consoleLog = store.get("consoleLog", []);
  let netLog = [];
  let pwaInfo = null;
  let deferredInstall = null;
  window.addEventListener("beforeinstallprompt", (event) => {
    event.preventDefault();
    deferredInstall = event;
    reportPwa();
  });
  function wrapConsole() {
    if (window.__baccusConsoleWrapped) return;
    window.__baccusConsoleWrapped = true;
    for (const level of ["log", "info", "warn", "error", "debug"]) {
      const original = console[level];
      console[level] = function () {
        const text = [...arguments].map((x) => {
          try { return typeof x === "string" ? x : JSON.stringify(x); }
          catch (e) { return String(x); }
        }).join(" ");
        consoleLog.push({ level, text: text.slice(0, 500),
          time: Date.now(), url: location.href });
        consoleLog = consoleLog.slice(-200);
        store.set("consoleLog", consoleLog);
        return original.apply(console, arguments);
      };
    }
    window.addEventListener("error", (event) => {
      consoleLog.push({ level: "error", text: String(event.message || ""),
        time: Date.now(), url: location.href });
      store.set("consoleLog", consoleLog.slice(-200));
    });
  }
  function wrapNetwork() {
    if (window.__baccusNetWrapped) return;
    window.__baccusNetWrapped = true;
    const originalFetch = window.fetch;
    if (originalFetch) {
      window.fetch = async function (input, init) {
        const url = typeof input === "string" ? input : input && input.url;
        const started = performance.now();
        if (on("devx14")) await new Promise((r) => setTimeout(r, 900));
        if (on("blocklist") && /doubleclick|googlesyndication|adservice|taboola|outbrain/.test(String(url))) {
          netLog.push({ url, status: "blocked", ms: 0 });
          return new Response("", { status: 204 });
        }
        try {
          const response = await originalFetch.call(this, input, init);
          netLog.push({ url: String(url), status: response.status,
            ms: Math.round(performance.now() - started) });
          netLog = netLog.slice(-200);
          return response;
        } catch (e) {
          netLog.push({ url: String(url), status: "error",
            ms: Math.round(performance.now() - started) });
          if (on("net15")) {
            await new Promise((r) => setTimeout(r, 1200));
            return originalFetch.call(this, input, init);
          }
          throw e;
        }
      };
    }
  }
  function applyPrivacy() {
    if (on("fingerprintReduction") && !window.__baccusFp) {
      window.__baccusFp = true;
      const define = (obj, key, value) => {
        try { Object.defineProperty(obj, key, { get: () => value }); }
        catch (e) {}
      };
      define(navigator, "hardwareConcurrency", 4);
      define(navigator, "deviceMemory", 4);
      define(navigator, "languages", ["ja", "en"]);
      define(navigator, "plugins", []);
      define(screen, "width", 1280);
      define(screen, "height", 800);
      const original = HTMLCanvasElement.prototype.toDataURL;
      HTMLCanvasElement.prototype.toDataURL = function () {
        const ctx = this.getContext("2d");
        if (ctx) {
          ctx.fillStyle = "rgba(1,1,1,0.01)";
          ctx.fillRect(0, 0, 1, 1);
        }
        return original.apply(this, arguments);
      };
    }
    if (v("userAgent") && v("userAgent") !== "標準" && !window.__baccusUa) {
      window.__baccusUa = true;
      const ua = v("userAgent") === "デスクトップ"
        ? "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/131.0 Safari/537.36"
        : v("userAgent") === "Android"
        ? "Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 Chrome/131.0 Mobile Safari/537.36"
        : "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:162.0) Gecko/20100101 Firefox/162.0";
      try {
        Object.defineProperty(navigator, "userAgent", { get: () => ua });
      } catch (e) {}
    }
    if (on("sec10")) {
      const mode = v("sec10");
      if ((mode === "すべて都度確認" || mode === "通知の自動拒否")
          && window.Notification) {
        try {
          Object.defineProperty(Notification, "permission",
            { get: () => "denied" });
          Notification.requestPermission = () => Promise.resolve("denied");
        } catch (e) {}
      }
      if ((mode === "すべて都度確認" || mode === "クリップボード読み取り拒否")
          && navigator.clipboard) {
        navigator.clipboard.readText = () =>
          Promise.reject(new Error("denied"));
      }
    }
    if (on("geo10") && navigator.geolocation && !window.__baccusGeoFake) {
      window.__baccusGeoFake = true;
      const fake = { coords: { latitude: 35.681236, longitude: 139.767125,
        accuracy: 50, altitude: null, altitudeAccuracy: null,
        heading: null, speed: null }, timestamp: Date.now() };
      navigator.geolocation.getCurrentPosition = (ok) => ok(fake);
      navigator.geolocation.watchPosition = (ok) => { ok(fake); return 1; };
    }
    if (on("sec13") && !window.__baccusPopup) {
      window.__baccusPopup = true;
      const original = window.open;
      window.open = function (url) {
        if (on("sec13")) {
          toast("ポップアップをブロックしました");
          return null;
        }
        return original.apply(window, arguments);
      };
    }
  }
  function hideCookieBanners() {
    if (!on("cookieBannerHide")) return;
    const selectors = "[id*=cookie i],[class*=cookie i],[id*=consent i],"
      + "[class*=consent i],[aria-label*=cookie i]";
    document.querySelectorAll(selectors).forEach((node) => {
      const text = (node.innerText || "").slice(0, 400);
      if (/cookie|クッキー|同意|consent/i.test(text)
          && node.getBoundingClientRect().height < innerHeight * 0.6) {
        node.style.setProperty("display", "none", "important");
      }
    });
  }
  function applyMedia() {
    const speed = parseFloat(v("videoSpeed")) || 1;
    document.querySelectorAll("video,audio").forEach((media) => {
      media.playbackRate = speed;
      if (on("backgroundAudio")) {
        media.setAttribute("playsinline", "");
      }
      const autoplay = v("mediaAutoplayLimit");
      if (on("mediaAutoplayLimit") && autoplay !== "オフ"
          && !media.__baccusAutoplayChecked) {
        media.__baccusAutoplayChecked = true;
        const allow = store.get("autoplayAllow", []);
        const wifiOnly = autoplay === "Wi-Fi時のみ許可";
        const connection = navigator.connection;
        const onWifi = !connection || connection.type === "wifi"
          || connection.effectiveType === "4g";
        if (!allow.includes(location.hostname)
            && (autoplay === "全て" || (autoplay === "音声のみ"
              && media.tagName === "AUDIO") || (wifiOnly && !onWifi))) {
          media.autoplay = false;
          media.pause();
          media.muted = true;
        }
        if (autoplay === "動画プレビュー停止" && media.tagName === "VIDEO") {
          media.pause();
        }
        if (autoplay === "プリロード停止") media.preload = "none";
      }
      if (on("media202")) {
        if (String(v("media202")).includes("ループ")) media.loop = true;
        if (String(v("media202")).includes("ミュート")) media.muted = true;
      }
      if (on("media215") && navigator.mediaSession
          && !media.__baccusMediaSession) {
        media.__baccusMediaSession = true;
        try {
          navigator.mediaSession.metadata = new MediaMetadata({
            title: document.title, artist: location.hostname });
          navigator.mediaSession.setActionHandler("play", () => media.play());
          navigator.mediaSession.setActionHandler("pause", () => media.pause());
          navigator.mediaSession.setActionHandler("seekbackward",
            () => { media.currentTime -= 10; });
          navigator.mediaSession.setActionHandler("seekforward",
            () => { media.currentTime += 10; });
        } catch (e) {}
      }
      if (on("media208") && !media.__baccusPos) {
        media.__baccusPos = true;
        const key = "playPos:" + location.href + ":" + (media.currentSrc || "");
        const saved = Number(store.get(key, 0));
        media.addEventListener("loadedmetadata", () => {
          if (saved > 5 && saved < media.duration - 5) {
            media.currentTime = saved;
          }
        });
        media.addEventListener("timeupdate", () => {
          if (Math.floor(media.currentTime) % 5 === 0) {
            store.set(key, media.currentTime);
          }
        });
      }
      if (on("media219") && media.tagName === "VIDEO"
          && !media.__baccusRotate) {
        media.__baccusRotate = true;
        media.addEventListener("fullscreenchange", () => {
          if (document.fullscreenElement === media
              && screen.orientation && screen.orientation.lock) {
            screen.orientation.lock("landscape").catch(() => {});
          }
        });
      }
      if ((on("media206") || on("media210")) && media.tagName === "VIDEO"
          && !media.__baccusControls) {
        media.__baccusControls = true;
        const bar = document.createElement("div");
        bar.style.cssText = "display:flex;gap:6px;padding:6px;background:#111";
        const add = (label, fn) => {
          const b = document.createElement("button");
          b.textContent = label;
          b.style.cssText = "border:0;border-radius:8px;padding:6px 10px;cursor:pointer";
          b.addEventListener("click", fn);
          bar.appendChild(b);
        };
        if (on("media210")) {
          add("-10秒", () => { media.currentTime -= 10; });
          add("+10秒", () => { media.currentTime += 10; });
          const volume = document.createElement("input");
          volume.type = "range";
          volume.min = "0";
          volume.max = "1";
          volume.step = "0.05";
          volume.value = media.volume;
          volume.addEventListener("input",
            () => { media.volume = Number(volume.value); });
          bar.appendChild(volume);
        }
        if (on("media206")) {
          add("動画を保存", () => {
            const src = media.currentSrc || media.src;
            if (src) download("video", src);
            else toast("動画URLがありません");
          });
        }
        if (on("pictureInPicture") || true) {
          add("PiP", () => runAction("pictureInPicture"));
        }
        media.after(bar);
      }
      if (on("media205") && media.tagName === "VIDEO") {
        const sources = [...media.querySelectorAll("source")];
        const wanted = v("media205");
        const sorted = sources.slice().sort((a, b) =>
          (Number(a.dataset.height || a.getAttribute("height") || 0))
          - (Number(b.dataset.height || b.getAttribute("height") || 0)));
        const pick = wanted === "低" ? sorted[0]
          : wanted === "高" ? sorted[sorted.length - 1]
          : wanted === "中" ? sorted[Math.floor(sorted.length / 2)] : null;
        if (pick && pick.src && media.src !== pick.src) {
          const time = media.currentTime;
          media.src = pick.src;
          media.currentTime = time;
        }
      }
      if (v("media207") === "自動表示") {
        for (const track of media.textTracks || []) track.mode = "showing";
      }
      applyAudioGraph(media);
    });
    if (on("anim10")) {
      document.querySelectorAll("img[src$='.gif'],img[src*='.gif?']")
        .forEach((img) => {
          if (img.__baccusGifStopped) return;
          img.__baccusGifStopped = true;
          const canvas = document.createElement("canvas");
          canvas.width = img.naturalWidth || img.width || 1;
          canvas.height = img.naturalHeight || img.height || 1;
          try {
            canvas.getContext("2d").drawImage(img, 0, 0);
            img.src = canvas.toDataURL();
          } catch (e) {}
        });
      document.querySelectorAll("svg animate,svg animateTransform")
        .forEach((node) => node.remove());
    }
  }
  function applyAudioGraph(media) {
    if (!on("media212") && !on("media213") && num("media214", 50) === 50) return;
    if (media.__baccusAudioGraph) {
      if (media.__baccusPanner) {
        media.__baccusPanner.pan.value = (num("media214", 50) - 50) / 50;
      }
      return;
    }
    try {
      const ctx = new (window.AudioContext || window.webkitAudioContext)();
      const source = ctx.createMediaElementSource(media);
      let node = source;
      const mode = v("media212");
      if (on("media212") && (mode === "すべて" || mode === "音量均一化")) {
        const comp = ctx.createDynamicsCompressor();
        node.connect(comp);
        node = comp;
      }
      if (on("media212") && (mode === "すべて" || mode === "イコライザ")) {
        for (const freq of [100, 1000, 8000]) {
          const filter = ctx.createBiquadFilter();
          filter.type = "peaking";
          filter.frequency.value = freq;
          filter.gain.value = freq === 1000 ? 2 : 4;
          node.connect(filter);
          node = filter;
        }
      }
      if (on("media212") && (mode === "すべて" || mode === "ノイズ抑制")) {
        const filter = ctx.createBiquadFilter();
        filter.type = "highpass";
        filter.frequency.value = 120;
        node.connect(filter);
        node = filter;
      }
      if (on("media212") && (mode === "すべて" || mode === "空間オーディオ")) {
        const panner = ctx.createStereoPanner();
        let pan = -0.4;
        setInterval(() => { pan = -pan; panner.pan.value = pan; }, 4000);
        node.connect(panner);
        node = panner;
      }
      if (on("media213")) {
        const merger = ctx.createChannelMerger(2);
        const splitter = ctx.createChannelSplitter(2);
        node.connect(splitter);
        splitter.connect(merger, 0, 0);
        splitter.connect(merger, 0, 1);
        node = merger;
      }
      const balance = ctx.createStereoPanner();
      balance.pan.value = (num("media214", 50) - 50) / 50;
      node.connect(balance);
      balance.connect(ctx.destination);
      media.__baccusAudioGraph = ctx;
      media.__baccusPanner = balance;
      media.addEventListener("play", () => ctx.resume());
    } catch (e) {}
  }
  function applyForms() {
    document.querySelectorAll("input,textarea,select").forEach((field) => {
      if (on("input05")) {
        if (v("input05") !== "自動修正無効") {
          field.setAttribute("autocapitalize", "off");
        }
        if (v("input05") !== "自動大文字化無効") {
          field.setAttribute("autocorrect", "off");
          field.setAttribute("autocomplete", field.getAttribute("autocomplete") || "off");
        }
      }
      if (on("input07")) field.spellcheck = true;
      if (on("input12") && field.type === "password") field.type = "text";
      if (on("pay01") && !field.__baccusPayFill) {
        field.__baccusPayFill = true;
        field.addEventListener("focus", async () => {
          const data = await bridgeAsk("payAutofill", { host: location.hostname });
          if (!data) return;
          const name = (field.name + field.id + field.autocomplete).toLowerCase();
          if (/card|cc-number/.test(name) && data.card) field.value = data.card;
          if (/exp|cc-exp/.test(name) && data.expiry) field.value = data.expiry;
          if (/cvc|csc/.test(name) && data.cvc) field.value = data.cvc;
          if (/address|street/.test(name) && data.address) field.value = data.address;
          if (/name/.test(name) && data.name) field.value = data.name;
          field.dispatchEvent(new Event("input", { bubbles: true }));
        });
      }
      if (on("input08") && !field.__baccusFormFill) {
        field.__baccusFormFill = true;
        field.addEventListener("focus", async () => {
          const data = await bridgeAsk("formAutofill",
            { host: location.hostname });
          if (!data) return;
          const name = (field.name + field.id + field.autocomplete
            + (field.placeholder || "")).toLowerCase();
          for (const key of ["name", "email", "tel", "address", "zip"]) {
            if (name.includes(key) && data[key] && !field.value) {
              field.value = data[key];
              field.dispatchEvent(new Event("input", { bubbles: true }));
            }
          }
        });
      }
      if (field.type === "password" && !field.__baccusPw) {
        field.__baccusPw = true;
        field.addEventListener("focus", async () => {
          if (!on("pw02")) return;
          if (on("pw19") && store.get("pwExcluded", []).includes(location.hostname)) return;
          if (on("pw18") && !(await confirmPanel("パスワード自動入力",
              location.hostname + " に保存済みパスワードを入力しますか？"))) return;
          const data = await bridgeAsk("passwordAutofill",
            { host: location.hostname, url: location.href });
          if (data && data.password) {
            field.value = data.password;
            field.dispatchEvent(new Event("input", { bubbles: true }));
            const form = field.form;
            const user = form && form.querySelector(
              "input[type=email],input[name*=user i],input[name*=mail i],input[type=text]");
            if (user && data.username) user.value = data.username;
            toast("パスワードを入力しました");
          }
        });
        field.addEventListener("input", () => {
          if (on("pw04")) {
            const s = passwordStrength(field.value);
            field.title = "強度: " + s.label + " (" + s.score + "/100)";
            field.style.outline = "2px solid " + s.color;
          }
          if (on("pw05") && field.value.length >= 6) {
            clearTimeout(field.__leakTimer);
            field.__leakTimer = setTimeout(async () => {
              const leaked = await checkLeak(field.value);
              if (leaked > 0) toast("このパスワードは漏洩データに "
                + leaked + " 件あります");
            }, 700);
          }
        });
        if (on("pw03")) {
          const button = document.createElement("button");
          button.type = "button";
          button.textContent = "生成";
          button.style.cssText = "margin-left:6px;border:1px solid #d8d8de;"
            + "border-radius:8px;background:#fff;padding:5px 10px;cursor:pointer";
          button.addEventListener("click", () => {
            field.value = generatePassword(18);
            field.dispatchEvent(new Event("input", { bubbles: true }));
            toast("パスワードを生成しました");
          });
          field.after(button);
        }
      }
    });
    document.querySelectorAll("form").forEach((form) => {
      if (form.__baccusForm) return;
      form.__baccusForm = true;
      form.addEventListener("submit", async (event) => {
        const password = form.querySelector("input[type=password]");
        if (password && on("pw01")
            && !(on("pw19") && store.get("pwExcluded", []).includes(location.hostname))) {
          const user = form.querySelector(
            "input[type=email],input[name*=user i],input[name*=mail i],input[type=text]");
          bridge("passwordSave", { host: location.hostname,
            url: location.href, username: user ? user.value : "",
            password: password.value, title: document.title });
        }
        if (on("pay03") && /card|checkout|payment|pay/i.test(
            form.innerHTML.slice(0, 4000))) {
          event.preventDefault();
          if (await confirmPanel("決済確認",
              location.hostname + " へ決済情報を送信しますか？")) {
            recordHistory("payHistory", { amount: "" });
            form.submit();
          }
        }
        if (on("sec06") && (v("sec06") === "すべて"
            || v("sec06") === "安全でないフォーム")
            && location.protocol === "http:" && password) {
          event.preventDefault();
          if (await confirmPanel("安全警告",
              "暗号化されていない接続でパスワードを送信しますか？")) {
            form.submit();
          }
        }
      }, true);
    });
  }
  function generatePassword(length) {
    const chars = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789!@#$%^&*";
    const bytes = new Uint32Array(length);
    crypto.getRandomValues(bytes);
    return [...bytes].map((n) => chars[n % chars.length]).join("");
  }
  function passwordStrength(password) {
    let score = Math.min(40, password.length * 3);
    if (/[a-z]/.test(password)) score += 12;
    if (/[A-Z]/.test(password)) score += 14;
    if (/\d/.test(password)) score += 14;
    if (/[^A-Za-z0-9]/.test(password)) score += 20;
    if (/(.)\1{2,}/.test(password)) score -= 12;
    score = Math.max(0, Math.min(100, score));
    return { score,
      label: score < 35 ? "弱い" : score < 65 ? "普通" : score < 85 ? "強い" : "非常に強い",
      color: score < 35 ? "#ff3b30" : score < 65 ? "#ff9500" : "#34c759" };
  }
  async function checkLeak(password) {
    try {
      const digest = await crypto.subtle.digest("SHA-1",
        new TextEncoder().encode(password));
      const hash = [...new Uint8Array(digest)]
        .map((b) => b.toString(16).padStart(2, "0")).join("").toUpperCase();
      const response = await fetch(
        "https://api.pwnedpasswords.com/range/" + hash.slice(0, 5));
      const text = await response.text();
      for (const line of text.split("\n")) {
        const [suffix, count] = line.trim().split(":");
        if (suffix === hash.slice(5)) return Number(count) || 0;
      }
    } catch (e) {}
    return 0;
  }
  function applyLinks() {
    document.querySelectorAll("a[href]").forEach((a) => {
      if (on("sec01") && (v("sec01") === "HTTPSのみ"
          || v("sec01") === "すべて") && a.href.startsWith("http://")) {
        a.href = "https://" + a.href.slice(7);
      }
      if (on("share202")) {
        if (v("share202") === "新規タブ" || v("share202") === "背景タブ") {
          a.target = "_blank";
          if (v("share202") === "背景タブ") a.rel = "noopener";
        }
        if (v("share202") === "プライベート") a.dataset.baccusPrivate = "1";
      }
      if (on("net01") && !a.__baccusPrefetch) {
        a.__baccusPrefetch = true;
        a.addEventListener("mouseenter", () => {
          const link = document.createElement("link");
          link.rel = v("net01") === "プリレンダー" ? "prerender" : "prefetch";
          link.href = a.href;
          document.head.appendChild(link);
        }, { once: true });
      }
    });
    if (on("net19")) {
      let meta = document.querySelector("meta[name=referrer]");
      if (!meta) {
        meta = document.createElement("meta");
        meta.name = "referrer";
        document.head.appendChild(meta);
      }
      meta.content = v("net19") === "送信しない" ? "no-referrer"
        : v("net19") === "同一サイトのみ" ? "same-origin" : "origin";
    }
    if (on("lang12") && v("lang12") !== "自動") {
      document.characterSet = v("lang12");
      const meta = document.createElement("meta");
      meta.setAttribute("charset", v("lang12"));
      document.head.prepend(meta);
    }
    if (on("lang19")) {
      document.documentElement.lang = v("lang19") === "英語優先" ? "en" : "ja";
    }
  }
  function applyImages() {
    document.querySelectorAll("img").forEach((img) => {
      if (on("liteMode") || on("dataSaver") || on("net06")
          || on("batterySaver")) {
        if (!img.loading) img.loading = "lazy";
        img.decoding = "async";
      }
      if (on("img18")) {
        img.title = img.alt || img.src;
      }
    });
    if (on("blocklist")) {
      document.querySelectorAll("iframe[src*=ads],ins.adsbygoogle,"
        + "[class*=ad-banner],[id*=google_ads]").forEach((n) => n.remove());
    }
    if (on("font12")) {
      document.querySelectorAll("link[rel=preload][as=font],"
        + "link[href*=fonts.googleapis]").forEach((n) => n.remove());
    }
    if (on("net08")) {
      if (String(v("net08")).includes("スクリプト") || v("net08") === "両方") {
        document.querySelectorAll("script[src]:not([defer])")
          .forEach((s) => { s.defer = true; });
      }
      if (String(v("net08")).includes("フォント") || v("net08") === "両方") {
        document.querySelectorAll("link[rel=preload][as=font]")
          .forEach((n) => n.remove());
      }
    }
  }
  async function reportPwa() {
    const link = document.querySelector("link[rel=manifest]");
    const sw = navigator.serviceWorker
      ? await navigator.serviceWorker.getRegistration().catch(() => null)
      : null;
    let manifest = null;
    let manifestUrl = "";
    if (link) {
      manifestUrl = new URL(link.getAttribute("href"), location.href).href;
      try {
        const response = await fetch(manifestUrl);
        manifest = await response.json();
      } catch (e) {}
    }
    const themeMeta = document.querySelector("meta[name=theme-color]");
    const iconLink = document.querySelector(
      "link[rel~=apple-touch-icon],link[rel~=icon]");
    pwaInfo = {
      url: location.href,
      origin: location.origin,
      title: document.title,
      manifestUrl,
      manifest,
      themeColor: themeMeta ? themeMeta.content : "",
      icon: iconLink ? new URL(iconLink.getAttribute("href"),
        location.href).href : "",
      hasServiceWorker: !!sw,
      serviceWorkerScope: sw ? sw.scope : "",
      serviceWorkerState: sw && sw.active ? sw.active.state : "",
      installPrompt: !!deferredInstall,
      standalone: matchMedia("(display-mode: standalone)").matches
        || navigator.standalone === true
    };
    if (on("pwa06") && navigator.setAppBadge) {
      const count = store.get("pwaBadge:" + location.origin, 0);
      if (count) navigator.setAppBadge(count).catch(() => {});
    }
    if (on("pwa09") && sw) {
      sw.update().catch(() => {});
    }
    bridge("pwaInfo", pwaInfo);
    return pwaInfo;
  }
  function applyStartPage() {
    if (!/home\.html|home:\/\/page/.test(location.href)) return;
    const grid = document.getElementById("grid");
    if (!grid) return;
    grid.style.gridTemplateColumns = "repeat("
      + Math.max(1, num("start201", 4)) + ",1fr)";
    grid.style.setProperty("--baccus-dial-size", num("start202", 96) + "px");
    const wallpaper = v("startWallpaper");
    const colors = { "グラデーション": "linear-gradient(160deg,#dbeafe,#fff)",
      "ダーク": "#1c1c1e", "ライト": "#f2f2f7", "ネオン": "#101828",
      "黒": "#000", "白": "#fff", "青": "#0a84ff", "赤": "#ff3b30" };
    document.body.style.background = colors[wallpaper] || "";
    document.body.style.filter = "blur(" + num("start211", 0) + "px)"
      + " brightness(" + (100 - num("start212", 20) + 20) + "%)";
    document.body.style.overflow = on("start220") ? "auto" : "hidden";
    if (on("start216") && bridge) {
      bridge("privateStart", {});
    }
  }
  let selectionBar = null;
  function showSelectionBar(text, x, y) {
    hideSelectionBar();
    if (!text.trim()) return;
    const actions = [];
    if (on("sea06")) actions.push(["検索", () => bridge("searchText", { text })]);
    actions.push(["翻訳", () => runAction("lang02")]);
    actions.push(["読み上げ", () => speak(text)]);
    actions.push(["コピー", () => copyText(text)]);
    actions.push(["辞書", () => runAction("lang13")]);
    selectionBar = document.createElement("div");
    selectionBar.style.cssText = "position:fixed;z-index:2147483646;"
      + "left:" + Math.max(8, Math.min(innerWidth - 280, x - 120)) + "px;"
      + "top:" + Math.max(8, y - 52) + "px;display:flex;gap:2px;"
      + "background:#fff;border:1px solid #d8d8de;border-radius:12px;"
      + "padding:4px;box-shadow:0 6px 24px rgba(0,0,0,.18)";
    for (const [label, fn] of actions) {
      const b = document.createElement("button");
      b.textContent = label;
      b.style.cssText = "border:0;background:transparent;padding:7px 9px;"
        + "font:13px -apple-system,sans-serif;cursor:pointer;border-radius:8px";
      b.addEventListener("mousedown", (e) => e.preventDefault());
      b.addEventListener("click", () => { hideSelectionBar(); fn(); });
      selectionBar.appendChild(b);
    }
    document.body.appendChild(selectionBar);
  }
  function hideSelectionBar() {
    if (selectionBar) selectionBar.remove();
    selectionBar = null;
  }
  let macroRecording = false;
  let macroEvents = [];
  function macroSelector(node) {
    if (!node || node === document.body) return "body";
    if (node.id) return "#" + CSS.escape(node.id);
    const path = [];
    let current = node;
    while (current && current !== document.body && path.length < 5) {
      let part = current.tagName.toLowerCase();
      if (current.className && typeof current.className === "string") {
        part += "." + current.className.trim().split(/\s+/)[0];
      }
      path.unshift(part);
      current = current.parentElement;
    }
    return path.join(" > ");
  }
  async function replayMacro(events) {
    for (const event of events) {
      const node = document.querySelector(event.selector);
      if (event.type === "scroll") window.scrollTo(event.x, event.y);
      else if (node && event.type === "click") node.click();
      else if (node && event.type === "input") {
        node.value = event.value;
        node.dispatchEvent(new Event("input", { bubbles: true }));
      }
      await new Promise((r) => setTimeout(r,
        on("macro17") && v("macro17") !== "オフ" ? 250 : 450));
    }
    toast("マクロを実行しました");
  }
  let autoScrollTimer = null;
  function setAutoScroll(enabled) {
    clearInterval(autoScrollTimer);
    autoScrollTimer = null;
    if (!enabled) return;
    autoScrollTimer = setInterval(() => {
      window.scrollBy(0, num("auto18", 5));
      if (innerHeight + scrollY >= document.body.scrollHeight - 4) {
        clearInterval(autoScrollTimer);
      }
    }, 50);
  }
  let watchState = { title: document.title, price: "", stock: "" };
  function checkWatch() {
    const text = document.body ? document.body.innerText : "";
    const price = (text.match(/[¥￥$][\d,]+/) || [])[0] || "";
    const stock = /在庫あり|残りわずか|売り切れ|out of stock/i.test(text)
      ? (text.match(/在庫あり|残りわずか|売り切れ|out of stock/i) || [])[0] : "";
    const mode = v("notify01");
    if (on("notify01") && (mode === "すべて" || mode === "ページ変更")
        && document.title !== watchState.title) {
      bridge("notify", { title: "ページが変わりました",
        message: document.title });
    }
    if (on("notify01") && (mode === "すべて" || mode === "価格変更")
        && price && watchState.price && price !== watchState.price) {
      bridge("notify", { title: "価格が変わりました",
        message: watchState.price + " → " + price });
    }
    if (on("notify01") && (mode === "すべて" || mode === "在庫")
        && stock && watchState.stock && stock !== watchState.stock) {
      bridge("notify", { title: "在庫が変わりました", message: stock });
    }
    watchState = { title: document.title, price, stock };
  }
  function speak(text) {
    if (!window.speechSynthesis) {
      toast("読み上げに対応していません");
      return;
    }
    speechSynthesis.cancel();
    const unit = v("tts18");
    const parts = unit === "文" ? sentences(text) : text.split(/\n+/);
    const voices = speechSynthesis.getVoices();
    const lang = v("lang14") === "英語" ? "en-US" : "ja-JP";
    let index = 0;
    const speakNext = () => {
      if (index >= parts.length) return;
      const part = parts[index++];
      if (!part.trim()) { speakNext(); return; }
      const utterance = new SpeechSynthesisUtterance(part);
      utterance.lang = lang;
      utterance.rate = num("tts03", 100) / 100;
      utterance.volume = num("tts11", 100) / 100;
      utterance.pitch = num("tts12", 100) / 100;
      const candidates = voices.filter((voice) =>
        voice.lang.startsWith(lang.slice(0, 2)));
      if (candidates.length) {
        utterance.voice = v("tts04") === "別の音声"
          ? candidates[candidates.length - 1] : candidates[0];
      }
      utterance.onend = speakNext;
      if (on("tts08")) {
        const p = panel("読み上げ中");
        row(p.card, part, null, null);
        row(p.card, "一時停止", null, () => speechSynthesis.pause());
        row(p.card, "再開", null, () => speechSynthesis.resume());
        row(p.card, "停止", null, () => {
          speechSynthesis.cancel();
          closePanel();
        });
        if (String(v("tts08")).includes("ハイライト")
            || v("tts08") === "両方") {
          window.find(part.slice(0, 40));
        }
        if (String(v("tts08")).includes("自動スクロール")
            || v("tts08") === "両方") {
          window.scrollBy(0, 220);
        }
      }
      speechSynthesis.speak(utterance);
    };
    speakNext();
    if (on("tts13")) recordHistory("ttsHistory", { text: text.slice(0, 200) });
    const timer = num("tts15", 0);
    if (timer > 0) setTimeout(() => speechSynthesis.cancel(), timer * 60000);
  }
  function registerHandlers() {
    if (window.__baccusHandlers) return;
    window.__baccusHandlers = true;
    wrapConsole();
    wrapNetwork();
    document.addEventListener("selectionchange", () => {
      const selection = getSelection();
      const text = selection ? selection.toString() : "";
      if (!text.trim()) { hideSelectionBar(); return; }
      try {
        const rect = selection.getRangeAt(0).getBoundingClientRect();
        showSelectionBar(text, rect.left + rect.width / 2, rect.top);
      } catch (e) {}
    });
    document.addEventListener("click", (event) => {
      const a = event.target.closest && event.target.closest("a[href]");
      if (macroRecording) {
        macroEvents.push({ type: "click",
          selector: macroSelector(event.target) });
      }
      if (!a) return;
      const href = a.href;
      if (a.dataset.baccusPrivate) {
        event.preventDefault();
        bridge("openPrivate", { url: href });
        return;
      }
      if (on("sec15") && !/^(https?|about|data|blob|javascript):/i.test(href)) {
        event.preventDefault();
        confirmPanel("外部アプリ", href + " を開きますか？").then((ok) => {
          if (ok) location.href = href;
        });
        return;
      }
      if (on("share219") && v("share219") === "毎回確認"
          && a.target === "_blank") {
        event.preventDefault();
        choose("リンクの開き方", [
          { label: "ブラウザ内" }, { label: "外部アプリ" }
        ]).then((index) => {
          if (index === 0) location.href = href;
          if (index === 1) bridge("openExternal", { url: href });
        });
      }
      if (on("win17") && String(v("win17")).includes("リンクを分割側")) {
        event.preventDefault();
        bridge("openSplit", { url: href });
      }
    }, true);
    document.addEventListener("contextmenu", (event) => {
      const img = event.target.closest && event.target.closest("img");
      const a = event.target.closest && event.target.closest("a[href]");
      if (img && on("img01")) {
        event.preventDefault();
        const p = panel("画像");
        row(p.card, "新規タブで開く", img.src,
          () => bridge("openTab", { url: img.src }));
        row(p.card, "URLをコピー", null, () => copyText(img.src));
        row(p.card, "保存", null, () => saveImage(img));
        row(p.card, "画像で検索", null, () => runAction("sea07", img.src));
      } else if (a && on("longPressMenu")) {
        event.preventDefault();
        const p = panel("リンク");
        row(p.card, a.textContent.trim() || a.href, a.href, null);
        row(p.card, "新規タブで開く", null,
          () => bridge("openTab", { url: a.href }));
        row(p.card, "背景タブで開く", null,
          () => bridge("openBackgroundTab", { url: a.href }));
        row(p.card, "プライベートで開く", null,
          () => bridge("openPrivate", { url: a.href }));
        row(p.card, "URLをコピー", null, () => copyText(a.href));
        row(p.card, "共有", null, () => sharePage(a.href, a.textContent));
      }
    });
    document.addEventListener("keydown", (event) => {
      const editing = /INPUT|TEXTAREA|SELECT/.test(
        document.activeElement && document.activeElement.tagName || "");
      if (on("input13") && editing) showEditBar();
      if (editing && !event.metaKey && !event.ctrlKey) return;
      const key = event.key.toLowerCase();
      if (on("input19")) {
        if (v("input19") === "数字キー" && /^[1-9]$/.test(key)
            && (event.altKey || event.metaKey)) {
          bridge("switchTabIndex", { index: Number(key) - 1 });
          event.preventDefault();
        }
        if (v("input19") === "矢印キー" && event.altKey
            && (key === "arrowleft" || key === "arrowright")) {
          bridge("switchTab", { delta: key === "arrowright" ? 1 : -1 });
          event.preventDefault();
        }
      }
      if (on("input20")) {
        if ((v("input20") === "スラッシュ" && key === "/")
            || (v("input20") === "Fキー" && key === "f"
              && (event.ctrlKey || event.metaKey))) {
          bridge("focusAddress", {});
          event.preventDefault();
        }
      }
      if (on("sidebarKeyboardShortcut") || true) {
        if ((event.ctrlKey || event.metaKey) && event.shiftKey
            && key === "s") {
          bridge("toggleSidebar", {});
          event.preventDefault();
        }
      }
      if (on("win19") && (event.ctrlKey || event.metaKey)
          && event.shiftKey && key === "d") {
        bridge("toggleSplit", {});
        event.preventDefault();
      }
      if (on("shot19") && (event.ctrlKey || event.metaKey)
          && event.shiftKey && key === "p") {
        runAction("shot01");
        event.preventDefault();
      }
      if (on("print19") && (event.ctrlKey || event.metaKey) && key === "p") {
        runAction("print01");
        event.preventDefault();
      }
      if (on("wsx19") && event.altKey && /^[1-9]$/.test(key)) {
        bridge("switchWorkspace", { index: Number(key) - 1 });
      }
      if (on("game18") && key === "f9") runAction("game01");
    });
    document.addEventListener("input", (event) => {
      if (macroRecording) {
        macroEvents.push({ type: "input",
          selector: macroSelector(event.target),
          value: event.target.value || "" });
      }
      if (on("indev19") && event.target.value) {
        recordHistory("inputHistory", { text: event.target.value });
      }
      if (on("input04")) showSuggestions(event.target);
    }, true);
    let scrollTick = false;
    document.addEventListener("scroll", () => {
      if (macroRecording && !scrollTick) {
        scrollTick = true;
        setTimeout(() => {
          macroEvents.push({ type: "scroll", x: scrollX, y: scrollY });
          scrollTick = false;
        }, 400);
      }
      if (on("win17") && String(v("win17")).includes("同期スクロール")) {
        bridge("syncScroll", { ratio: scrollY
          / Math.max(1, document.body.scrollHeight - innerHeight) });
      }
    }, { passive: true });
    document.addEventListener("wheel", (event) => {
      if (v("indev12") === "逆向き" && !event.ctrlKey) {
        event.preventDefault();
        window.scrollBy(-event.deltaX, -event.deltaY
          * (num("indev11", 50) / 50));
      } else if (num("indev11", 50) !== 50 && !event.ctrlKey) {
        event.preventDefault();
        window.scrollBy(event.deltaX, event.deltaY
          * (num("indev11", 50) / 50));
      }
    }, { passive: false });
    document.addEventListener("visibilitychange", () => {
      if (document.hidden && !on("backgroundAudio")
          && !on("tts16")) {
        document.querySelectorAll("video,audio").forEach((m) => {
          if (!m.paused) { m.__baccusResume = true; m.pause(); }
        });
      } else {
        document.querySelectorAll("video,audio").forEach((m) => {
          if (m.__baccusResume) { m.__baccusResume = false; m.play(); }
        });
      }
      if (on("media216")) {
        bridge("mediaState", { playing: [...document.querySelectorAll("video,audio")]
          .some((m) => !m.paused), title: document.title });
      }
    });
    if (navigator.getGamepads) {
      every(500, () => {
        if (!on("indev04") || !(v("indev04") === "すべて"
            || v("indev04") === "ゲームパッド")) return;
        const pad = [...navigator.getGamepads()].find(Boolean);
        if (!pad) return;
        const y = pad.axes[1] || 0;
        if (Math.abs(y) > 0.25) window.scrollBy(0, y * 24);
        if (pad.buttons[0] && pad.buttons[0].pressed) {
          document.activeElement && document.activeElement.click();
        }
      });
    }
  }
  function showEditBar() {
    let bar = document.getElementById("baccus-edit-bar");
    if (bar) return;
    bar = document.createElement("div");
    bar.id = "baccus-edit-bar";
    bar.style.cssText = "position:fixed;left:50%;bottom:76px;"
      + "transform:translateX(-50%);z-index:2147483646;display:flex;gap:2px;"
      + "background:#fff;border:1px solid #d8d8de;border-radius:12px;padding:4px";
    const mode = v("input13");
    const actions = [
      ["貼り付け", async () => {
        const text = await navigator.clipboard.readText().catch(() => "");
        document.execCommand("insertText", false, text);
      }],
      ["コピー", () => document.execCommand("copy")],
      ["全選択", () => document.execCommand("selectAll")],
      ["元に戻す", () => document.execCommand("undo")]
    ].filter(([label]) => mode === "すべて" || mode === label);
    for (const [label, fn] of actions) {
      const b = document.createElement("button");
      b.textContent = label;
      b.style.cssText = "border:0;background:transparent;padding:7px 9px;cursor:pointer";
      b.addEventListener("mousedown", (e) => e.preventDefault());
      b.addEventListener("click", fn);
      bar.appendChild(b);
    }
    document.body.appendChild(bar);
    setTimeout(() => bar.remove(), 6000);
  }
  function showSuggestions(field) {
    if (!field || !field.value) return;
    const history = store.get("inputHistory", [])
      .map((x) => x.text).filter((x) => x && x.includes(field.value));
    if (!history.length) return;
    let list = document.getElementById("baccus-suggest");
    if (list) list.remove();
    list = document.createElement("datalist");
    list.id = "baccus-suggest";
    for (const text of [...new Set(history)].slice(0, 8)) {
      const option = document.createElement("option");
      option.value = text;
      list.appendChild(option);
    }
    document.body.appendChild(list);
    field.setAttribute("list", "baccus-suggest");
  }
  async function saveImage(img) {
    const format = v("img14");
    try {
      if (format === "元の形式") {
        const response = await fetch(img.src);
        download("image", await response.blob());
        return;
      }
      const canvas = document.createElement("canvas");
      canvas.width = img.naturalWidth || img.width;
      canvas.height = img.naturalHeight || img.height;
      canvas.getContext("2d").drawImage(img, 0, 0);
      canvas.toBlob((blob) => download(
        "image." + (format === "PNG" ? "png" : "jpg"), blob),
        format === "PNG" ? "image/png" : "image/jpeg", 0.92);
    } catch (e) {
      bridge("openTab", { url: img.src });
    }
  }
  async function sharePage(url, title) {
    const target = url || location.href;
    const name = title || document.title;
    let text = target;
    if (on("share207")) {
      if (String(v("share207")).includes("タイトル") || v("share207") === "両方") {
        text = name + "\n" + target;
      }
      if (String(v("share207")).includes("短縮") || v("share207") === "両方") {
        try {
          const response = await fetch("https://is.gd/create.php?format=simple&url="
            + encodeURIComponent(target));
          const short = (await response.text()).trim();
          if (short.startsWith("http")) text = text.replace(target, short);
        } catch (e) {}
      }
    }
    if (navigator.share) {
      try { await navigator.share({ title: name, text, url: target }); }
      catch (e) {}
    } else {
      bridge("share", { url: target, title: name, text });
    }
    if (on("sharex11")) recordHistory("shareHistory", { text });
    if (on("sharex14")) textPanel("共有プレビュー", name + "\n" + text);
  }
  function readerMode() {
    const text = mainText();
    const font = v("readerFont") === "明朝"
      ? "'Hiragino Mincho ProN',serif"
      : v("readerFont") === "等幅" ? "ui-monospace,monospace" : "inherit";
    const p = panel(document.title || "リーダー");
    const body = document.createElement("div");
    body.textContent = text;
    body.style.cssText = "white-space:pre-wrap;line-height:"
      + (num("readerLineHeight", 16) / 10) + ";font-family:" + font
      + ";font-size:17px;padding:10px 2px;max-height:68vh;overflow-y:auto";
    p.card.appendChild(body);
    row(p.card, "読み上げ", null, () => speak(text));
    row(p.card, "翻訳", null, async () => {
      body.textContent = await translateText(text.slice(0, 6000));
    });
    row(p.card, "リーディングリストに追加", null, () => {
      recordHistory("readingList", { text: text.slice(0, 500) });
      bridge("readingListAdd", { url: location.href, title: document.title });
      toast("追加しました");
    });
    row(p.card, "保存", null, () => download("reader.txt", text));
  }
  async function translatePage() {
    if (on("trx11") && store.get("translateExcluded", [])
        .includes(location.hostname)) {
      toast("翻訳除外サイトです");
      return;
    }
    toast("翻訳中");
    const nodes = [...document.querySelectorAll(
      "p,h1,h2,h3,h4,li,td,th,span,a,button")]
      .filter((n) => n.children.length === 0
        && n.textContent.trim().length > 1).slice(0, 220);
    const originals = nodes.map((n) => n.textContent);
    store.set("translateOriginal:" + location.href, originals);
    for (let i = 0; i < nodes.length; i += 18) {
      const batch = nodes.slice(i, i + 18);
      const joined = batch.map((n) => n.textContent.trim()).join("\n@@@\n");
      try {
        const translated = await translateText(joined);
        const parts = translated.split(/\n?@@@\n?/);
        batch.forEach((node, index) => {
          if (parts[index]) node.textContent = parts[index].trim();
        });
      } catch (e) {
        toast("翻訳できませんでした");
        return;
      }
    }
    recordHistory("translateHistory", {});
    if (on("lang18")) {
      const mode = v("lang18");
      if (mode === "コピー") copyText(mainText());
      if (mode === "共有") sharePage();
      if (mode === "ブックマーク") {
        bridge("bookmarkAdd", { url: location.href, title: document.title });
      }
    }
    toast("翻訳しました");
  }
  function restoreOriginal() {
    const originals = store.get("translateOriginal:" + location.href, []);
    const nodes = [...document.querySelectorAll(
      "p,h1,h2,h3,h4,li,td,th,span,a,button")]
      .filter((n) => n.children.length === 0
        && n.textContent.trim().length > 1).slice(0, 220);
    nodes.forEach((node, i) => {
      if (originals[i]) node.textContent = originals[i];
    });
    toast("原文に戻しました");
  }
  function qrPanel() {
    const p = panel("URLのQRコード");
    const canvas = document.createElement("canvas");
    canvas.width = 264;
    canvas.height = 264;
    canvas.style.cssText = "display:block;margin:12px auto;background:#fff";
    p.card.appendChild(canvas);
    drawQr(canvas, location.href);
    row(p.card, location.href, null, null);
    row(p.card, "URLをコピー", null, () => copyText(location.href));
    row(p.card, "QR画像を保存", null, () => {
      canvas.toBlob((blob) => download("qr.png", blob));
    });
    row(p.card, "共有", null, () => sharePage());
  }
  function drawQr(canvas, text) {
    const ctx = canvas.getContext("2d");
    ctx.fillStyle = "#fff";
    ctx.fillRect(0, 0, 264, 264);
    ctx.fillStyle = "#000";
    const modules = qrModules(text);
    if (!modules) {
      ctx.font = "14px sans-serif";
      ctx.fillText("URLが長すぎます", 70, 132);
      return;
    }
    const size = modules.length;
    const cell = 264 / (size + 8);
    for (let y = 0; y < size; y++) {
      for (let x = 0; x < size; x++) {
        if (modules[y][x]) {
          ctx.fillRect((x + 4) * cell, (y + 4) * cell,
            Math.ceil(cell), Math.ceil(cell));
        }
      }
    }
  }
  function qrModules(text) {
    const bytes = [...new TextEncoder().encode(text)];
    const versions = [
      [21, 19, 7, 1], [25, 34, 10, 1], [29, 55, 15, 1],
      [33, 80, 20, 1], [37, 108, 26, 1], [41, 136, 18, 2],
      [45, 156, 20, 2], [49, 194, 24, 2], [53, 232, 30, 2],
      [57, 274, 18, 4]
    ];
    let spec = null;
    for (const item of versions) {
      if (bytes.length + 2 <= item[1]) { spec = item; break; }
    }
    if (!spec) return null;
    const [size, dataCodewords, ecCodewords, blocks] = spec;
    const bits = [];
    const push = (value, length) => {
      for (let i = length - 1; i >= 0; i--) bits.push((value >> i) & 1);
    };
    push(0b0100, 4);
    push(bytes.length, size >= 41 ? 16 : 8);
    for (const byte of bytes) push(byte, 8);
    const capacity = dataCodewords * 8;
    push(0, Math.min(4, capacity - bits.length));
    while (bits.length % 8) bits.push(0);
    const data = [];
    for (let i = 0; i < bits.length; i += 8) {
      let byte = 0;
      for (let j = 0; j < 8; j++) byte = (byte << 1) | bits[i + j];
      data.push(byte);
    }
    const pads = [0xec, 0x11];
    let padIndex = 0;
    while (data.length < dataCodewords) data.push(pads[padIndex++ % 2]);
    const perBlock = Math.floor(dataCodewords / blocks);
    const remainder = dataCodewords % blocks;
    const dataBlocks = [];
    const ecBlocks = [];
    let offset = 0;
    for (let b = 0; b < blocks; b++) {
      const length = perBlock + (b >= blocks - remainder ? 1 : 0);
      const block = data.slice(offset, offset + length);
      offset += length;
      dataBlocks.push(block);
      ecBlocks.push(rsEncode(block, ecCodewords));
    }
    const codewords = [];
    const maxData = Math.max(...dataBlocks.map((b) => b.length));
    for (let i = 0; i < maxData; i++) {
      for (const block of dataBlocks) {
        if (i < block.length) codewords.push(block[i]);
      }
    }
    for (let i = 0; i < ecCodewords; i++) {
      for (const block of ecBlocks) codewords.push(block[i]);
    }
    const modules = Array.from({ length: size },
      () => Array(size).fill(null));
    const reserved = Array.from({ length: size },
      () => Array(size).fill(false));
    const set = (x, y, value) => {
      if (x >= 0 && x < size && y >= 0 && y < size) {
        modules[y][x] = value;
        reserved[y][x] = true;
      }
    };
    const finder = (x, y) => {
      for (let dy = -1; dy <= 7; dy++) {
        for (let dx = -1; dx <= 7; dx++) {
          const inside = dx >= 0 && dx <= 6 && dy >= 0 && dy <= 6;
          const ring = inside && (dx === 0 || dx === 6 || dy === 0 || dy === 6);
          const core = dx >= 2 && dx <= 4 && dy >= 2 && dy <= 4;
          set(x + dx, y + dy, ring || core);
        }
      }
    };
    finder(0, 0);
    finder(size - 7, 0);
    finder(0, size - 7);
    for (let i = 8; i < size - 8; i++) {
      set(i, 6, i % 2 === 0);
      set(6, i, i % 2 === 0);
    }
    const version = (size - 17) / 4;
    const alignment = [null, [], [6, 18], [6, 22], [6, 26], [6, 30],
      [6, 34], [6, 22, 38], [6, 24, 42], [6, 26, 46], [6, 28, 50]][version] || [];
    for (const y of alignment) {
      for (const x of alignment) {
        if ((x === 6 && y === 6) || (x === 6 && y === size - 7)
            || (x === size - 7 && y === 6)) continue;
        for (let dy = -2; dy <= 2; dy++) {
          for (let dx = -2; dx <= 2; dx++) {
            set(x + dx, y + dy,
              Math.max(Math.abs(dx), Math.abs(dy)) !== 1);
          }
        }
      }
    }
    set(8, size - 8, true);
    for (let i = 0; i < 9; i++) {
      if (!reserved[8][i]) set(i, 8, false);
      if (!reserved[i][8]) set(8, i, false);
    }
    for (let i = 0; i < 8; i++) {
      if (!reserved[8][size - 1 - i]) set(size - 1 - i, 8, false);
      if (!reserved[size - 1 - i][8]) set(8, size - 1 - i, false);
    }
    if (version >= 7) {
      for (let i = 0; i < 6; i++) {
        for (let j = 0; j < 3; j++) {
          set(size - 11 + j, i, false);
          set(i, size - 11 + j, false);
        }
      }
    }
    const dataBits = [];
    for (const byte of codewords) {
      for (let i = 7; i >= 0; i--) dataBits.push((byte >> i) & 1);
    }
    let bitIndex = 0;
    let upward = true;
    for (let x = size - 1; x > 0; x -= 2) {
      if (x === 6) x--;
      for (let step = 0; step < size; step++) {
        const y = upward ? size - 1 - step : step;
        for (const dx of [0, -1]) {
          const xx = x + dx;
          if (!reserved[y][xx]) {
            let bit = bitIndex < dataBits.length ? dataBits[bitIndex++] : 0;
            if ((xx + y) % 2 === 0) bit ^= 1;
            modules[y][xx] = !!bit;
          }
        }
      }
      upward = !upward;
    }
    const formatData = (0b01 << 3) | 0;
    let format = formatData << 10;
    const generator = 0b10100110111;
    for (let i = 14; i >= 10; i--) {
      if ((format >> i) & 1) format ^= generator << (i - 10);
    }
    const formatBits = ((formatData << 10) | format) ^ 0b101010000010010;
    const formatAt = (x, y, i) => set(x, y, !!((formatBits >> i) & 1));
    for (let i = 0; i <= 5; i++) formatAt(8, i, i);
    formatAt(8, 7, 6);
    formatAt(8, 8, 7);
    formatAt(7, 8, 8);
    for (let i = 9; i < 15; i++) formatAt(14 - i, 8, i);
    for (let i = 0; i < 8; i++) formatAt(size - 1 - i, 8, i);
    for (let i = 8; i < 15; i++) formatAt(8, size - 15 + i, i);
    set(8, size - 8, true);
    if (version >= 7) {
      let versionBits = version << 12;
      const versionGenerator = 0b1111100100101;
      for (let i = 17; i >= 12; i--) {
        if ((versionBits >> i) & 1) {
          versionBits ^= versionGenerator << (i - 12);
        }
      }
      versionBits |= version << 12;
      for (let i = 0; i < 18; i++) {
        const bit = !!((versionBits >> i) & 1);
        set(size - 11 + (i % 3), Math.floor(i / 3), bit);
        set(Math.floor(i / 3), size - 11 + (i % 3), bit);
      }
    }
    return modules.map((row) => row.map(Boolean));
  }
  const GF_EXP = new Array(512);
  const GF_LOG = new Array(256);
  (() => {
    let x = 1;
    for (let i = 0; i < 255; i++) {
      GF_EXP[i] = x;
      GF_LOG[x] = i;
      x <<= 1;
      if (x & 0x100) x ^= 0x11d;
    }
    for (let i = 255; i < 512; i++) GF_EXP[i] = GF_EXP[i - 255];
  })();
  function gfMul(a, b) {
    return a && b ? GF_EXP[GF_LOG[a] + GF_LOG[b]] : 0;
  }
  function rsEncode(data, length) {
    let generator = [1];
    for (let i = 0; i < length; i++) {
      const next = new Array(generator.length + 1).fill(0);
      for (let j = 0; j < generator.length; j++) {
        next[j] ^= gfMul(generator[j], GF_EXP[i]);
        next[j + 1] ^= generator[j];
      }
      generator = next;
    }
    const result = new Array(length).fill(0);
    for (const byte of data) {
      const factor = byte ^ result.shift();
      result.push(0);
      for (let i = 0; i < length; i++) {
        result[i] ^= gfMul(generator[length - i], factor);
      }
    }
    return result;
  }
  async function saveOffline() {
    const clone = document.documentElement.cloneNode(true);
    clone.querySelectorAll("#baccus-panel,#baccus-toast,script")
      .forEach((n) => n.remove());
    const html = "<!doctype html><base href=\"" + esc(location.href)
      + "\">" + clone.outerHTML;
    const name = (document.title || location.hostname)
      .replace(/[\\/:*?"<>|]/g, "_").slice(0, 60) + ".html";
    recordHistory("offlinePages", { name, size: html.length });
    const result = await bridgeAsk("offlineSave",
      { name, html, url: location.href, title: document.title });
    if (!result || !result.saved) download(name, html, "text/html");
    toast("オフライン保存しました");
    if (on("off17")) bridge("notify", { title: "オフライン保存",
      message: document.title });
  }
  async function siteDataPanel() {
    const p = panel("サイトデータ");
    let storage = {};
    try { storage = await navigator.storage.estimate(); } catch (e) {}
    row(p.card, location.origin, null, null);
    row(p.card, "ストレージ使用量",
      Math.round((storage.usage || 0) / 1024) + " KB / "
      + Math.round((storage.quota || 0) / 1048576) + " MB", null);
    row(p.card, "Cookie", document.cookie ? document.cookie.slice(0, 240)
      : "読み取れるCookieはありません", null);
    let cachesList = [];
    try { cachesList = await caches.keys(); } catch (e) {}
    row(p.card, "キャッシュ", cachesList.join("\n") || "なし", null);
    row(p.card, "localStorage", Object.keys(localStorage).join("\n") || "なし", null);
    row(p.card, "このサイトのデータを削除", null, async () => {
      if (!(await confirmPanel("サイトデータ削除", location.origin))) return;
      localStorage.clear();
      sessionStorage.clear();
      for (const name of cachesList) await caches.delete(name);
      if (navigator.serviceWorker) {
        const regs = await navigator.serviceWorker.getRegistrations();
        for (const reg of regs) await reg.unregister();
      }
      bridge("clearSiteData", { origin: location.origin });
      toast("削除しました");
    });
  }
  function metricsPanel() {
    const nav = performance.getEntriesByType("navigation")[0] || {};
    const resources = performance.getEntriesByType("resource");
    const weight = resources.reduce((sum, r) =>
      sum + (r.transferSize || r.encodedBodySize || 0), 0);
    const memory = performance.memory
      ? Math.round(performance.memory.usedJSHeapSize / 1048576) + " MB"
      : "取得不可";
    let frames = 0;
    const started = performance.now();
    const count = () => {
      frames++;
      if (performance.now() - started < 1000) requestAnimationFrame(count);
      else {
        textPanel("計測", [
          "FPS: " + frames,
          "メモリ: " + memory,
          "ページ重量: " + Math.round(weight / 1024) + " KB",
          "読み込み: " + Math.round(nav.loadEventEnd || 0) + " ms",
          "DOM構築: " + Math.round(nav.domContentLoadedEventEnd || 0) + " ms",
          "リソース数: " + resources.length,
          "スクリプト数: " + document.scripts.length
        ].join("\n"));
      }
    };
    requestAnimationFrame(count);
  }
  async function cameraPanel(mode) {
    const p = panel("カメラ");
    const video = document.createElement("video");
    video.autoplay = true;
    video.playsInline = true;
    video.style.cssText = "width:100%;border-radius:12px;background:#000";
    p.card.appendChild(video);
    let stream = null;
    try {
      stream = await navigator.mediaDevices.getUserMedia({
        video: { facingMode: "environment",
          width: { ideal: 1280 * num("cam15", 100) / 100 } },
        audio: mode === "audio" });
      video.srcObject = stream;
    } catch (e) {
      row(p.card, "カメラを開けませんでした", String(e.message || e), null);
      return;
    }
    const stop = () => stream.getTracks().forEach((t) => t.stop());
    row(p.card, "撮影", null, async () => {
      const canvas = document.createElement("canvas");
      canvas.width = video.videoWidth;
      canvas.height = video.videoHeight;
      canvas.getContext("2d").drawImage(video, 0, 0);
      if ("BarcodeDetector" in window) {
        try {
          const detector = new BarcodeDetector();
          const codes = await detector.detect(canvas);
          if (codes.length) {
            const value = codes[0].rawValue;
            stop();
            if (/^https?:/.test(value)) bridge("openTab", { url: value });
            else textPanel("読み取り結果", value,
              [["コピー", () => copyText(value)]]);
            return;
          }
        } catch (e) {}
      }
      canvas.toBlob((blob) => download("camera.jpg", blob));
      stop();
      toast("撮影しました");
    });
    row(p.card, "QR・バーコード読み取り", null, async () => {
      if (!("BarcodeDetector" in window)) {
        toast("この環境では読み取りに対応していません");
        return;
      }
      const detector = new BarcodeDetector();
      for (let i = 0; i < 80; i++) {
        const codes = await detector.detect(video).catch(() => []);
        if (codes.length) {
          stop();
          const value = codes[0].rawValue;
          if (/^https?:/.test(value)) bridge("openTab", { url: value });
          else textPanel("読み取り結果", value);
          return;
        }
        await new Promise((r) => setTimeout(r, 250));
      }
      toast("読み取れませんでした");
    });
    row(p.card, "文字認識・画像検索", null, () => {
      const canvas = document.createElement("canvas");
      canvas.width = video.videoWidth;
      canvas.height = video.videoHeight;
      canvas.getContext("2d").drawImage(video, 0, 0);
      canvas.toBlob(async (blob) => {
        stop();
        const form = new FormData();
        form.append("file", blob, "camera.jpg");
        form.append("OCREngine", "2");
        form.append("language", "jpn");
        try {
          const response = await fetch("https://api.ocr.space/parse/image",
            { method: "POST", body: form,
              headers: { apikey: "helloworld" } });
          const data = await response.json();
          const text = data.ParsedResults
            && data.ParsedResults[0].ParsedText || "";
          textPanel("文字認識", text || "文字が見つかりませんでした");
        } catch (e) {
          toast("文字認識できませんでした");
        }
      }, "image/jpeg", 0.9);
    });
    row(p.card, "色抽出", null, () => {
      const canvas = document.createElement("canvas");
      canvas.width = 1;
      canvas.height = 1;
      const ctx = canvas.getContext("2d");
      ctx.drawImage(video, video.videoWidth / 2, video.videoHeight / 2,
        1, 1, 0, 0, 1, 1);
      const data = ctx.getImageData(0, 0, 1, 1).data;
      const hex = "#" + [...data.slice(0, 3)]
        .map((n) => n.toString(16).padStart(2, "0")).join("");
      textPanel("色抽出", hex, [["コピー", () => copyText(hex)]]);
      stop();
    });
    row(p.card, "閉じる", null, () => { stop(); closePanel(); });
  }
  async function geoPanel() {
    const p = panel("位置情報");
    row(p.card, "現在地を取得中", null, null);
    const options = { enableHighAccuracy: v("geo16") === "高精度",
      timeout: 12000, maximumAge: v("geo16") === "低精度" ? 300000 : 0 };
    navigator.geolocation.getCurrentPosition((pos) => {
      const lat = pos.coords.latitude;
      const lon = pos.coords.longitude;
      const list = store.get("geoHistory", []);
      list.unshift({ lat, lon, time: Date.now() });
      store.set("geoHistory", list.slice(0, 100));
      const panel2 = panel("位置情報");
      row(panel2.card, lat.toFixed(6) + ", " + lon.toFixed(6),
        "精度 " + Math.round(pos.coords.accuracy) + "m", null);
      row(panel2.card, "地図で開く", null, () => bridge("openTab", {
        url: "https://www.google.com/maps?q=" + lat + "," + lon }));
      row(panel2.card, "周辺検索", null, () => bridge("searchText",
        { text: "近くの店" }));
      row(panel2.card, "経路表示", null, () => bridge("openTab", {
        url: "https://www.google.com/maps/dir/?api=1&destination="
          + lat + "," + lon }));
      row(panel2.card, "位置を共有", null,
        () => sharePage("https://www.google.com/maps?q=" + lat + "," + lon,
          "現在地"));
      row(panel2.card, "履歴", list.slice(0, 10).map((x) =>
        new Date(x.time).toLocaleString() + " " + x.lat.toFixed(4)
        + "," + x.lon.toFixed(4)).join("\n"), null);
      if (on("geo11")) {
        row(panel2.card, "連動情報",
          "タイムゾーン " + Intl.DateTimeFormat().resolvedOptions().timeZone
          + "\n言語 " + navigator.language
          + "\n通貨 JPY", null);
        fetch("https://api.open-meteo.com/v1/forecast?latitude=" + lat
          + "&longitude=" + lon + "&current=temperature_2m,weather_code")
          .then((r) => r.json()).then((data) => {
            row(panel2.card, "天気",
              data.current.temperature_2m + "℃", null);
          }).catch(() => {});
      }
    }, (error) => {
      row(p.card, "取得できませんでした", error.message, null);
    }, options);
    if (on("geo08")) {
      navigator.geolocation.watchPosition((pos) => {
        const saved = store.get("geofence", null);
        if (!saved) {
          store.set("geofence", { lat: pos.coords.latitude,
            lon: pos.coords.longitude });
          return;
        }
        const distance = Math.hypot(
          (pos.coords.latitude - saved.lat) * 111000,
          (pos.coords.longitude - saved.lon) * 91000);
        if (distance > 500) {
          bridge("notify", { title: "ジオフェンス",
            message: Math.round(distance) + "m移動しました" });
          store.set("geofence", { lat: pos.coords.latitude,
            lon: pos.coords.longitude });
        }
      });
    }
  }
  async function aiPanel(kind) {
    const selection = getSelection().toString().trim();
    const target = v("aix01");
    let text = target === "選択文" && selection ? selection : mainText();
    if (kind === "aix03") {
      const question = await ask("AI質問応答", "");
      if (!question) return;
      const terms = question.toLowerCase().match(/[\p{L}\p{N}]{2,}/gu) || [];
      const ranked = sentences(text).map((s) => ({
        s, score: terms.reduce((sum, term) =>
          sum + (s.toLowerCase().includes(term) ? 1 : 0), 0)
      })).sort((a, b) => b.score - a.score).slice(0, 4);
      textPanel("AI質問応答", ranked.length && ranked[0].score
        ? ranked.map((x) => x.s).join("\n")
        : "ページ内に答えが見つかりませんでした。\n" + summarize(text, 3));
      return;
    }
    if (kind === "aix04") {
      const input = await ask("AI文章作成", selection || "", "area");
      if (input == null) return;
      let output = input.replace(/\s+/g, " ").trim();
      if (v("aix04") === "文章校正") {
        output = output.replace(/です。です。/g, "です。")
          .replace(/、、/g, "、").replace(/。+/g, "。");
      } else if (v("aix04") === "返信文生成") {
        output = "ありがとうございます。\n" + output
          + "\nよろしくお願いいたします。";
      } else {
        output = output + "\n\n" + summarize(text, 3);
      }
      textPanel("AI文章作成", output,
        [["コピー", () => copyText(output)]]);
      return;
    }
    if (kind === "aix07") {
      if (v("aix07") === "コード") {
        const code = [...document.querySelectorAll("pre,code")]
          .map((n) => n.textContent).join("\n").slice(0, 5000);
        textPanel("コード説明", code
          ? "行数 " + code.split("\n").length + "\n関数・定義 "
            + (code.match(/function|=>|class /g) || []).length
            + "件\n\n" + code.slice(0, 2500)
          : "コードが見つかりませんでした");
      } else if (v("aix07") === "画像") {
        const images = [...document.images].slice(0, 20).map((img) =>
          (img.alt || "画像") + " " + img.naturalWidth + "x"
          + img.naturalHeight);
        textPanel("画像説明", images.join("\n") || "画像がありません");
      } else {
        const tables = [...document.querySelectorAll("table")];
        textPanel("グラフ・表説明", tables.length
          ? tables.map((table, i) => "表" + (i + 1) + ": "
            + table.rows.length + "行").join("\n")
          : "表が見つかりませんでした");
      }
      return;
    }
    if (kind === "aix11") {
      bridge("aiOrganize", { mode: v("aix11") });
      textPanel("AI整理提案", v("aix11") + "の提案を作成しました。\n"
        + keywords(text, 12));
      return;
    }
    if (kind === "aix17") {
      const mode = v("aix17");
      let output = "";
      if (mode === "表抽出") {
        output = [...document.querySelectorAll("table")].map((table) =>
          [...table.rows].map((tr) => [...tr.cells]
            .map((td) => td.textContent.trim()).join("\t")).join("\n"))
          .join("\n\n");
      } else if (mode === "キーワード抽出") {
        output = keywords(text, 30);
      } else if (mode === "感情分析") {
        const positive = (text.match(/良い|嬉しい|成功|最高|好き|good|great|love/gi) || []).length;
        const negative = (text.match(/悪い|失敗|最悪|嫌い|問題|bad|fail|hate/gi) || []).length;
        output = "ポジティブ " + positive + "\nネガティブ " + negative
          + "\n判定 " + (positive > negative ? "前向き"
            : negative > positive ? "後ろ向き" : "中立");
      } else {
        output = summarize(text, 6);
      }
      textPanel("AI抽出・分析", output || "抽出できませんでした",
        [["コピー", () => copyText(output)],
         ["保存", () => download("ai.txt", output)]]);
      return;
    }
    if (target === "音声" || target === "会議") {
      speak(summarize(text, 5));
    }
    textPanel("AI要約", summarize(text, 6),
      [["コピー", () => copyText(summarize(text, 6))],
       ["読み上げ", () => speak(summarize(text, 6))]]);
  }
  const NATIVE_ACTIONS = new Set(["recentClosed", "sitePermissions", "pw06",
    "pw10", "exportImportBookmarks", "voiceSearch", "findInPage", "sea19",
    "panel16", "sidebarAddPanel", "sidebarKeyboardShortcut",
    "sidebarBackupLayout", "win06", "win07", "split05", "wsx05", "wsx07",
    "downloadsList", "downloadResume", "file04", "clearCache", "data210",
    "data218", "fileSync", "sync03", "sync19", "net17", "notify06",
    "notify16", "shot11", "shot15", "wid19", "pwa02", "savePDF",
    "print01", "print15", "print17", "openPdf", "openDownloads",
    "openStore", "openSettings", "newTab", "closeTab", "duplicateTab",
    "undoCloseTab", "pinTab", "privateTab", "containerTab", "workspace",
    "splitToggle", "fullscreen", "installPwa", "addHome", "bookmark",
    "reload", "back", "forward", "stop", "homePage", "ftpOpen",
    "extensions", "userscripts", "historyList", "bookmarkList",
    "readingList", "tabList", "tabSearch", "gestureDraw"]);
  async function runAction(key, arg) {
    const selection = getSelection().toString().trim();
    switch (key) {
      case "readerMode": readerMode(); return;
      case "translatePage": await translatePage(); return;
      case "restoreOriginal": restoreOriginal(); return;
      case "lang02": {
        const text = selection || mainText().slice(0, 3000);
        const translated = await translateText(text);
        textPanel("翻訳", translated,
          [["コピー", () => copyText(translated)],
           ["読み上げ", () => speak(translated)],
           ["保存", () => {
             recordHistory("translateHistory", { text: translated });
             toast("保存しました");
           }]]);
        return;
      }
      case "lang13": {
        const word = selection || await ask("辞書", "");
        if (!word) return;
        try {
          const response = await fetch(
            "https://api.dictionaryapi.dev/api/v2/entries/en/"
            + encodeURIComponent(word.split(/\s+/)[0]));
          const data = await response.json();
          const meanings = data[0] && data[0].meanings || [];
          textPanel("辞書: " + word, meanings.length
            ? meanings.map((m) => m.partOfSpeech + ": "
              + m.definitions.map((d) => d.definition).join("; ")).join("\n")
            : "見つかりませんでした");
        } catch (e) {
          const translated = await translateText(word, "ja");
          textPanel("辞書: " + word, translated);
        }
        return;
      }
      case "sea07": {
        const img = arg || (document.querySelector("img:hover") || {}).src
          || (document.images[0] || {}).src;
        if (!img) { toast("画像がありません"); return; }
        bridge("openTab", { url: "https://lens.google.com/uploadbyurl?url="
          + encodeURIComponent(img) });
        return;
      }
      case "pictureInPicture": {
        const video = document.querySelector("video");
        if (!video) { toast("動画がありません"); return; }
        try {
          if (document.pictureInPictureElement) {
            await document.exitPictureInPicture();
          } else {
            await video.requestPictureInPicture();
          }
        } catch (e) {
          bridge("pictureInPicture", {});
        }
        return;
      }
      case "tts01":
      case "readAloud": {
        const target = v("tts01");
        let text = target === "選択範囲" && selection ? selection
          : target === "翻訳結果" ? mainText() : mainText();
        speak(text);
        return;
      }
      case "tts07": {
        const p = panel("読み上げ操作");
        row(p.card, "開始", null, () => speak(mainText()));
        row(p.card, "一時停止", null, () => speechSynthesis.pause());
        row(p.card, "再開", null, () => speechSynthesis.resume());
        row(p.card, "停止", null, () => speechSynthesis.cancel());
        return;
      }
      case "img17": {
        const p = panel("ページ画像一覧");
        [...document.images].slice(0, 80).forEach((img) => {
          const item = row(p.card, img.alt || img.src.split("/").pop(),
            img.naturalWidth + "x" + img.naturalHeight, () => {
              const detail = panel("画像");
              const preview = document.createElement("img");
              preview.src = img.src;
              preview.style.cssText = "width:100%;border-radius:12px";
              detail.card.appendChild(preview);
              row(detail.card, "保存", null, () => saveImage(img));
              row(detail.card, "新規タブで開く", null,
                () => bridge("openTab", { url: img.src }));
              row(detail.card, "URLをコピー", null,
                () => copyText(img.src));
            });
          const thumb = document.createElement("img");
          thumb.src = img.src;
          thumb.style.cssText = "width:44px;height:44px;object-fit:cover;"
            + "border-radius:8px;float:right";
          item.prepend(thumb);
        });
        if (!document.images.length) row(p.card, "画像がありません", null, null);
        return;
      }
      case "sharePage": await sharePage(); return;
      case "urlQRCode": qrPanel(); return;
      case "externalAppMenu": {
        const p = panel("外部アプリで開く");
        row(p.card, "外部アプリ", location.href,
          () => bridge("openExternal", { url: location.href }));
        row(p.card, "メール", null, () => {
          location.href = "mailto:?subject=" + encodeURIComponent(document.title)
            + "&body=" + encodeURIComponent(location.href);
        });
        row(p.card, "地図", null, () => bridge("openTab", {
          url: "https://www.google.com/maps/search/"
            + encodeURIComponent(document.title) }));
        row(p.card, "カレンダー", null, () => bridge("openExternal", {
          url: "https://calendar.google.com/calendar/render?action=TEMPLATE&text="
            + encodeURIComponent(document.title) }));
        return;
      }
      case "share213": {
        const history = store.get("clipHistory", []);
        const p = panel("クリップボード履歴");
        if (!history.length) row(p.card, "履歴がありません", null, null);
        history.forEach((item) => row(p.card, item.text,
          new Date(item.time).toLocaleString(),
          () => copyText(item.text)));
        row(p.card, "現在のクリップボードを追加", null, async () => {
          const text = await navigator.clipboard.readText().catch(() => "");
          if (text) {
            recordHistory("clipHistory", { text });
            toast("追加しました");
          }
        });
        return;
      }
      case "sharex11": {
        const history = store.get("shareHistory", []);
        const p = panel("共有履歴");
        if (!history.length) row(p.card, "履歴がありません", null, null);
        history.forEach((item) => row(p.card, item.title || item.url,
          item.url, () => sharePage(item.url, item.title)));
        return;
      }
      case "data201": await siteDataPanel(); return;
      case "data202": {
        const p = panel("データ削除");
        row(p.card, "このサイトのデータ", location.origin,
          () => siteDataPanel());
        row(p.card, "履歴", null, () => bridge("clearHistory", {}));
        row(p.card, "ブックマーク", null,
          () => bridge("clearBookmarks", {}));
        row(p.card, "キャッシュ", null, () => bridge("clearCache", {}));
        row(p.card, "Cookie", null, () => bridge("clearCookies", {}));
        row(p.card, "すべて", null, async () => {
          if (await confirmPanel("データ削除", "すべて削除しますか？")) {
            bridge("clearAllData", {});
          }
        });
        return;
      }
      case "off10": {
        const pages = store.get("offlinePages", []);
        const p = panel("オフライン管理");
        row(p.card, "保存件数", pages.length + "件", null);
        pages.forEach((page, index) => {
          row(p.card, page.title || page.name,
            Math.round((page.size || 0) / 1024) + " KB "
            + new Date(page.time).toLocaleString(), async () => {
              const action = await choose(page.title || page.name, [
                { label: "開く" }, { label: "更新" },
                { label: "共有" }, { label: "削除" }]);
              if (action === 0) bridge("openTab", { url: page.url });
              if (action === 1) bridge("openTab", { url: page.url });
              if (action === 2) sharePage(page.url, page.title);
              if (action === 3) {
                pages.splice(index, 1);
                store.set("offlinePages", pages);
                bridge("offlineDelete", { name: page.name });
                toast("削除しました");
              }
            });
        });
        row(p.card, "このページを保存", null, saveOffline);
        return;
      }
      case "offlineSave": await saveOffline(); return;
      case "macro01": {
        const macros = store.get("macros", []);
        const p = panel("マクロ");
        row(p.card, macroRecording ? "記録を停止" : "記録を開始", null,
          async () => {
            if (macroRecording) {
              macroRecording = false;
              const name = await ask("マクロ名", "マクロ" + (macros.length + 1));
              if (name) {
                macros.push({ name, events: macroEvents,
                  timing: v("macro06"), operation: v("macro10"),
                  condition: v("macro17") });
                store.set("macros", macros);
                bridge("macroSave", { macros });
                toast("保存しました");
              }
              macroEvents = [];
            } else {
              macroRecording = true;
              macroEvents = [];
              closePanel();
              toast("マクロ記録中");
            }
          });
        macros.forEach((macro, index) => {
          row(p.card, macro.name, macro.events.length + "操作", async () => {
            const action = await choose(macro.name, [
              { label: "再生" }, { label: "名前変更" }, { label: "削除" }]);
            if (action === 0) {
              const repeat = on("macro17")
                && String(v("macro17")).includes("繰り返し") ? 3 : 1;
              for (let i = 0; i < repeat; i++) {
                await replayMacro(macro.events);
              }
            }
            if (action === 1) {
              const name = await ask("マクロ名", macro.name);
              if (name) { macro.name = name; store.set("macros", macros); }
            }
            if (action === 2) {
              macros.splice(index, 1);
              store.set("macros", macros);
            }
          });
        });
        return;
      }
      case "notify12": {
        const history = store.get("notifyHistory", []);
        const p = panel("通知履歴");
        row(p.card, "件数", history.length + "件", null);
        history.forEach((item) => row(p.card, item.title,
          item.message + " " + new Date(item.time).toLocaleString(), null));
        row(p.card, "検索", null, async () => {
          const query = await ask("通知履歴検索", "");
          if (query) {
            textPanel("検索結果", history.filter((x) =>
              (x.title + x.message).includes(query))
              .map((x) => x.title + ": " + x.message).join("\n")
              || "見つかりませんでした");
          }
        });
        row(p.card, "すべて削除", null, () => {
          store.set("notifyHistory", []);
          toast("削除しました");
        });
        return;
      }
      case "pageInfo": {
        const cert = location.protocol === "https:" ? "HTTPS" : "HTTP";
        textPanel("ページ情報", [
          "タイトル: " + document.title,
          "URL: " + location.href,
          "接続: " + cert,
          "文字コード: " + document.characterSet,
          "言語: " + document.documentElement.lang,
          "更新: " + document.lastModified,
          "Cookie: " + (document.cookie ? "あり" : "なし"),
          "Service Worker: " + (pwaInfo && pwaInfo.hasServiceWorker
            ? "あり" : "なし"),
          "PWA manifest: " + (pwaInfo && pwaInfo.manifestUrl || "なし")
        ].join("\n"));
        return;
      }
      case "viewSource": {
        try {
          const response = await fetch(location.href);
          const text = await response.text();
          textPanel("ページソース", text.slice(0, 30000),
            [["コピー", () => copyText(text)],
             ["保存", () => download("source.html", text, "text/html")]]);
        } catch (e) {
          bridge("openTab", { url: "view-source:" + location.href });
        }
        return;
      }
      case "consoleLog": {
        textPanel("コンソールログ", consoleLog.map((x) =>
          "[" + x.level + "] " + x.text).join("\n") || "ログがありません",
          [["コピー", () => copyText(consoleLog.map((x) =>
            x.level + " " + x.text).join("\n"))],
           ["削除", () => { consoleLog = []; store.set("consoleLog", []); }]]);
        return;
      }
      case "dev05": {
        const p = panel("検査");
        row(p.card, "DOM", document.querySelectorAll("*").length + "要素",
          () => textPanel("DOM", document.documentElement.outerHTML
            .slice(0, 30000)));
        row(p.card, "CSS変数", null, () => {
          const style = getComputedStyle(document.documentElement);
          const vars = [];
          for (let i = 0; i < style.length; i++) {
            const name = style[i];
            if (name.startsWith("--")) vars.push(name + ": "
              + style.getPropertyValue(name));
          }
          textPanel("CSS変数", vars.join("\n") || "ありません");
        });
        row(p.card, "ストレージ", null, siteDataPanel);
        row(p.card, "Cookie", document.cookie || "なし", null);
        row(p.card, "ネットワークログ", null, () => {
          const resources = performance.getEntriesByType("resource")
            .map((r) => Math.round(r.duration) + "ms " + r.name);
          textPanel("ネットワークログ",
            netLog.map((x) => x.status + " " + x.ms + "ms " + x.url)
              .concat(resources).join("\n") || "ログがありません");
        });
        row(p.card, "計測", null, metricsPanel);
        row(p.card, "アクセシビリティ検査", null, () => {
          const issues = [];
          document.querySelectorAll("img:not([alt])").forEach(() =>
            issues.push("altのない画像"));
          document.querySelectorAll("a").forEach((a) => {
            if (!a.textContent.trim() && !a.getAttribute("aria-label")) {
              issues.push("名前のないリンク");
            }
          });
          document.querySelectorAll("input").forEach((input) => {
            if (!input.labels || !input.labels.length) {
              issues.push("ラベルのない入力欄");
            }
          });
          if (!document.documentElement.lang) issues.push("lang属性なし");
          textPanel("アクセシビリティ検査",
            issues.length ? [...new Set(issues)].join("\n")
              + "\n合計 " + issues.length + "件" : "問題は見つかりませんでした");
        });
        return;
      }
      case "aix01":
      case "aix03":
      case "aix04":
      case "aix07":
      case "aix11":
      case "aix17": await aiPanel(key); return;
      case "geo02": await geoPanel(); return;
      case "pay04": {
        const history = store.get("payHistory", []);
        const p = panel("決済・購入履歴");
        if (!history.length) row(p.card, "履歴がありません", null, null);
        history.forEach((item) => row(p.card, item.title || item.url,
          new Date(item.time).toLocaleString(), null));
        return;
      }
      case "pwa07": {
        const info = pwaInfo || await reportPwa();
        await sharePage(info.manifest && info.manifest.start_url
          ? new URL(info.manifest.start_url, info.manifestUrl).href
          : location.href, info.manifest && info.manifest.name);
        return;
      }
      case "media218": {
        const allow = store.get("autoplayAllow", []);
        const p = panel("自動再生の許可サイト");
        row(p.card, location.hostname,
          allow.includes(location.hostname) ? "許可中" : "未許可", () => {
            const next = allow.includes(location.hostname)
              ? allow.filter((x) => x !== location.hostname)
              : [...allow, location.hostname];
            store.set("autoplayAllow", next);
            toast("保存しました");
            closePanel();
          });
        allow.forEach((host) => row(p.card, host, null, null));
        return;
      }
      case "audio12": {
        const p = panel("音声メモ");
        let recorder = null;
        let chunks = [];
        row(p.card, "録音開始", null, async () => {
          const stream = await navigator.mediaDevices
            .getUserMedia({ audio: true });
          recorder = new MediaRecorder(stream);
          chunks = [];
          recorder.ondataavailable = (e) => chunks.push(e.data);
          recorder.onstop = () => {
            stream.getTracks().forEach((t) => t.stop());
            download("memo.webm", new Blob(chunks, { type: "audio/webm" }));
          };
          recorder.start();
          toast("録音中");
        });
        row(p.card, "停止して保存", null, () => {
          if (recorder) recorder.stop();
        });
        row(p.card, "音声コマンド", null, () => voiceCommand());
        return;
      }
      case "gestureTest": {
        const p = panel("ジェスチャ動作テスト");
        const area = document.createElement("div");
        area.textContent = "ここでスワイプ・描画してください";
        area.style.cssText = "height:180px;border:1px dashed #999;"
          + "border-radius:12px;display:flex;align-items:center;"
          + "justify-content:center;touch-action:none";
        p.card.appendChild(area);
        let start = null;
        area.addEventListener("pointerdown", (e) => {
          start = { x: e.clientX, y: e.clientY };
        });
        area.addEventListener("pointerup", (e) => {
          if (!start) return;
          const dx = e.clientX - start.x;
          const dy = e.clientY - start.y;
          area.textContent = Math.abs(dx) > Math.abs(dy)
            ? (dx > 0 ? "右スワイプ" : "左スワイプ")
            : (dy > 0 ? "下スワイプ" : "上スワイプ");
          if (on("gestureVibration") && navigator.vibrate) {
            navigator.vibrate(30);
          }
        });
        return;
      }
      case "copyLink": {
        const format = v("share205");
        let text = location.href;
        if (format === "テキスト") text = document.title + " " + location.href;
        if (format === "引用") text = selection || mainText().slice(0, 300);
        if (format === "Markdown") {
          text = "[" + document.title + "](" + location.href + ")";
        }
        if (format === "HTML") {
          text = "<a href=\"" + location.href + "\">"
            + esc(document.title) + "</a>";
        }
        await copyText(text);
        recordHistory("clipHistory", { text });
        return;
      }
      case "findInPage": bridge("findInPage", {}); return;
      default:
        if (NATIVE_ACTIONS.has(key)) {
          bridge("featureAction", { key, url: location.href,
            title: document.title });
        } else {
          bridge("featureAction", { key, url: location.href,
            title: document.title });
        }
    }
  }
  function voiceCommand() {
    const Recognition = window.SpeechRecognition
      || window.webkitSpeechRecognition;
    if (!Recognition) {
      bridge("voiceSearch", {});
      return;
    }
    const recognition = new Recognition();
    recognition.lang = "ja-JP";
    recognition.onresult = (event) => {
      const text = event.results[0][0].transcript;
      if (/戻/.test(text)) history.back();
      else if (/進/.test(text)) history.forward();
      else if (/再読み込み|更新/.test(text)) location.reload();
      else if (/閉じ/.test(text)) bridge("closeTab", {});
      else if (/翻訳/.test(text)) translatePage();
      else if (/読み上げ/.test(text)) speak(mainText());
      else bridge("searchText", { text });
    };
    recognition.onerror = () => toast("音声を認識できませんでした");
    recognition.start();
    toast("話してください");
  }
  function applyOverlays() {
    floatingButton("baccus-reader-button", "リーダー", 132,
      () => readerMode());
    const bar = floatingButton("baccus-translate-bar", "翻訳", 84,
      () => translatePage());
    bar.style.right = "auto";
    bar.style.left = "14px";
    if (on("anim08")) {
      let indicator = document.getElementById("baccus-loading");
      if (!indicator) {
        indicator = document.createElement("div");
        indicator.id = "baccus-loading";
        indicator.style.cssText = "position:fixed;top:0;left:0;height:3px;"
          + "z-index:2147483646;background:" + accent() + ";width:30%;"
          + "transition:width .4s";
        document.documentElement.appendChild(indicator);
        setTimeout(() => { indicator.style.width = "100%"; }, 100);
        setTimeout(() => indicator.remove(), 900);
      }
    }
    if (on("dev09") || on("game02") || on("memoryMeter")) {
      let meter = document.getElementById("baccus-meter");
      if (!meter) {
        meter = document.createElement("div");
        meter.id = "baccus-meter";
        meter.style.cssText = "position:fixed;left:10px;top:10px;"
          + "z-index:2147483645;background:rgba(0,0,0,.72);color:#fff;"
          + "border-radius:10px;padding:7px 10px;font:12px monospace";
        document.body.appendChild(meter);
        let frames = 0;
        let last = performance.now();
        const loop = () => {
          frames++;
          const now = performance.now();
          if (now - last >= 1000) {
            const memory = performance.memory
              ? Math.round(performance.memory.usedJSHeapSize / 1048576)
                + "MB" : "";
            meter.textContent = frames + " FPS " + memory;
            frames = 0;
            last = now;
          }
          if (document.getElementById("baccus-meter")) {
            requestAnimationFrame(loop);
          }
        };
        requestAnimationFrame(loop);
      }
    } else {
      const meter = document.getElementById("baccus-meter");
      if (meter) meter.remove();
    }
    if (on("game15")) {
      let chat = document.getElementById("baccus-game-chat");
      if (!chat) {
        chat = document.createElement("div");
        chat.id = "baccus-game-chat";
        chat.style.cssText = "position:fixed;right:10px;top:10px;width:240px;"
          + "z-index:2147483645;background:rgba(255,255,255,.92);"
          + "border-radius:12px;padding:10px;font:13px sans-serif";
        chat.innerHTML = "<b>ゲームチャット</b><div id='baccus-chat-log' "
          + "style='max-height:160px;overflow:auto;margin:8px 0'></div>"
          + "<input id='baccus-chat-input' placeholder='メッセージ' "
          + "style='width:100%;box-sizing:border-box;padding:7px'>";
        document.body.appendChild(chat);
        const input = chat.querySelector("input");
        input.addEventListener("keydown", (event) => {
          if (event.key !== "Enter" || !input.value.trim()) return;
          const log = chat.querySelector("#baccus-chat-log");
          const line = document.createElement("div");
          line.textContent = input.value;
          log.appendChild(line);
          recordHistory("gameChat", { text: input.value });
          input.value = "";
        });
      }
    }
    if (on("pay06")) {
      let assist = document.getElementById("baccus-shop");
      const price = (document.body.innerText.match(/[¥￥$][\d,]+/) || [])[0];
      if (!assist && price) {
        assist = document.createElement("button");
        assist.id = "baccus-shop";
        assist.textContent = "買い物支援 " + price;
        assist.style.cssText = "position:fixed;left:14px;bottom:132px;"
          + "z-index:2147483645;border:0;border-radius:999px;background:#fff;"
          + "box-shadow:0 4px 18px rgba(0,0,0,.2);padding:9px 13px;cursor:pointer";
        assist.addEventListener("click", async () => {
          const p = panel("買い物支援");
          row(p.card, "価格", price, null);
          row(p.card, "価格比較", null, () => bridge("searchText",
            { text: document.title + " 価格比較" }));
          row(p.card, "クーポン検索", null, () => bridge("searchText",
            { text: location.hostname + " クーポン" }));
          row(p.card, "送料・返品", null, () => {
            const text = document.body.innerText;
            const lines = text.split("\n").filter((line) =>
              /送料|返品|ポイント/.test(line)).slice(0, 12);
            textPanel("送料・返品・ポイント",
              lines.join("\n") || "ページ内に情報がありません");
          });
          try {
            const response = await fetch(
              "https://api.frankfurter.app/latest?from=USD&to=JPY");
            const data = await response.json();
            row(p.card, "通貨換算", "1 USD = " + data.rates.JPY + " JPY", null);
          } catch (e) {}
        });
        document.body.appendChild(assist);
      }
    }
    if (on("input01") && !window.__baccusAutofocus) {
      window.__baccusAutofocus = true;
      const target = v("input01") === "検索欄"
        ? document.querySelector("input[type=search],input[name=q]")
        : document.querySelector("input[type=text],input[type=search]");
      if (target) setTimeout(() => target.focus(), 300);
    }
    if (on("sea08")) {
      const search = document.querySelector(
        "link[rel=search][type='application/opensearchdescription+xml']");
      if (search && !document.getElementById("baccus-site-search")) {
        const button = floatingButton("baccus-site-search",
          "サイト内検索", 180, async () => {
            const query = await ask("サイト内検索", "");
            if (query) {
              bridge("searchText",
                { text: "site:" + location.hostname + " " + query });
            }
          });
        button.style.display = "flex";
      }
    }
  }

  function extraBar(id, text) {
    let bar = document.getElementById(id);
    if (!bar) {
      bar = document.createElement("div");
      bar.id = id;
      bar.style.cssText = "position:fixed;left:12px;right:12px;z-index:2147483645;background:rgba(255,255,255,.94);color:#15141a;border:1px solid #d8d8de;border-radius:14px;padding:8px 12px;font:13px -apple-system,sans-serif;box-shadow:0 6px 24px rgba(0,0,0,.14);display:flex;gap:8px;align-items:center;overflow:auto;white-space:nowrap";
      document.body.appendChild(bar);
    }
    bar.textContent = text;
    return bar;
  }
  function applyExtraFeatures() {
    if (!document.body) return;
    const root = document.documentElement;
    root.style.setProperty("--baccus-safe-area", num("safeAreaPadding", 0) + "px");
    document.body.style.paddingBottom = on("bottomTabBar")
      ? "calc(54px + " + num("safeAreaPadding", 0) + "px)" : "";
    if (on("autoHideBars")) {
      let lastY = scrollY;
      addEventListener("scroll", () => {
        const bar = document.getElementById("baccus-bookmark-bar");
        if (bar) bar.style.transform = scrollY > lastY && scrollY > 120
          ? "translateY(80px)" : "";
        lastY = scrollY;
      }, { passive: true });
    }
    root.dataset.baccus_tab_list = on("tabListBar") ? "list" : "grid";
    if (on("containerTabs")) bridge("featureAction", { key: "containerTab" });
    if (on("drawingGestures")) {
      floatingButton("baccus-drawing-gesture", "描画", 324,
        () => bridge("featureAction", { key: "gestureDraw" })).style.display = "flex";
    }
    if (on("twoFingerNewTab") || on("pinchTextZoom") || on("doubleTapZoom")
        || on("mouseGestureAssign") || on("rockerGestures")
        || on("swipeUpTabGrid")) {
      let touches = 0, pinch = 0, lastTap = 0, mouseDown = null, rocker = [];
      addEventListener("touchstart", (event) => {
        touches = event.touches.length;
        if (touches === 2) pinch = Math.hypot(
          event.touches[0].clientX - event.touches[1].clientX,
          event.touches[0].clientY - event.touches[1].clientY);
      }, { passive: true });
      addEventListener("touchend", (event) => {
        if (on("gestureConflictGuard")
            && event.target.closest("input,textarea,select,button,a")) return;
        const mode = v("twoFingerNewTab");
        if (touches === 2 && (mode === "2本指で新規タブ" || mode === "両方")) {
          bridge("openTab", { url: "home://page" });
        }
        if (touches === 3 && (mode === "3本指でタブを閉じる" || mode === "両方")) {
          bridge("closeTab", {});
        }
        const now = Date.now();
        if (now - lastTap < num("indev14", 300)) {
          const action = v("doubleTapZoom");
          if (action === "最上部へ") scrollTo({ top: 0, behavior: "smooth" });
          else if (action === "再読み込み") location.reload();
          else if (action === "拡大／縮小") {
            document.body.style.zoom = document.body.style.zoom === "1.25" ? "" : "1.25";
          }
        }
        lastTap = now;
      }, { passive: true });
      addEventListener("touchmove", (event) => {
        if (event.touches.length !== 2 || !pinch) return;
        const dist = Math.hypot(
          event.touches[0].clientX - event.touches[1].clientX,
          event.touches[0].clientY - event.touches[1].clientY);
        const delta = dist - pinch;
        if (Math.abs(delta) < 60) return;
        const action = v("pinchTextZoom");
        if (action === "文字サイズ変更") {
          const size = parseFloat(getComputedStyle(document.body).fontSize) || 16;
          document.body.style.fontSize = Math.max(10, Math.min(32, size + (delta > 0 ? 1 : -1))) + "px";
        } else if (action === "タブ一覧") bridge("showSidebar", {});
        else if (action === "タブを閉じる" && delta < 0) bridge("closeTab", {});
        pinch = dist;
      }, { passive: true });
      let touchY = null;
      addEventListener("touchstart", (event) => { touchY = event.touches[0].clientY; }, { passive: true });
      addEventListener("touchend", (event) => {
        if (!on("swipeUpTabGrid") || touchY == null) return;
        const y = event.changedTouches[0].clientY;
        if (touchY - y > 120 && touchY > innerHeight - 80) bridge("showSidebar", {});
        touchY = null;
      }, { passive: true });
      addEventListener("mousedown", (event) => {
        if (event.button === 2) mouseDown = { x: event.clientX, y: event.clientY };
        if (on("rockerGestures") && (event.button === 0 || event.button === 2)) {
          rocker.push(event.button);
          if (rocker.join(",") === "2,0") history.back();
          if (rocker.join(",") === "0,2") history.forward();
          setTimeout(() => { rocker = []; }, 500);
        }
      });
      addEventListener("mouseup", (event) => {
        if (!mouseDown || event.button !== 2) return;
        const dx = event.clientX - mouseDown.x;
        const dy = event.clientY - mouseDown.y;
        if (Math.abs(dx) > 60 || Math.abs(dy) > 60) {
          if (Math.abs(dx) > Math.abs(dy)) {
            if (dx > 0) history.forward(); else history.back();
          } else if (dy > 0) location.reload(); else scrollTo({ top: 0 });
          if (v("mouseGestureAssign") === "軌跡表示") toast("マウスジェスチャ");
        }
        mouseDown = null;
      });
      addEventListener("contextmenu", (event) => {
        if (mouseDown) event.preventDefault();
      });
    }
    if (on("sec16")) bridge("featureAction", { key: "net17" });
    if (on("bookmarkBar")) {
      const bar = extraBar("baccus-bookmark-bar", "");
      bar.style.bottom = "12px";
      const bookmarks = store.get("bookmarkBarItems", []);
      bar.textContent = "";
      const add = document.createElement("button");
      add.textContent = "ブックマーク追加";
      add.onclick = () => {
        const next = [{ title: document.title, url: location.href }, ...bookmarks].slice(0, 30);
        store.set("bookmarkBarItems", next);
        applyExtraFeatures();
      };
      bar.appendChild(add);
      for (const item of bookmarks) {
        const link = document.createElement("a");
        link.href = item.url;
        link.textContent = item.title || item.url;
        bar.appendChild(link);
      }
    }
    root.dataset.baccus_bookmark_folders = v("bookmarkFolders") || "";
    root.dataset.baccus_history_search = on("historySearch") ? "on" : "off";
    if (location.href.includes("/home.html") || location.protocol === "home:") {
      const mode = v("speedDial");
      const count = Math.max(1, Math.round(num("start203", 8)));
      const items = v("start204");
      if (mode !== "オフ" || items !== "オフ") {
        const bar = extraBar("baccus-start-extra", "");
        bar.style.top = "12px";
        const historyItems = store.get("recentPages", []).slice(0, count);
        bar.textContent = [mode, items, ...historyItems.map((x) => x.title || x.url)]
          .filter(Boolean).join(" / ");
      }
    }
    const recent = store.get("recentPages", []).filter((x) => x.url !== location.href);
    recent.unshift({ title: document.title, url: location.href, time: Date.now() });
    store.set("recentPages", recent.slice(0, 50));
    if (on("domainHighlight")) {
      document.querySelectorAll("a[href]").forEach((a) => {
        try {
          if (new URL(a.href).hostname === location.hostname) a.style.fontWeight = "700";
        } catch (e) {}
      });
    }
    root.dataset.baccus_search_suggest = v("sea01") || "";
    if (on("sea09")) {
      document.querySelectorAll("form").forEach((form) => { form.target = "_blank"; });
    }
    root.dataset.baccus_find_options = v("sea11") || "";
    if (on("lang20")) {
      document.querySelectorAll("input[type=search]").forEach((input) => {
        input.addEventListener("compositionstart", () => { input.dataset.composing = "1"; });
        input.addEventListener("compositionend", () => { delete input.dataset.composing; });
        input.addEventListener("keydown", (event) => {
          if (input.dataset.composing && event.key === "Enter") event.preventDefault();
        });
      });
    }
    root.dataset.baccus_icon_style = v("iconStyle") || "";
    const panelWidth = num("panel03", 72);
    root.style.setProperty("--baccus-panel-width", panelWidth + "px");
    root.style.setProperty("--baccus-panel-icon", num("panel12", 40) + "px");
    root.style.setProperty("--baccus-sidebar-opacity", String(num("side18", 100) / 100));
    root.style.setProperty("--baccus-sidebar-zoom", String(num("sidebarPanelZoom", 100) / 100));
    root.dataset.baccus_panel_position = v("panel02") || "";
    root.dataset.baccus_panel = v("panel04") || "";
    root.dataset.baccus_panel_pinned = on("panel14") ? "on" : "off";
    root.dataset.baccus_sidebar_mode = v("side01") || "";
    root.dataset.baccus_sidebar_edge = v("sidebarEdgeHandle") || "";
    root.dataset.baccus_sidebar_resize = on("sidebarDragResize") ? "on" : "off";
    root.dataset.baccus_sidebar_overlay = v("sidebarOverlayMode") || "";
    root.dataset.baccus_sidebar_labels = v("sidebarLabelShow") || "";
    root.dataset.baccus_sidebar_reorder = on("sidebarReorder") ? "on" : "off";
    root.dataset.baccus_sidebar_hover_delay = String(num("sidebarHoverDelay", 300));
    root.dataset.baccus_sidebar_gesture = v("sidebarGestureAssign") || "";
    root.dataset.baccus_sidebar_desktop_ua = on("sidebarPanelDesktopUa") ? "on" : "off";
    if (on("side04")) {
      floatingButton("baccus-sidebar-search", "検索", 372,
        () => bridge("featureAction", { key: "tabSearch" })).style.display = "flex";
    }
    if (on("panel19")) {
      const bar = extraBar("baccus-status-bar", "");
      bar.style.top = "12px";
      bar.textContent = v("panel19") === "時計表示"
        ? new Date().toLocaleTimeString("ja-JP", { hour: "2-digit", minute: "2-digit" })
        : location.hostname;
      if (v("panel19") === "ステータスバー非表示") bar.style.display = "none";
    }
    root.dataset.baccus_split_layout = v("win01") || "";
    if (on("win01")) bridge("toggleSplit", {});
    if (on("win04")) bridge("openSplit", { url: location.href });
    if (on("win12") && innerWidth > innerHeight) {
      document.body.style.setProperty("--baccus-landscape", v("win12"));
    }
    if (on("win15")) {
      const originalOpen = window.open;
      window.open = function (url) {
        bridge("openTab", { url: String(url || location.href) });
        return null;
      };
      window.__baccusOriginalOpen = originalOpen;
    }
    if (on("win20")) {
      store.set("windowSize", { width: innerWidth, height: innerHeight });
    }
    root.dataset.baccus_workspace_style = v("wsx01") || "";
    root.dataset.baccus_workspace_reorder = on("wsx08") ? "on" : "off";
    root.dataset.baccus_workspace_pinned = on("wsx09") ? "on" : "off";
    root.dataset.baccus_workspace_data = v("wsx10") || "";
    if (on("wsx14")) bridge("notify", { title: "ワークスペース", message: location.hostname });
    if (on("wsx15")) store.set("workspaceSync", { url: location.href, time: Date.now() });
    if (on("tts17")) {
      const bar = extraBar("baccus-tts-caption", "読み上げ字幕");
      bar.style.bottom = "76px";
    }
    root.dataset.baccus_share_pinned = on("sharex12") ? "on" : "off";
    root.dataset.baccus_file_search = on("file02") ? "on" : "off";
    root.dataset.baccus_file_archive = v("file09") || "";
    root.dataset.baccus_file_preview = on("file11") ? "on" : "off";
    root.dataset.baccus_file_organize = v("file13") || "";
    if (on("file15") || on("file17")) {
      store.set("fileHistory", [{ url: location.href, title: document.title, time: Date.now() },
        ...store.get("fileHistory", [])].slice(0, 50));
    }
    root.dataset.baccus_file_sync = v("file18") || "";
    if (on("sync05")) {
      store.set("sessionTabs", [{ url: location.href, title: document.title }]);
      if (v("sync05") === "復元確認" || v("sync05") === "両方") {
        toast("前回タブを保存しました");
      }
    }
    if (on("net03") || on("net11")) {
      const resources = performance.getEntriesByType("resource");
      const bytes = resources.reduce((sum, r) => sum + (r.transferSize || 0), 0);
      const bar = extraBar("baccus-network-meter", "");
      bar.style.top = "56px";
      bar.textContent = (on("net03") ? "接続 " + resources.length + " " : "")
        + (on("net11") ? "使用量 " + Math.round(bytes / 1024) + "KB" : "");
    }
    root.dataset.baccus_timeout = String(num("net16", 30));
    if (on("net20")) {
      root.dataset.baccus_cookie_policy = v("net20");
      if (v("net20") === "ブロック") {
        try { document.cookie.split(";").forEach((c) => {
          document.cookie = c.split("=")[0].trim() + "=;expires=Thu, 01 Jan 1970 00:00:00 GMT;path=/";
        }); } catch (e) {}
      }
    }
    if (on("off09")) saveOffline();
    if (on("off15")) {
      floatingButton("baccus-offline-share", "共有", 420,
        () => sharePage(location.href, document.title)).style.display = "flex";
    }
    root.dataset.baccus_auto_open_download = on("auto06") ? "on" : "off";
    if (on("auto07")) bridge("aiOrganize", { mode: "ブックマーク整理" });
    if (on("auto09")) {
      if (v("auto09") === "キャッシュ" || v("auto09") === "両方") bridge("clearCache", {});
      if (v("auto09") === "Cookie" || v("auto09") === "両方") bridge("clearCookies", {});
    }
    if (on("auto13") && navigator.getBattery) {
      navigator.getBattery().then((battery) => {
        if (battery.level < 0.2 && !battery.charging) {
          bridge("featureAction", { key: "liteMode" });
        }
      }).catch(() => {});
    }
    if (on("auto14") && performance.memory
        && performance.memory.usedJSHeapSize > performance.memory.jsHeapSizeLimit * 0.8) {
      bridge("featureAction", { key: "tabFreezeMinutes" });
    }
    if (num("auto15", 0) > 0) {
      setTimeout(() => bridge("closeTab", {}), num("auto15", 0) * 60000);
    }
    root.dataset.baccus_long_press_ms = String(num("indev13", 500));
    if (on("notx15")) {
      store.set("notificationBackup", store.get("notificationHistory", []));
    }
    if (on("dev04")) root.dataset.baccus_network_log = "on";
    if (on("devx09")) {
      const issues = document.querySelectorAll("img:not([alt])").length;
      if (issues) toast("アクセシビリティ: altなし画像 " + issues + "件");
    }
    if (on("devx11")) {
      root.dataset.baccus_emulation = v("devx11");
      if (v("devx11") === "デバイス") document.body.style.maxWidth = "430px";
    }
    if (on("devx17")) {
      floatingButton("baccus-page-edit", "編集", 468, async () => {
        const mode = v("devx17");
        if (mode === "DOM編集") document.body.contentEditable = "true";
        else if (mode === "CSS編集") {
          const css = await ask("CSS", "");
          if (css) {
            const style = document.createElement("style");
            style.textContent = css;
            document.head.appendChild(style);
          }
        } else if (mode === "スクリプト実行") {
          const code = await ask("JavaScript", "");
          if (code) Function(code)();
        }
      }).style.display = "flex";
    }
    root.dataset.baccus_capture_format = v("img16") || "PNG";
    root.dataset.baccus_recording = on("shot05") ? "on" : "off";
    root.dataset.baccus_capture_edit = v("shot12") || "";
    root.dataset.baccus_capture_name = on("shot16") ? "auto" : "manual";
    root.dataset.baccus_camera_mode = v("cam01") || "";
    root.dataset.baccus_camera_detect = v("cam09") || "";
    root.dataset.baccus_camera_control = v("cam13") || "";
    if (on("geo01") && navigator.geolocation) {
      navigator.geolocation.getCurrentPosition(() => {}, () => {}, { timeout: 3000 });
    }
    root.dataset.baccus_geo_mode = v("geo03") || "";
    if (on("geo09")) {
      floatingButton("baccus-geo-share", "位置共有", 516, () => {
        navigator.geolocation.getCurrentPosition((pos) => {
          sharePage("https://www.google.com/maps?q="
            + pos.coords.latitude + "," + pos.coords.longitude, "位置情報");
        });
      }).style.display = "flex";
    }
    root.dataset.baccus_search_region = v("geo15") || "";
    root.dataset.baccus_resolution = v("disp04") || "";
    root.style.setProperty("--baccus-refresh-rate", String(num("disp05", 60)));
    root.dataset.baccus_payment_link = v("pay09") || "";
    root.dataset.baccus_invoice_save = v("pay11") || "";
    root.dataset.baccus_subscription = on("pay15") ? "on" : "off";
    root.dataset.baccus_payment_notify = on("pay16") ? "on" : "off";
    root.dataset.baccus_payment_lock = on("pay17") ? "on" : "off";
    root.dataset.baccus_payment_excluded = on("pay18") ? location.hostname : "";
    root.dataset.baccus_service_link = v("extx01") || "";
    root.dataset.baccus_device_link = v("extx09") || "";
    root.dataset.baccus_pdf_tools = v("print11") || "";
    root.dataset.baccus_print_queue = on("print16") ? "on" : "off";
    root.dataset.baccus_print_quality = v("print18") || "";
    if (on("voiceOverLabels")) {
      document.querySelectorAll("button:not([aria-label]),a:not([aria-label])")
        .forEach((node) => {
          const label = node.textContent.trim();
          if (label) node.setAttribute("aria-label", label);
        });
    }
  }
  function applyAutomation() {
    for (const id of timers) clearInterval(id);
    timers.length = 0;
    const reloadMinutes = num("auto04", 0);
    if (reloadMinutes > 0) {
      every(reloadMinutes * 60000, () => location.reload());
    }
    setAutoScroll(on("auto17"));
    if (on("notify01")) every(15000, checkWatch);
    if (on("off12")) {
      setTimeout(saveOffline, 2500);
    }
    if (on("macro06") && v("macro06") === "ページ読み込み時") {
      const macros = store.get("macros", []);
      if (macros.length) setTimeout(() => replayMacro(macros[0].events), 800);
    }
    if (on("lang05")) {
      const pageLang = document.documentElement.lang || "";
      if (!pageLang.startsWith("ja")) {
        if (v("lang05") === "自動翻訳") setTimeout(translatePage, 600);
        else if (v("lang05") === "確認して翻訳") {
          setTimeout(async () => {
            if (await confirmPanel("翻訳", "このページを翻訳しますか？")) {
              translatePage();
            }
          }, 600);
        } else if (v("lang05") === "言語検出のみ") {
          toast("ページ言語: " + (pageLang || "不明"));
        }
      }
    }
    if (on("aix06") || on("trx05")) {
      floatingButton("baccus-ai-translate", "AI翻訳", 228, async () => {
        if (on("trx05")) {
          voiceCommand();
          return;
        }
        const translated = await translateText(mainText().slice(0, 4000));
        textPanel("AI翻訳", summarize(translated, 8) + "\n\n" + translated);
      }).style.display = "flex";
    }
    if (on("audio11")) {
      floatingButton("baccus-voice", "音声", 276, voiceCommand)
        .style.display = "flex";
    }
    if (on("game01")) {
      bridge("gameMode", { enabled: true });
      if (navigator.wakeLock) {
        navigator.wakeLock.request("screen").catch(() => {});
      }
    }
    if (on("disp01") && navigator.mediaDevices
        && navigator.mediaDevices.getDisplayMedia) {
      bridge("externalDisplay", { mode: v("disp01") });
    }
    if (on("disp07")) {
      bridge("displayLink", { mode: v("disp07") });
    }
    if (on("disp08")) {
      document.documentElement.style.setProperty("color-scheme", "dark");
    }
    if (on("win11")) bridge("rotationLock", { enabled: true });
    if (on("panel01")) bridge("showSidebar", {});
    if (on("start214") && v("start214") === "自動追加") {
      bridge("startAutoAdd", { url: location.href, title: document.title });
    }
    if (on("auto16")) bridge("duplicateCheck", { url: location.href });
    if (on("auto05")) bridge("autoGroupTabs", {});
    if (on("wsx03")) bridge("workspaceAutoSwitch", { host: location.hostname });
    if (on("sidebarPerSitePanel")) {
      bridge("sidebarPerSite", { host: location.hostname });
    }
    if (on("sec06") && (v("sec06") === "すべて"
        || v("sec06") === "フィッシング")) {
      const suspicious = /login|verify|secure|account/i.test(location.href)
        && !/google|microsoft|apple|amazon|paypal/i.test(location.hostname);
      if (suspicious) toast("安全警告: ログイン情報を確認してください");
    }
  }
  function apply() {
    if (window.__baccusFeatures) {
      values = Object.assign({}, DEFAULTS, window.__baccusFeatures);
    }
    const root = document.documentElement;
    if (!root) return;
    for (const [key, value] of Object.entries(values)) {
      root.dataset["baccus_" + key] = String(value);
    }
    ensureSvgFilters();
    let style = document.getElementById("baccus-feature-style");
    if (!style) {
      style = document.createElement("style");
      style.id = "baccus-feature-style";
      root.appendChild(style);
    }
    style.textContent = buildCss();
    applyPrivacy();
    registerHandlers();
    const runDom = () => {
      hideCookieBanners();
      applyMedia();
      applyForms();
      applyLinks();
      applyImages();
      applyOverlays();
      applyExtraFeatures();
      applyStartPage();
      reportPwa();
    };
    if (document.body) runDom();
    else document.addEventListener("DOMContentLoaded", runDom, { once: true });
    applyAutomation();
    if (on("dev12")) {
      document.querySelectorAll("script").forEach((s) => s.remove());
    }
    if (on("net04") && v("net04") === "キャッシュ無効化" && window.caches) {
      caches.keys().then((names) =>
        names.forEach((name) => caches.delete(name)));
    }
  }
  window.__baccusRuntime = { apply, run: runAction, values: () => values,
    pwa: () => pwaInfo, reportPwa, toast, panel, speak, translatePage };
  window.__baccusRun = runAction;
  window.__baccusApplyFeatures = function (next) {
    window.__baccusFeatures = next || {};
    apply();
  };
  if (isExt) {
    browser.storage.local.get({ features: {} }).then((stored) => {
      values = Object.assign({}, DEFAULTS, stored.features || {});
      apply();
    }).catch(() => apply());
    browser.storage.onChanged.addListener((changes, area) => {
      if (area === "local" && changes.features) {
        values = Object.assign({}, DEFAULTS, changes.features.newValue || {});
        apply();
      }
    });
    browser.runtime.onMessage.addListener((message) => {
      if (message && message.type === "baccus-run") {
        runAction(message.key, message.arg);
      }
      if (message && message.type === "baccus-pwa") {
        return reportPwa();
      }
      return undefined;
    });
  } else {
    apply();
  }
  document.addEventListener("DOMContentLoaded", () => apply(), { once: true });
  window.addEventListener("load", () => {
    apply();
    if (on("macro06") && v("macro06") === "ページ読み込み時") {
      const macros = store.get("macros", []);
      if (macros.length) replayMacro(macros[0].events);
    }
  });
})();
