#!/usr/bin/env python3
"""Collects the player-facing English strings of the game: string literals in the scripts that read
as words for a player (not paths, keys or identifiers), and the names, descriptions and texts in
data/*.json. Prints counts; writes the catalog (msgid -> [where...]) that the translations in
i18n/<code>.json are made from (Loc).

    python3 tools/i18n_extract.py . i18n/catalog.json"""
import json, os, re, sys
ROOT = sys.argv[1]
OUT = sys.argv[2]
lit = re.compile(r'"((?:[^"\\]|\\.)*)"')
cat = {}
def word_like(s):
    if len(s) < 2 or len(s) > 400: return False
    if s.startswith(("res://", "user://", "va_", "%", "#", "/")) and " " not in s: return False
    if re.fullmatch(r'[a-z0-9_]+', s): return False          # keys, ids
    if re.fullmatch(r'[A-Z]{3,}', s): return True             # a word in capitals (MAIN, BALANCE)
    if re.fullmatch(r'[A-Za-z]+[A-Z][A-Za-z0-9]*', s) and " " not in s: return False   # camelCase ids
    if re.fullmatch(r'[\W\d_]+', s): return False             # punctuation, numbers
    if not re.search(r'[A-Za-z]{2}', s): return False
    if s.endswith((".gd", ".png", ".ogg", ".wav", ".json", ".tscn", ".tres", ".gdshader", ".ttf")): return False
    return s[0].isupper() or " " in s or s[0] in "▲▼✋⟷⇅·•—"
skip_dirs = {"tests", ".godot", "addons"}
# What is not for a player: the developer's tools (the diagnostic test, the F3 record of the frames, the friend pilots of a playtest,
# the start-up flags and the Steam check), whose words are English by design, and the report lines of the Steam check in net.gd.
DEV_FILES = ("scripts/diag/", "scripts/ui/fps_meter.gd", "scripts/net/friend_pilot.gd", "scripts/net/friends.gd", "scripts/main.gd", "scripts/game/jupiter_fx.gd")
# Lines whose words are a log, a node's name, a call into Steam or a comparison, never a line a player reads.
DEV_LINE = re.compile(r'FpsMeter\.note\(|_release\(|push_warning|OS\.alert\(|OS\.get_environment\(|\.quit\(|steam\.call\(|find_children\(|shader_type|"name": "(?:Bench|Menu)"|^\s*(?:[\w.]+\.)?name\s*=\s*"')
LOC_T = re.compile(r'Loc\.t\("((?:[^"\\]|\\.)*)"')
COMPARE = re.compile(r'\.(?:begins_with|ends_with|contains)\("(?:[^"\\]|\\.)*"\)')
# Words that are names of things, units or legal notices: kept as they are, in every language.
IGNORE = {"Warm", "Godot Engine", "Cinzel", "Alegreya Sans", "WRECKSMITH", "%d fps", "  (Space)", "returned %s, not an Error",
          "Live test of a room (this PC alone):", "  FAILED: no multiplayer extension to test", "WRECKSMITH %s",
          "stage  rated  easy  right  hard   won  mean time", "total  %5d  %4d  %5d  %4d  %4d",
          "[color=%s]%s[/color]"}   # (the last two: the table of verdicts the player copies and sends, in English whatever his language)
IGNORE_PREFIX = ("Steamworks SDK \u00a9 Valve Corporation.",)

def strip_comment(line):
    """The line up to its comment: the first # that is not inside a string."""
    inside = False
    i = 0
    while i < len(line):
        c = line[i]
        if inside:
            if c == "\\":
                i += 1
            elif c == '"':
                inside = False
        elif c == '"':
            inside = True
        elif c == "#":
            return line[:i]
        i += 1
    return line
for dp, dn, fn in os.walk(os.path.join(ROOT, "scripts")):
    for f in fn:
        if not f.endswith(".gd") or f == "loc.gd": continue
        path = os.path.join(dp, f)
        rel = os.path.relpath(path, ROOT).replace(os.sep, "/")
        if rel.startswith(DEV_FILES): continue
        for i, line in enumerate(open(path, encoding="utf-8")):
            code = strip_comment(line)
            if code.strip() == "": continue
            if "font_names" in code or "SystemFont" in code: continue   # (font families, never shown)
            where = "%s:%d" % (rel, i + 1)
            # What is handed to Loc.t is meant to be read, however the line looks (a Steam call that sets the status friends see, a word that stands alone).
            for m in LOC_T.finditer(code):
                s = m.group(1)
                if len(s) >= 2 and s not in IGNORE and not s.startswith(IGNORE_PREFIX) and where not in cat.setdefault(s, []):
                    cat[s].append(where)
            if DEV_LINE.search(code) or (rel == "scripts/net/net.gd" and "out.append(" in code): continue
            code = COMPARE.sub("", code)
            for m in lit.finditer(code):
                s = m.group(1)
                if s in IGNORE or s.startswith(IGNORE_PREFIX) or re.fullmatch(r'[A-Za-z]+(?:%d|_)', s): continue
                if "push_error" in code or "print(" in code or "printerr" in code or "get_node" in code or "has_meta" in code or "get_meta" in code or "set_meta" in code: continue
                if word_like(s) and where not in cat.setdefault(s, []):
                    cat[s].append(where)
def walk_json(o, where):
    if isinstance(o, dict):
        for k, v in o.items():
            if isinstance(v, str) and k in ("name", "desc", "description", "text", "title", "sub", "label", "line", "lines", "says", "hint", "story", "intro", "outro", "tip", "flavor", "blurb", "short", "theme"):
                if word_like(v): cat.setdefault(v, []).append(where + "#" + k)
            else:
                walk_json(v, where)
    elif isinstance(o, list):
        for v in o:
            if isinstance(v, str) and word_like(v) and " " in v:
                cat.setdefault(v, []).append(where + "[]")
            else:
                walk_json(v, where)
for f in sorted(os.listdir(os.path.join(ROOT, "data"))):
    if f.endswith(".json"):
        walk_json(json.load(open(os.path.join(ROOT, "data", f), encoding="utf-8")), "data/" + f)
fmt = sum(1 for s in cat if "%" in s)
print("strings", len(cat), "with format", fmt, "words", sum(len(s.split()) for s in cat))
by = {}
for s, w in cat.items():
    top = w[0].split(":")[0].split("#")[0]
    by[top] = by.get(top, 0) + 1
for k, v in sorted(by.items(), key=lambda x: -x[1])[:25]:
    print("  %5d %s" % (v, k))
json.dump(cat, open(OUT, "w", encoding="utf-8"), ensure_ascii=False, indent=0)
