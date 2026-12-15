(function () {
  var params = new URLSearchParams(location.search);
  var url = params.get("url") || "";
  var title = document.getElementById("title");
  var message = document.getElementById("message");
  var actions = document.getElementById("actions");
  function addButton(label, handler) {
    var button = document.createElement("button");
    button.textContent = label;
    button.addEventListener("click", handler);
    actions.appendChild(button);
  }
  function copy(text) {
    if (navigator.clipboard) navigator.clipboard.writeText(text);
  }
  if (!url) {
    title.textContent = "Baccus Schemes";
    message.textContent = "ftp://、gopher://、ipfs://、ipns:// のリンクを受け付けます。";
    return;
  }
  var scheme = (url.split(":")[0] || "").toLowerCase();
  title.textContent = scheme.toUpperCase();
  message.textContent = url;
  if (scheme === "ipfs" || scheme === "ipns") {
    var rest = url.substring(scheme.length + 1).replace(/^\/+/, "");
    var gateway = "https://ipfs.io/" + scheme + "/" + rest;
    message.textContent = "ゲートウェイ経由で開きます: " + gateway;
    addButton("ゲートウェイで開く", function () { location.href = gateway; });
    addButton("元のURLをコピー", function () { copy(url); });
    location.href = gateway;
    return;
  }
  message.textContent = url + " はデスクトップ版の拡張機能からは直接接続できません（生ソケットが使えないため）。外部クライアントで開くか、Android / iOS版のFTP・Gopher機能を使ってください。";
  addButton("URLをコピー", function () { copy(url); });
  var link = document.createElement("a");
  link.href = url;
  link.textContent = "外部アプリで開く";
  actions.appendChild(link);
})();
