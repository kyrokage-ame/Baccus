#!/usr/bin/env python3
import collections
import csv
import glob
import json
import os

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
with open(os.path.join(root, "core", "features.csv"), encoding="utf-8") as f:
    rows = list(csv.DictReader(f))

assert rows, "no features"
assert len({r["key"] for r in rows}) == len(rows), "duplicate key"
assert len({r["id"] for r in rows}) == len(rows), "duplicate id"
for r in rows:
    assert r["type"] in "bcsa", r
    assert r["key"] and r["genre"] and r["title"], r
    if r["type"] == "b":
        assert r["default"] in ("true", "false"), r
        assert not r["options"], r
    elif r["type"] == "c":
        opts = r["options"].split(";")
        assert len(opts) >= 2 and len(set(opts)) == len(opts), r
        assert r["default"] in opts, r
    elif r["type"] == "s":
        assert float(r["min"]) < float(r["max"]), r
        assert float(r["min"]) <= float(r["default"]) <= float(r["max"]), r
    elif r["type"] == "a":
        assert not r["default"] and not r["options"], r

KEY_MIGRATION = {
    'addressBarPosition': ['addressBarBottom', 'floatingAddressPill', 'sea15'],
    'aix01': ['aix02', 'aix09', 'aix10', 'exp19', 'exp20'],
    'aix04': ['aix05', 'aix14'],
    'aix07': ['aix08', 'aix16'],
    'aix11': ['aix12', 'aix13'],
    'aix17': ['aix15', 'aix18', 'aix19'],
    'anim01': ['anim02', 'reduceMotion'],
    'anim03': ['anim04'],
    'anim05': ['anim06', 'anim07', 'anim16', 'anim17', 'anim18'],
    'anim08': ['anim09'],
    'anim10': ['img10'],
    'anim12': ['anim13', 'anim14', 'anim15'],
    'audio12': ['audio13', 'audio14', 'audio15', 'audio16', 'audio20'],
    'auto01': ['auto02', 'auto03', 'start217', 'start218', 'start219'],
    'auto09': ['auto10'],
    'auto11': ['auto12'],
    'blurTheme': ['neonAccent'],
    'bookmarkBar': ['game11'],
    'bookmarkFolders': ['bookmarkTags', 'sea18'],
    'cam01': ['cam02', 'cam03', 'cam04', 'cam05', 'cam06', 'cam07', 'cam08', 'qrScan', 'trx03'],
    'cam09': ['cam10', 'cam11', 'cam12'],
    'cam13': ['cam14', 'cam16'],
    'consoleLog': ['dev03', 'devx02'],
    'darkPage': ['disp17', 'exp09', 'exp10', 'exp11', 'invertPage', 'sepiaPage'],
    'data202': ['data213', 'data214', 'data215', 'data216', 'geo17', 'off14'],
    'data208': ['data204', 'data205', 'data206', 'data207', 'file12'],
    'data210': ['data209'],
    'data218': ['data217', 'data219', 'data220', 'sync20'],
    'dataSaver': ['net13'],
    'dev01': ['dev02', 'dev14', 'dev15', 'devx01'],
    'dev04': ['devx03'],
    'dev05': ['data203', 'dev06', 'dev07', 'dev08', 'devx06', 'devx07'],
    'dev09': ['dev10', 'dev11', 'dev18', 'dev19', 'dev20', 'devx04', 'devx05', 'disp19'],
    'dev12': ['devx16'],
    'dev16': ['devx10'],
    'devx11': ['devx12', 'devx13'],
    'devx17': ['devx18', 'devx19'],
    'disp01': ['disp02', 'disp03'],
    'disp07': ['disp09', 'disp10'],
    'doubleTapZoom': ['doubleTapReload', 'doubleTapTop'],
    'downloadsList': ['downloadLocation', 'file01'],
    'drawingGestures': ['drawingGestureAssign'],
    'edgeSwipeAction': ['indev03', 'swipeBackForward', 'swipeSidebarOpen'],
    'exp07': ['exp06', 'exp08'],
    'exp12': ['exp13', 'exp15', 'exp16'],
    'externalAppMenu': ['extx20', 'share218'],
    'extx01': ['extx02', 'extx03', 'extx04', 'extx05', 'extx06', 'extx07', 'extx08', 'extx17'],
    'extx09': ['extx10', 'extx11', 'extx12', 'extx13', 'extx14', 'extx15', 'extx16'],
    'file04': ['file05', 'file06', 'file07', 'file08', 'sharex04'],
    'file09': ['file10'],
    'file13': ['file14', 'file16'],
    'file18': ['file19'],
    'fingerprintReduction': ['sec18', 'sec19', 'sec20'],
    'font04': ['font05'],
    'font07': ['font08'],
    'font09': ['font10', 'font11'],
    'fullscreen': ['disp13', 'game05', 'win08'],
    'game02': ['game03', 'game16'],
    'geo02': ['geo07', 'geo19'],
    'geo03': ['geo04', 'geo05', 'geo06'],
    'geo11': ['geo12', 'geo13', 'geo14'],
    'gestureSensitivity': ['indev15', 'indev16'],
    'handedness': ['oneHandMode'],
    'hideImages': ['exp14', 'img09'],
    'highContrast': ['disp18'],
    'historySearch': ['bookmarkSearch', 'game12', 'sea16', 'sea17'],
    'img01': ['imageLongPressSave', 'img02', 'img03'],
    'img06': ['img05', 'img07', 'img08'],
    'img14': ['img15'],
    'img16': ['shot09'],
    'img18': ['img19', 'img20'],
    'indev04': ['game04', 'indev06', 'indev07', 'indev08', 'indev09', 'indev10'],
    'indev17': ['exp17', 'indev18'],
    'input01': ['input02'],
    'input05': ['input06'],
    'input13': ['input14', 'input15', 'input16'],
    'lang02': ['trx02'],
    'lang03': ['extx19', 'trx10'],
    'lang05': ['lang06', 'trx09'],
    'lang07': ['lang08'],
    'lang12': ['lang11'],
    'lang13': ['trx07'],
    'lang14': ['tts10'],
    'lang18': ['trx06', 'trx14', 'trx15', 'trx16'],
    'longPressMenu': ['longPressBackHistory', 'longPressImageMenu', 'longPressLinkPreview', 'longPressTabMenu', 'longPressTabPreview', 'share201'],
    'macro01': ['macro02', 'macro03', 'macro04', 'macro05', 'macro19'],
    'macro06': ['macro07', 'macro08', 'macro09'],
    'macro10': ['macro11', 'macro12', 'macro13', 'macro14', 'macro15', 'macro16'],
    'macro17': ['macro18'],
    'media202': ['media203'],
    'media207': ['audio09', 'lang15', 'lang17', 'trx04'],
    'media210': ['audio01', 'game08', 'media211'],
    'media212': ['audio04', 'audio05', 'audio06'],
    'media213': ['audio07'],
    'media214': ['audio08'],
    'media216': ['media217'],
    'mediaAutoplayLimit': ['anim11', 'blockAutoplay', 'net07', 'net12'],
    'mouseGestureAssign': ['indev02', 'mouseGestureTrail'],
    'net01': ['net02'],
    'net04': ['devx15', 'net05'],
    'net08': ['net09'],
    'net19': ['suppressReferrer'],
    'notify01': ['audio18', 'auto19', 'notify02', 'notify03', 'notify04', 'notify05', 'notify13', 'notify14', 'notify15'],
    'notify06': ['notx01', 'notx02'],
    'notify07': ['notx09'],
    'notify08': ['notify09', 'notx10', 'notx11'],
    'notify12': ['notx03', 'notx04', 'notx05', 'notx17', 'notx18'],
    'notify16': ['audio17', 'auto20', 'game17', 'notify17'],
    'notify19': ['notify20', 'notx12'],
    'notx06': ['game09', 'notify11', 'notx07', 'notx08', 'notx19'],
    'notx13': ['notx14'],
    'notx15': ['notx16'],
    'off10': ['off11', 'off13', 'off16', 'off18', 'off19'],
    'offlineSave': ['net14', 'off01', 'off02', 'off03', 'off04', 'off05', 'off06', 'off07', 'off08', 'trx17'],
    'pageInfo': ['devx08'],
    'panel02': ['panel15'],
    'panel04': ['aix20', 'audio19', 'cam20', 'devx20', 'disp20', 'file20', 'game20', 'geo20', 'indev20', 'macro20', 'notx20', 'off20', 'panel05', 'panel06', 'panel07', 'panel08', 'panel09', 'panel10', 'pay20', 'print20', 'pw20', 'pwa20', 'sharex20', 'shot20', 'side05', 'side06', 'side07', 'side08', 'side09', 'side10', 'side11', 'side12', 'side13', 'side14', 'side15', 'side16', 'sidebarSettingsPanel', 'sidebarStartPagePanel', 'split11', 'split12', 'split13', 'split14', 'split15', 'trx20', 'tts20'],
    'panel12': ['side19'],
    'panel14': ['side17'],
    'panel16': ['panel17', 'panel18'],
    'panel19': ['panel20', 'start208', 'win09', 'win10'],
    'pay01': ['input09', 'input10', 'pay02'],
    'pay04': ['pay13'],
    'pay06': ['pay05', 'pay07', 'pay08', 'pay14', 'pay19'],
    'pay09': ['extx18', 'pay10'],
    'pay11': ['pay12'],
    'pictureInPicture': ['disp12', 'win03'],
    'pinchTextZoom': ['pinchCloseTab', 'pinchTabGrid'],
    'pinnedTabs': ['game10'],
    'print01': ['printPage', 'split17'],
    'print02': ['print03', 'print04', 'print05', 'print06', 'print07', 'print08', 'print09'],
    'print11': ['print12', 'print13', 'print14'],
    'pullRefresh': ['swipeDownAddressReload', 'threeFingerSwipeReload'],
    'pw03': ['input11'],
    'pw05': ['sec07'],
    'pw06': ['data211', 'pw07', 'pw08', 'pw09', 'pw15'],
    'pw10': ['data212', 'pw11', 'pw14'],
    'pw12': ['touchIDLock'],
    'pw18': ['sec08'],
    'pwa02': ['pwa03', 'pwa04', 'pwa17', 'pwa18', 'pwa19'],
    'pwa12': ['pwa13', 'pwa14'],
    'pwa15': ['pwa16'],
    'savePDF': ['print10'],
    'sea01': ['sea02', 'sea03', 'sea04'],
    'sea07': ['img04'],
    'sea11': ['sea12', 'sea13', 'sea14'],
    'sea19': ['indev01', 'input17', 'input18'],
    'searchEngine': ['sea05', 'sea20'],
    'sec01': ['sec02', 'sec04'],
    'sec06': ['sec03', 'sec14'],
    'sec10': ['sec09', 'sec11', 'sec12'],
    'sec15': ['share220'],
    'shakeAction': ['shakeUndo'],
    'share202': ['share203', 'share204'],
    'share205': ['copyLinkText', 'share206', 'share215', 'share216', 'share217', 'sharex13', 'sharex16', 'sharex17', 'sharex18'],
    'share207': ['share208', 'sharex15'],
    'sharePage': ['share210', 'share211', 'share212', 'share214', 'sharex01', 'sharex02', 'sharex03', 'sharex06', 'sharex07', 'sharex08', 'sharex09', 'sharex10', 'split18'],
    'sharex11': ['sharex19'],
    'shot01': ['fullPageScreenshot', 'game07', 'shot02', 'shot03', 'shot04', 'split16'],
    'shot05': ['game06', 'shot06', 'shot07', 'shot08'],
    'shot11': ['cam18', 'shot10', 'shot18'],
    'shot12': ['shot13', 'shot14', 'shot17'],
    'shot15': ['cam17'],
    'side01': ['panel11', 'side02', 'sidebarHoverExpand'],
    'sidebarAddPanel': ['panel13', 'sidebarRemovePanel'],
    'sidebarDragResize': ['side03'],
    'sidebarEdgeHandle': ['sidebarIconRail'],
    'sidebarGestureAssign': ['sidebarSwipePanelSwitch', 'swipeSidebarClose'],
    'sidebarKeyboardShortcut': ['side20'],
    'sidebarLabelShow': ['sidebarBadgeShow'],
    'sitePermissions': ['cam19', 'geo18', 'pwa11'],
    'speedDial': ['mostVisited', 'startShortcuts'],
    'split05': ['split08', 'split09', 'split10'],
    'start204': ['start205', 'start206', 'start207', 'start209', 'start210'],
    'start214': ['start215'],
    'startWallpaper': ['start213'],
    'sync01': ['sync02'],
    'sync03': ['sync04'],
    'sync05': ['sync06'],
    'sync12': ['sync13', 'sync14', 'sync15', 'sync16'],
    'sync17': ['sync18'],
    'sync19': ['sync07', 'sync08', 'sync09'],
    'tabBarSwipe': ['addressBarSwipeTabs', 'bottomBarSwipeTabs', 'swipeGestureAssign', 'threeFingerSwipeTabs', 'twoFingerSwipeTabs', 'wheelTabSwitch'],
    'tabGroups': ['tabStacking'],
    'tabSearch': ['game13'],
    'tabListBar': ['tabStyleCard', 'tabStyleCarousel', 'tabStyleGrid', 'tabStyleList'],
    'textZoom': ['disp14', 'disp15', 'font02'],
    'trackerBlock': ['net10'],
    'translatePage': ['game14', 'lang01', 'lang04', 'trx01', 'trx08'],
    'trx18': ['trx19'],
    'tts01': ['exp18', 'readAloud', 'trx13', 'tts02'],
    'tts07': ['tts05', 'tts06'],
    'tts08': ['tts09'],
    'tts12': ['audio03'],
    'tts13': ['tts14'],
    'tts18': ['tts19'],
    'twoFingerNewTab': ['threeFingerCloseTab', 'twoFingerSwipeBack'],
    'urlQRCode': ['share209', 'sharex05'],
    'userAgent': ['dev17', 'net18'],
    'videoSpeed': ['audio02', 'media201', 'media209'],
    'voiceSearch': ['audio10', 'indev05', 'sea10'],
    'wid01': ['wid02', 'wid03', 'wid04', 'wid05', 'wid06', 'wid07', 'wid08', 'wid09', 'wid10', 'wid11', 'wid12', 'wid13', 'wid14', 'wid15', 'wid16', 'wid17', 'wid18'],
    'wid19': ['wid20'],
    'win01': ['disp11', 'split01', 'split02', 'split03', 'win05'],
    'win02': ['split04', 'split20'],
    'win07': ['win14'],
    'win12': ['win13'],
    'win15': ['win16'],
    'win17': ['split06', 'split07', 'win18'],
    'win19': ['split19'],
    'wsx01': ['wsx02', 'wsx12', 'wsx13'],
    'wsx05': ['wsx04', 'wsx06', 'wsx17', 'wsx18', 'wsx20'],
    'wsx10': ['wsx11'],
}
keys = {r["key"] for r in rows}
migration = {}
for target, old_keys in KEY_MIGRATION.items():
    assert target in keys, target
    for old in old_keys:
        assert old not in keys and old not in migration, old
        migration[old] = target


