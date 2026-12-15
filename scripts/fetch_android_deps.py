#!/usr/bin/env python3
import os
import re
import sys
import urllib.request
import xml.etree.ElementTree as ET

REPOS = [
    "https://dl.google.com/dl/android/maven2/",
    "https://repo.maven.apache.org/maven2/",
]
NS = {"m": "http://maven.apache.org/POM/4.0.0"}


def path_of(group, artifact, version, name):
    return "%s/%s/%s/%s" % (group.replace(".", "/"), artifact, version, name)


def fetch(url):
    req = urllib.request.Request(url, headers={"User-Agent": "BaccusBuild/1.0"})
    with urllib.request.urlopen(req, timeout=120) as r:
        return r.read()


def repos_for(group):
    if group.startswith(("androidx.", "com.google.", "com.android.")):
        return REPOS
    return [REPOS[1], REPOS[0]]


def get_pom(group, artifact, version, cache):
    name = "%s-%s.pom" % (artifact, version)
    local = os.path.join(cache, "%s-%s-%s.pom" % (group, artifact, version))
    if os.path.exists(local):
        with open(local, "rb") as f:
            return f.read()
    last = None
    for repo in repos_for(group):
        try:
            data = fetch(repo + path_of(group, artifact, version, name))
            with open(local, "wb") as f:
                f.write(data)
            return data
        except Exception as e:
            last = e
    raise RuntimeError("pom not found %s:%s:%s (%s)" % (group, artifact, version, last))


def text(el, tag):
    child = el.find("m:" + tag, NS)
    return child.text.strip() if child is not None and child.text else None


def resolve(value, props):
    if value is None:
        return None
    for _ in range(5):
        m = re.search(r"\$\{([^}]+)\}", value)
        if not m:
            break
        value = value.replace(m.group(0), props.get(m.group(1), ""))
    return value.strip()


def version_key(v):
    parts = re.split(r"[.\-+_]", v)
    return tuple((0, int(p)) if p.isdigit() else (1, p) for p in parts)


def parse_pom(data):
    root = ET.fromstring(data)
    props = {}
    pel = root.find("m:properties", NS)
    if pel is not None:
        for child in pel:
            tag = child.tag.split("}")[-1]
            props[tag] = child.text.strip() if child.text else ""
    props["project.version"] = text(root, "version") or ""
    props["pom.version"] = props["project.version"]
    managed = {}
    dm = root.find("m:dependencyManagement/m:dependencies", NS)
    if dm is not None:
        for dep in dm.findall("m:dependency", NS):
            g = resolve(text(dep, "groupId"), props)
            a = resolve(text(dep, "artifactId"), props)
            v = resolve(text(dep, "version"), props)
            if g and a and v:
                managed[(g, a)] = v
    deps = []
    del_ = root.find("m:dependencies", NS)
    if del_ is not None:
        for dep in del_.findall("m:dependency", NS):
            scope = text(dep, "scope") or "compile"
            if scope in ("test", "provided", "system", "import"):
                continue
            if (text(dep, "optional") or "false") == "true":
                continue
            g = resolve(text(dep, "groupId"), props)
            a = resolve(text(dep, "artifactId"), props)
            v = resolve(text(dep, "version"), props) or managed.get((g, a))
            typ = text(dep, "type") or "jar"
            if g and a and v and not v.startswith("[") and typ in ("jar", "aar", "bundle"):
                deps.append((g, a, v))
    packaging = text(root, "packaging") or "jar"
    return packaging, deps


def download_artifact(group, artifact, version, packaging, cache):
    ext = "aar" if packaging == "aar" else "jar"
    name = "%s-%s.%s" % (artifact, version, ext)
    local = os.path.join(cache, "%s-%s-%s.%s" % (group, artifact, version, ext))
    if os.path.exists(local) and os.path.getsize(local) > 0:
        return local
    last = None
    for repo in repos_for(group):
        try:
            data = fetch(repo + path_of(group, artifact, version, name))
            with open(local + ".part", "wb") as f:
                f.write(data)
            os.rename(local + ".part", local)
            return local
        except Exception as e:
            last = e
    if ext == "jar":
        return download_artifact(group, artifact, version, "aar", cache)
    raise RuntimeError("artifact not found %s:%s:%s (%s)" % (group, artifact, version, last))


def main():
    cache = sys.argv[1]
    root_pom = sys.argv[2]
    os.makedirs(cache, exist_ok=True)
    with open(root_pom, "rb") as f:
        _, queue = parse_pom(f.read())
    chosen = {}
    order = []
    while queue:
        group, artifact, version = queue.pop(0)
        key = (group, artifact)
        if key in chosen:
            if version_key(version) <= version_key(chosen[key]):
                continue
        chosen[key] = version
        if key not in order:
            order.append(key)
        data = get_pom(group, artifact, version, cache)
        _, deps = parse_pom(data)
        for dep in deps:
            if dep[0] == "org.mozilla.geckoview":
                continue
            queue.append(dep)
    for group, artifact in order:
        version = chosen[(group, artifact)]
        data = get_pom(group, artifact, version, cache)
        packaging, _ = parse_pom(data)
        if packaging == "pom":
            continue
        print(download_artifact(group, artifact, version, packaging, cache))


if __name__ == "__main__":
    main()
