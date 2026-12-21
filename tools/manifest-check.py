#!/usr/bin/env python3
"""Check that every project of a repo manifest can be reached: `git ls-remote <url> <revision>` for each one.
usage: manifest-check.py <manifest checkout dir> [extra local manifest xml ...]
Handles <include>, <remove-project>, <extend-project> (revision), default/remote revisions, tags and branches."""
import sys, os, subprocess, concurrent.futures as cf
import xml.etree.ElementTree as ET

root = sys.argv[1]
extra = sys.argv[2:]
remotes, default, projects, removed = {}, {}, {}, set()

def load(path):
    t = ET.parse(path).getroot()
    for e in t:
        if e.tag == "include":
            load(os.path.join(root, e.get("name")))
        elif e.tag == "remote":
            remotes[e.get("name")] = (e.get("fetch"), e.get("revision"))
        elif e.tag == "default":
            default.update({k: v for k, v in e.attrib.items()})
        elif e.tag == "project":
            projects[e.get("path") or e.get("name")] = dict(e.attrib)
        elif e.tag == "remove-project":
            removed.add(e.get("name"))
        elif e.tag == "extend-project":
            for p in projects.values():
                if p["name"] == e.get("name") and (not e.get("path") or e.get("path") == p.get("path")):
                    if e.get("revision"): p["revision"] = e.get("revision")

load(os.path.join(root, "default.xml"))
for x in extra:
    load(x)
for k in [k for k, p in projects.items() if p["name"] in removed]:
    del projects[k]

def url_of(p):
    rn = p.get("remote") or default.get("remote")
    fetch, rrev = remotes[rn]
    name = p["name"]
    base = fetch if fetch.endswith("/") else fetch + "/"
    return base + name, (p.get("revision") or rrev or default.get("revision"))

def check(item):
    path, p = item
    try:
        url, rev = url_of(p)
    except Exception as e:
        return path, "?", "?", f"manifest error {e}"
    ref = rev
    r = subprocess.run(["git", "ls-remote", url, ref, ref + "^{}"] if ref.startswith("refs/tags/") else ["git", "ls-remote", url, ref],
                       capture_output=True, text=True, timeout=120,
                       env={**os.environ, "GIT_TERMINAL_PROMPT": "0"})
    if r.returncode != 0:
        return path, url, rev, "unreachable: " + (r.stderr.strip().splitlines() or ["?"])[-1][:120]
    if not r.stdout.strip():
        if len(ref) == 40:  # a sha: cannot ls-remote it, reachability was enough
            return path, url, rev, None
        return path, url, rev, "revision not found"
    return path, url, rev, None

bad = []
with cf.ThreadPoolExecutor(24) as ex:
    for path, url, rev, err in ex.map(check, sorted(projects.items())):
        if err:
            bad.append((path, url, rev, err))
print(f"projects: {len(projects)}  problems: {len(bad)}")
for path, url, rev, err in bad:
    print(f"BAD {path}  {url} @ {rev}  -> {err}")
sys.exit(1 if bad else 0)