def cstr(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def dump(rel, data):
    path = os.path.join(root, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=1)


lines = ['#include "baccus_core.h"', "const BaccusFeature baccus_features[] = {"]
for r in rows:
    lines.append("{%s,%s,%s,%s,%s,'%s',%s,%s,%s,%s,%s,%s}," % (
        r["id"], cstr(r["key"]), cstr(r["genre"]), cstr(r["title"]), cstr(r["origin"]),
        r["type"], cstr(r["default"]), cstr(r["options"]),
        r["min"] or "0", r["max"] or "0", cstr(r["effect"]), cstr(r["param"])))
lines.append("};")
lines.append("const int baccus_feature_count = %d;" % len(rows))
with open(os.path.join(root, "core", "src", "features_table.c"), "w", encoding="utf-8") as f:
    f.write("\n".join(lines) + "\n")

features = []
for r in rows:
    item = {"id": int(r["id"]), "key": r["key"], "title": r["title"], "origin": r["origin"],
            "category": r["genre"], "type": r["type"], "effect": r["effect"], "param": r["param"]}
    if r["type"] == "b":
        item["default"] = r["default"] == "true"
    elif r["type"] == "c":
        item["default"] = r["default"]
        item["options"] = r["options"].split(";") if r["options"] else []
    elif r["type"] == "s":
        item["default"] = float(r["default"])
        item["min"] = float(r["min"])
        item["max"] = float(r["max"])
    features.append(item)

for rel in ["generated/features.json",
            "generated/android/assets/features.json",
            "generated/ios/Resources/features.json",
            "generated/desktop/features.json",
            "platform/android/assets/features.json",
            "platform/ios/Resources/features.json"]:
    dump(rel, features)

for rel in ["generated/key_migration.json",
            "platform/android/assets/key_migration.json",
            "platform/ios/Resources/key_migration.json",
            "extensions/packs/key_migration.json"]:
    dump(rel, migration)

genres = []
for r in rows:
    if r["genre"] not in genres:
        genres.append(r["genre"])

counts = collections.Counter(r["genre"] for r in rows)
out = ["# Baccus カスタム機能", "", "合計 %d 機能 / %d ジャンル" % (len(rows), len(genres)), ""]
for genre in genres:
    out.append("## %s (%d)" % (genre, counts[genre]))
    out.append("")
    for r in rows:
        if r["genre"] == genre:
            out.append("- %s" % r["title"])
    out.append("")
with open(os.path.join(root, "FEATURES.md"), "w", encoding="utf-8") as f:
    f.write("\n".join(out))

packs = []
pack_dirs = ["extensions/packs",
             "generated/android/assets/packs",
             "generated/ios/Resources/packs",
             "generated/desktop/packs",
             "platform/android/assets/packs",
             "platform/ios/Resources/packs"]
for genre in genres:
    items = [f for f in features if f["category"] == genre]
    slug = "pack-%02d" % (len(packs) + 1)
    packs.append({"id": "pack." + slug, "name": genre, "genre": genre,
                  "count": len(items), "file": slug + ".json", "kind": "feature-pack",
                  "version": "1.0", "manifest_version": 2, "permissions": []})
    for rel in pack_dirs:
        dump(os.path.join(rel, slug + ".json"), items)
    dump(os.path.join("extensions/packs", slug + ".manifest.json"),
         {"id": "pack." + slug, "name": genre, "version": "1.0",
          "kind": "feature-pack", "manifest_version": 2,
          "permissions": [], "entry": slug + ".json", "count": len(items)})
keep = {"index.json", "key_migration.json"}
for pack in packs:
    keep.add(pack["file"])
    keep.add(pack["file"].replace(".json", ".manifest.json"))
for rel in pack_dirs:
    dump(os.path.join(rel, "index.json"), packs)
    for path in glob.glob(os.path.join(root, rel, "pack-*.json")):
        if os.path.basename(path) not in keep:
            os.remove(path)

print("OK %d features %d genres packs %d migrated-keys %d"
      % (len(rows), len(genres), len(packs), len(migration)))
for genre in genres:
    print("%s %d" % (genre, counts[genre]))
