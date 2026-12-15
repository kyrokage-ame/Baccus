#!/usr/bin/env python3
import copy
import sys
import xml.etree.ElementTree as ET

ANDROID = "http://schemas.android.com/apk/res/android"
TOOLS = "http://schemas.android.com/tools"
ET.register_namespace("android", ANDROID)
ET.register_namespace("tools", TOOLS)


def name_of(el):
    return el.get("{%s}name" % ANDROID) or el.get("{%s}authorities" % ANDROID) or ""


def clean(el, package):
    el = copy.deepcopy(el)
    for node in el.iter():
        for key in list(node.attrib.keys()):
            if key.startswith("{%s}" % TOOLS):
                del node.attrib[key]
            elif "${applicationId}" in node.attrib[key]:
                node.attrib[key] = node.attrib[key].replace("${applicationId}", package)
            elif "${" in node.attrib[key]:
                del node.attrib[key]
    return el


def main():
    app_path, out_path = sys.argv[1], sys.argv[2]
    tree = ET.parse(app_path)
    root = tree.getroot()
    package = root.get("package")
    app = root.find("application")
    seen_root = set()
    for child in root:
        seen_root.add((child.tag, name_of(child)))
    seen_app = set()
    for child in app:
        seen_app.add((child.tag, name_of(child)))
    for path in sys.argv[3:]:
        try:
            other = ET.parse(path).getroot()
        except Exception:
            continue
        for child in other:
            if child.tag == "application":
                for key, value in child.attrib.items():
                    if key.startswith("{%s}" % TOOLS):
                        continue
                    if key not in app.attrib and "${" not in value:
                        app.set(key, value)
                for sub in child:
                    key = (sub.tag, name_of(sub))
                    if key in seen_app:
                        continue
                    seen_app.add(key)
                    app.append(clean(sub, package))
            elif child.tag in ("uses-permission", "uses-permission-sdk-23",
                               "uses-feature", "queries", "permission"):
                key = (child.tag, name_of(child))
                if key in seen_root:
                    continue
                seen_root.add(key)
                root.insert(list(root).index(app), clean(child, package))
    tree.write(out_path, encoding="utf-8", xml_declaration=True)


if __name__ == "__main__":
    main()
