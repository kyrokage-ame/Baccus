#!/usr/bin/env python3
import json
import re
import pathlib
import shutil
import zipfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
EXT = ROOT / "extensions/framework/desktop-extension"

STYLE_NAMES = {
    "white-compact": "ホワイト・コンパクト",
    "white": "ホワイト",
    "white-top-bar": "ホワイト・上バー",
    "white-square": "ホワイト・スクエア",
    "white-round": "ホワイト・ラウンド",
    "dark-compact": "ダーク・コンパクト",
    "orion": "Orion風",
    "firefox": "Firefox風",
    "cake": "Cake風",
}
ICON_NAMES = {
    "white": "ホワイト",
    "blue": "青",
    "dark": "ダーク",
    "black": "ブラック",
    "mono": "モノクロ",
}

def main():
    features = json.loads((ROOT / "generated/desktop/features.json").read_text())
    themes = []
    for manifest_path in sorted((ROOT / "extensions/themes").glob("*/manifest.json")):
        manifest = json.loads(manifest_path.read_text())
        tokens = json.loads((manifest_path.parent / "theme.json").read_text())
        themes.append({"id": manifest["id"], "name": manifest["name"], **tokens})
    order = ["system", "white", "dark", "black", "blue"]
    themes.sort(key=lambda t: order.index(t["id"].split(".")[1])
                if t["id"].split(".")[1] in order else 99)
    templates_index = json.loads((ROOT / "templates/index.json").read_text())
    styles = []
    for entry in templates_index["styles"]:
        tokens = json.loads((ROOT / "templates" / entry["file"]).read_text())
        styles.append({"id": entry["name"],
                       "name": STYLE_NAMES.get(entry["name"], entry["name"]),
                       **tokens})
    java = (ROOT / "platform/android/src/app/kyrokageame/baccus/FeatureActions.java").read_text()
    menu_src = java.split("public static String titleFor")[0]
    web_menu = [{"category": a, "key": b, "title": c}
                for a, b, c in re.findall(r'\{"([^"]+)", "([^"]+)", "([^"]+)"\}', menu_src)]
    sidebar_actions = list(web_menu)
    seen = {item["key"] for item in sidebar_actions}
    for feature in features:
        if feature.get("type") == "a" and feature["key"] not in seen:
            sidebar_actions.append({"category": feature.get("category", ""),
                                    "key": feature["key"],
                                    "title": feature.get("title", feature["key"])})
            seen.add(feature["key"])
    data = {
        "features": features,
        "webMenu": web_menu,
        "sidebarActions": sidebar_actions,
        "themes": themes,
        "styles": styles,
        "icons": [{"id": k, "name": v} for k, v in ICON_NAMES.items()],
        "templates": [{"name": t["name"], "file": pathlib.Path(t["file"]).name}
                      for t in templates_index["userscripts"]],
        "sidebarItems": [
            {"id": "tabs", "name": "タブ一覧"},
            {"id": "bookmarks", "name": "ブックマーク"},
            {"id": "history", "name": "履歴"},
            {"id": "extensions", "name": "拡張機能"},
            {"id": "downloads", "name": "ダウンロード"},
            {"id": "clock", "name": "時計"},
            {"id": "pdf", "name": "PDFを開く"},
            {"id": "store", "name": "拡張機能ストア"},
            {"id": "userscripts", "name": "ユーザースクリプト"},
            {"id": "settings", "name": "設定"},
        ],
    }
    (EXT / "data.js").write_text(
        "const BACCUS_DATA = " + json.dumps(data, ensure_ascii=False) + ";\n")

    orig_copy = shutil.copy

    def copy_if_changed(src, dst):
        if dst.exists() and src.read_bytes() == dst.read_bytes():
            return
        orig_copy(src, dst)

    shutil.copy = copy_if_changed
    shutil.copy(ROOT / "profile/welcome/welcome.html", EXT / "welcome.html")
    shutil.copy(ROOT / "profile/welcome/welcome.js", EXT / "welcome.js")
    shutil.copy(ROOT / "extensions/framework/convert.js",
                EXT / "convert-shared.js")
    shutil.copy(ROOT / "extensions/framework/baccus-shim.js",
                EXT / "baccus-shim.js")
    shutil.copy(ROOT / "extensions/framework/convert.js",
                ROOT / "platform/desktop/autoconfig/convert-shared.js")
    shutil.copy(EXT / "convert.js",
                ROOT / "platform/desktop/autoconfig/convert.js")
    shutil.copy(ROOT / "platform/android/assets/features-runtime.js",
                EXT / "features-runtime.js")
    shutil.copy(ROOT / "platform/android/assets/home/home.html",
                EXT / "home.html")
    shutil.copy(ROOT / "platform/android/assets/home/home.js",
                EXT / "home.js")
    home_html = (EXT / "home.html").read_text()
    home_html = home_html.replace(
        "header img{width:min(44vw,164px);height:auto}",
        "header img{width:min(34vw,260px);height:auto}")
    if (EXT / "home.html").read_text() != home_html:
        (EXT / "home.html").write_text(home_html)
    shutil.copy(ROOT / "platform/android/assets/home/icon.png",
                EXT / "icon.png")
    shutil.copy(ROOT / "platform/android/assets/home/logo.png",
                EXT / "logo.png")
    for name, text in [("widgets.js", "window.__baccusHomeWidgets=null;\n"),
                       ("theme.js", "window.__baccusTheme=null;\n")]:
        target = EXT / name
        if not target.exists() or target.read_text() != text:
            target.write_text(text)
    for variant in ICON_NAMES:
        shutil.copy(ROOT / "icons/variants" / f"{variant}-512.png",
                    EXT / "icons" / f"{variant}-512.png")
    for entry in templates_index["userscripts"]:
        shutil.copy(ROOT / "templates" / entry["file"],
                    EXT / "templates" / pathlib.Path(entry["file"]).name)
    xpi = ROOT / "profile/extensions/baccus@kyrokage-ame.xpi"
    xpi.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(xpi, "w", zipfile.ZIP_DEFLATED) as archive:
        for path in sorted(EXT.rglob("*")):
            if path.is_file():
                info = zipfile.ZipInfo(path.relative_to(EXT).as_posix(),
                                       date_time=(2026, 12, 15, 0, 0, 0))
                info.compress_type = zipfile.ZIP_DEFLATED
                archive.writestr(info, path.read_bytes())
    print(f"features={len(features)} themes={len(themes)} styles={len(styles)} webMenu={len(web_menu)} sidebarActions={len(sidebar_actions)}")
    print(f"xpi={xpi} bytes={xpi.stat().st_size}")

if __name__ == "__main__":
    main()
