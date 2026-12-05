#!/usr/bin/env python3
"""Usage: python3 tools/audit/code_metrics.py  (from the repo root; writes docs/audit/code_metrics*.csv, prints a summary)

Mechanical numbers behind docs/audit/CODE.md: lines, functions and their lengths, typed against untyped
declarations, allocation-shaped sites, dictionary-key accesses, cross-script references, and which functions
are reachable from the per-frame callbacks (an approximation: name-based, see CODE.md "How the numbers were made").
Reads game/scripts/*.gd only. Changes nothing else."""
import csv, os, re, sys, glob, collections

ROOT = os.getcwd()
G = os.path.join(ROOT, "game", "scripts")
OUT = os.path.join(ROOT, "docs", "audit")
os.makedirs(OUT, exist_ok=True)

STR = re.compile(r'"(?:[^"\\\n]|\\.)*"|\'(?:[^\'\\\n]|\\.)*\'')

def strip(line):
    """Blank out string literals, then drop a trailing # comment."""
    l = STR.sub('""', line)
    i = l.find("#")
    return l if i < 0 else l[:i]

files = sorted(os.path.basename(p) for p in glob.glob(os.path.join(G, "*.gd")))
src = {f: open(os.path.join(G, f), encoding="utf-8").read().split("\n") for f in files}
def strip_file(lines):
    """strip() per line, but text inside triple-quoted strings (the GLSL blocks) is blanked and flagged."""
    out, flags, inside = [], [], False
    for l in lines:
        flags.append(inside)             # True: this line starts inside a triple-quoted string
        res, rest = "", l
        while True:
            if inside:
                k = rest.find('"""')
                if k < 0: rest = ""; break
                rest = rest[k + 3:]; inside = False; res += '""'
            else:
                k = rest.find('"""')
                if k < 0: res += strip(rest); rest = ""; break
                res += strip(rest[:k]) + '""'
                rest = rest[k + 3:]; inside = True
        out.append(res)
    return out, flags
code, in_str = {}, {}
for f in files:
    code[f], in_str[f] = strip_file(src[f])

# ---- name -> script tables ------------------------------------------------------------------
class_of = {}
for f in files:
    for l in src[f][:3]:
        m = re.match(r'class_name (\w+)', l)
        if m: class_of[m.group(1)] = f
autoloads = {"Online": "online.gd", "Perf": "perf.gd"}
alias = {}   # per file: const alias -> script
for f in files:
    a = {}
    for l in code[f]:
        pass
    for l in src[f]:
        m = re.match(r'\s*const (\w+)\s*:?=\s*preload\("res://scripts/(\w+\.gd)"\)', l)
        if m: a[m.group(1)] = m.group(2)
    alias[f] = a
OW_PARTS = {"terrain": "overworld_terrain.gd", "places": "overworld_places.gd", "sky": "overworld_sky.gd",
            "mover": "overworld_hero.gd", "interaction": "overworld_interact.gd", "remotes": "overworld_remote.gd",
            "duels": "overworld_duels.gd", "bots": "overworld_bot.gd", "travel": "overworld_travel.gd"}
DUEL_PARTS = {"fx": "duel_fx.gd", "posture": "duel_posture.gd", "ai": "duel_enemy.gd", "stage": "duel_stage.gd",
              "pvp_net": "duel_pvp.gd", "bots": "duel_bot.gd"}
OW_FILES = set(OW_PARTS.values()) | {"overworld.gd"}
DUEL_FILES = set(DUEL_PARTS.values()) | {"duel.gd"}

# ---- functions ------------------------------------------------------------------------------
FUNC = re.compile(r'^(static\s+)?func\s+(\w+)\s*\((.*?)\)\s*(->\s*([\w\.\[\]]+))?\s*:')
funcs = []   # dicts
for f in files:
    lines = src[f]
    starts = []
    for i, l in enumerate(lines):
        if l.startswith("func ") or l.startswith("static func "):
            starts.append(i)
    # end of function = before next top-level non-indented, non-blank, non-comment line
    for k, s in enumerate(starts):
        e = len(lines)
        for j in range(s + 1, len(lines)):
            L = lines[j]
            if L and not in_str[f][j] and not L[0].isspace() and not L.startswith("#"):
                e = j
                break
        # trim trailing blanks/comments
        while e > s + 1 and (lines[e - 1].strip() == "" or lines[e - 1].strip().startswith("#")):
            e -= 1
        head = lines[s]
        m = FUNC.match(head)
        if not m:
            m2 = re.match(r'^(static\s+)?func\s+(\w+)', head)
            name = m2.group(2); params = ""; ret = None
        else:
            name = m.group(2); params = m.group(3); ret = m.group(5)
        body = code[f][s:e]
        funcs.append(dict(script=f, name=name, start=s + 1, length=e - s, params=params, ret=ret, body=body, head=head))

PAR = re.compile(r'(\w+)\s*(?::\s*([\w\.\[\]]+))?\s*(:?=\s*[^,]+)?')
def split_params(p):
    out, depth, cur = [], 0, ""
    for ch in p:
        if ch in "([{": depth += 1
        if ch in ")]}": depth -= 1
        if ch == "," and depth == 0:
            out.append(cur); cur = ""
        else:
            cur += ch
    if cur.strip(): out.append(cur)
    return out

def param_typed(p):
    p = p.strip()
    if re.match(r'\w+\s*:=', p): return True          # inferred from default
    if re.match(r'\w+\s*:\s*\w', p): return True
    return False

RX = dict(
    new=re.compile(r'\.new\s*\('),
    arr=re.compile(r'(?<![\w\)\]"])\[(?!\])'),   # array literal heuristic: [ not preceded by a name/closing bracket
    arr_empty=re.compile(r'\[\]'),
    dic=re.compile(r'\{'),
    fmt=re.compile(r'\bstr\(|\.format\(|"\s*%\s*[\[\w(]|\bString\.num|\.pad_zeros|\.lpad|\.rpad|"\s*\+\s*\w|\w\s*\+\s*""|\bstr\w*\('),
    kids=re.compile(r'get_children\(|get_node\(|\$[A-Za-z_"]|find_child|get_nodes_in_group|get_node_or_null|\.get_child\('),
    lam=re.compile(r'\bfunc\s*\('),
    tween=re.compile(r'create_tween\('),
    load=re.compile(r'(?<![\w.])(?:pre)?load\('),
    dkey=re.compile(r'\w\[\s*"[^"]*"\s*\]|\.get\(\s*"[^"]*"|\.has\(\s*"'),
    dkey_any=re.compile(r'\w\[\s*[^\]\s][^\]]*\]'),
    vec=re.compile(r'\b(?:Vector2|Vector3|Color|Transform3D|Basis|Quaternion)\s*\('),
    mat=re.compile(r'(?:StandardMaterial3D|ShaderMaterial|Shader|ORMMaterial3D)\.new\s*\('),
    mesh=re.compile(r'(?:BoxMesh|SphereMesh|CylinderMesh|CapsuleMesh|TorusMesh|PlaneMesh|QuadMesh|PrismMesh|ArrayMesh|ImmediateMesh|SurfaceTool|MultiMesh|MeshInstance3D)\.new\s*\('),
)
DECL = re.compile(r'^\s*(?:@\w+\s+)*var\s+(\w+)\s*(:=|:\s*[\w\.\[\]]+|=)?')

for fn in funcs:
    body = fn["body"]
    text = "\n".join(body[1:]) if len(body) > 1 else ""
    ps = [p for p in split_params(fn["params"]) if p.strip()]
    fn["params_n"] = len(ps)
    fn["params_untyped"] = sum(1 for p in ps if not param_typed(p))
    fn["ret_typed"] = fn["ret"] is not None
    v_typed = v_untyped = 0
    for l in body[1:]:
        m = DECL.match(l)
        if m:
            kind = m.group(2) or ""
            if kind.startswith(":"): v_typed += 1    # ':=' and ': T'
            else: v_untyped += 1
    fn["vars_typed"] = v_typed
    fn["generic_ctr"] = len(re.findall(r'(?::|->)\s*(?:Array|Dictionary|Variant)\b(?!\[)', fn["head"] + "\n" + text))
    fn["vars_untyped"] = v_untyped
    # Property-style access (`e.pos`, `rec.node`) on names that are Dictionaries or Variants: parameters typed
    # Dictionary/Variant or untyped, `for x in ...` loop variables (Variant unless `for x: T in`), locals typed
    # Dictionary/Variant. Each is a string-keyed hash lookup (and an untyped value) at run time.
    loose = set()
    for p in ps:
        mm = re.match(r'\s*(\w+)\s*(?::\s*(Dictionary|Variant))?\s*(?:=.*)?$', p)
        if mm and (mm.group(2) or ":" not in p) and ":=" not in p: loose.add(mm.group(1))
    for l in body[1:]:
        mm = re.match(r'\s*for\s+(\w+)\s+in\b', l)
        if mm: loose.add(mm.group(1))
        mm = re.match(r'\s*var\s+(\w+)\s*:\s*(?:Dictionary|Variant)\b', l)
        if mm: loose.add(mm.group(1))
    acc = 0
    for nm in loose:
        acc += len(re.findall(r'(?<![\w.])' + re.escape(nm) + r'\.(?!\w+\()\w+', text))
    fn["loose_dot"] = acc
    for k, rx in RX.items():
        fn[k] = len(rx.findall(text))
    fn["alloc"] = fn["new"] + fn["arr"] + fn["dic"] + fn["fmt"] + fn["lam"] + fn["tween"]
    fn["calls_bare"] = set(re.findall(r'(?<![\w.])(\w+)\s*\(', text))
    fn["calls_dot"] = set(re.findall(r'\.(\w+)\s*\(', text))

# ---- hot-path reachability (approximation) --------------------------------------------------
ROOTS = {"_process", "_physics_process", "_draw"}
by_script = collections.defaultdict(dict)
by_name = collections.defaultdict(list)
for fn in funcs:
    by_script[fn["script"]][fn["name"]] = fn
    by_name[fn["name"]].append(fn)
SKIP_NAMES = {"_ready", "new", "_init", "free", "queue_free", "add_child", "connect", "emit", "get", "set", "append",
              "size", "has", "erase", "keys", "values", "clear", "min", "max", "str", "abs", "sign", "floor", "ceil",
              "round", "sqrt", "clamp", "lerp", "pow", "print", "push_warning", "load", "preload", "int", "float",
              "randf", "randi", "randf_range", "randi_range"}
# bot / test scripts are reachable only through command-line args; kept separate from "real game" hot paths
TOOLING = {"overworld_bot.gd", "world_bot.gd", "soak_bot.gd", "duel_bot.gd", "rig_check.gd", "rig_cycle.gd",
           "rig_looktest.gd", "tex_looktest.gd"}
hot = {}          # (script, name) -> depth from a per-frame root (0 = the callback itself)
queue = collections.deque()
for fn in funcs:
    if fn["name"] in ROOTS and fn["script"] not in TOOLING:
        key = (fn["script"], fn["name"]); hot[key] = 0; queue.append(key)
while queue:
    s, n = queue.popleft()
    fn = by_script[s][n]
    cand = []
    for c in fn["calls_bare"]:
        if c in by_script[s] and c not in SKIP_NAMES: cand.append((s, c))
    for c in fn["calls_dot"]:
        if c in SKIP_NAMES: continue
        if c in by_script[s]: cand.append((s, c))
        defs = [x for x in by_name.get(c, []) if x["script"] not in TOOLING]
        if len(defs) == 1:
            cand.append((defs[0]["script"], c))
    for k in cand:
        if k not in hot and k[0] not in TOOLING:
            hot[k] = hot[(s, n)] + 1; queue.append(k)
for fn in funcs:
    fn["depth"] = hot.get((fn["script"], fn["name"]), -1)
    fn["hot"] = fn["depth"] >= 0
    fn["hot2"] = 0 <= fn["depth"] <= 2
    fn["root"] = fn["name"] in ROOTS

# ---- cross-script references ----------------------------------------------------------------
edges = collections.Counter()           # (from, to) -> sites
members = collections.defaultdict(collections.Counter)   # to -> member name -> sites (from other scripts)
def add(f, to, member=None, n=1):
    if to == f: return
    edges[(f, to)] += n
    if member: members[to][member] += n
for f in files:
    if f == "overworld.gd" and False: pass
    for l in code[f]:
        if l.startswith("const ") and "preload(" in l:
            continue
        for name, to in class_of.items():
            for m in re.finditer(r'(?<![\w.])' + name + r'\b(?:\.(\w+))?', l):
                if l.lstrip().startswith("class_name"): continue
                add(f, to, m.group(1))
        for name, to in autoloads.items():
            for m in re.finditer(r'(?<![\w.])' + name + r'\b(?:\.(\w+))?', l):
                add(f, to, m.group(1))
        for name, to in alias[f].items():
            for m in re.finditer(r'(?<![\w.])' + name + r'\b(?:\.(\w+))?', l):
                add(f, to, m.group(1))
        # parts reached through the owner's reference
        if f in OW_FILES or f in ("world_hud.gd", "soak_bot.gd", "perf.gd", "tex_looktest.gd", "rig_looktest.gd"):
            for m in re.finditer(r'(?<![\w.])(?:ow|world|scene|host|overworld)\.(\w+)(?:\.(\w+))?', l):
                a, b = m.group(1), m.group(2)
                if a in OW_PARTS: add(f, OW_PARTS[a], b)
                elif a == "duel": add(f, "duel.gd", b)
                elif f in OW_FILES or f == "world_hud.gd": add(f, "overworld.gd", a)
        if f in DUEL_FILES or f in ("hud.gd", "world.gd", "world_bot.gd", "overworld_bot.gd", "soak_bot.gd", "duel_pvp.gd"):
            for m in re.finditer(r'(?<![\w.])(?:d|duel)\.(\w+)(?:\.(\w+))?', l):
                a, b = m.group(1), m.group(2)
                if a in DUEL_PARTS: add(f, DUEL_PARTS[a], b)
                else: add(f, "duel.gd", a)
# the scene roots pull their parts in through preload: count the preload as one reference each
for f in files:
    for name, to in alias[f].items():
        add(f, to, "preload", 1)
# scripts named by a runtime string path (load / ResourceLoader): compiled only when that line runs
lazy = collections.Counter()
for f in files:
    for l in src[f]:
        if l.lstrip().startswith("#") or (l.startswith("const ") and "preload(" in l): continue
        for m in re.finditer(r'res://scripts/(\w+\.gd)', l):
            lazy[(f, m.group(1))] += 1
            add(f, m.group(1), "load()")
# Scripts the engine compiles at start-up: the two autoloads, the main scene's script, and everything they name by
# class_name, alias or preload (the engine compiles a script's dependencies with it). The other scenes (duel, world,
# arena, placeholder_fighter) load later; their closures are reported separately.
static_edges = collections.defaultdict(set)
# Since lane M1 the test robots are held as plain Nodes (`var bots: Node` in overworld.gd and duel.gd), so `ow.bots.x`
# and `d.bots.x` name nothing the compiler follows: only a preload alias (world_bot.gd's QBot) still pulls one in.
BOT_PARTS = {"overworld_bot.gd", "duel_bot.gd"}
for (a, t), n in edges.items():
    if t in BOT_PARTS and t not in alias[a].values():
        continue
    if lazy.get((a, t), 0) < n:
        static_edges[a].add(t)
def closure(roots):
    seen = set(roots); st = list(roots)
    while st:
        x = st.pop()
        for y in static_edges[x]:
            if y not in seen: seen.add(y); st.append(y)
    return seen
STARTUP = closure({"online.gd", "perf.gd", "overworld.gd"})
LATER = closure({"duel.gd", "world.gd", "arena.gd", "placeholder_visual.gd"}) - STARTUP
# the pack: everything except the rig scripts that tools/build.py leaves out of the release pack
bp = open(os.path.join(ROOT, "tools", "build.py")).read()
m = re.search(r'RIG_SCRIPTS\s*=\s*\{([^}]*)\}', bp)
RIG_OUT = set(re.findall(r'scripts/(\w+\.gd)', m.group(1))) if m else set()

# ---- per-script table -----------------------------------------------------------------------
LABEL = {}
rows = []
for f in files:
    L = src[f]
    total = len(L) - (1 if L and L[-1] == "" else 0)   # as `wc -l` counts
    blank = sum(1 for l in L if not l.strip())
    comment = sum(1 for l in L if l.strip().startswith("#"))
    fs = [x for x in funcs if x["script"] == f]
    # top-level state: vars and consts
    top_vars = sum(1 for l in L if re.match(r'(@\w+\s+)*(static\s+)?var ', l))
    top_consts = sum(1 for l in L if l.startswith("const "))
    # typed decls across whole file (locals included)
    vt = sum(x["vars_typed"] for x in fs); vu = sum(x["vars_untyped"] for x in fs)
    pt = sum(x["params_n"] - x["params_untyped"] for x in fs); pu = sum(x["params_untyped"] for x in fs)
    rt = sum(1 for x in fs if x["ret_typed"]); ru = len(fs) - rt
    # top-level var typing
    tvt = tvu = 0
    for l in L:
        m = re.match(r'(?:@\w+\s+)*(?:static\s+)?var\s+\w+\s*(:=|:\s*[\w\.\[\]]+|=)?', l)
        if m:
            k = m.group(1) or ""
            if k.startswith(":"): tvt += 1
            else: tvu += 1
    hotfs = [x for x in fs if x["hot2"]]   # at most two calls below a per-frame callback
    r = dict(
        script=f, lines=total, code_lines=total - blank - comment, comment_lines=comment,
        debug_hook_lines=sum(1 for l in L if re.search(r'_bot\b|bots\.|_shot|golden|_assettest|_looktest|cmdline|"--[a-z]|_soak|debug|Debug', l)),
        bytes=sum(len(l.encode()) + 1 for l in L), in_release_pack=int(f not in RIG_OUT),
        tooling_or_debug=int(f in TOOLING or f in ("rig_check.gd", "rig_cycle.gd")),
        compiled_at_startup=int(f in STARTUP), compiled_with_other_scene=int(f in LATER),
        class_name=next((k for k, v in class_of.items() if v == f), ""),
        funcs=len(fs), longest_func=max([x["length"] for x in fs], default=0),
        funcs_over_60=sum(1 for x in fs if x["length"] > 60),
        top_level_vars=top_vars, top_level_consts=top_consts,
        top_vars_typed=tvt, top_vars_untyped=tvu,
        local_vars_typed=vt, local_vars_untyped=vu,
        params_typed=pt, params_untyped=pu, returns_typed=rt, returns_untyped=ru,
        new_sites=sum(x["new"] for x in fs), mat_sites=sum(x["mat"] for x in fs), mesh_sites=sum(x["mesh"] for x in fs),
        load_sites=sum(x["load"] for x in fs), tween_sites=sum(x["tween"] for x in fs), lambda_sites=sum(x["lam"] for x in fs),
        dict_key_sites=sum(x["dkey"] for x in fs),
        hot_funcs=len(hotfs), hot_lines=sum(x["length"] for x in hotfs),
        hot_alloc_sites=sum(x["alloc"] for x in hotfs), hot_new=sum(x["new"] for x in hotfs),
        hot_dict_key=sum(x["dkey"] for x in hotfs), loose_dot_sites=sum(x["loose_dot"] for x in fs), hot_loose_dot=sum(x["loose_dot"] for x in hotfs), hot_get_node=sum(x["kids"] for x in hotfs),
        hot_fmt=sum(x["fmt"] for x in hotfs), hot_lambda=sum(x["lam"] for x in hotfs),
        hot_tween=sum(x["tween"] for x in hotfs),
        generic_container_decls=sum(x["generic_ctr"] for x in fs),
        hot_generic_container_decls=sum(x["generic_ctr"] for x in hotfs),
        hot_vars_untyped=sum(x["vars_untyped"] for x in hotfs), hot_vars_typed=sum(x["vars_typed"] for x in hotfs),
        hot_params_untyped=sum(x["params_untyped"] for x in hotfs),
        hot_returns_untyped=sum(1 for x in hotfs if not x["ret_typed"]),
        reaches_into_scripts=len({t for (a, t) in edges if a == f}),
        reaches_into_sites=sum(n for (a, t), n in edges.items() if a == f),
        reached_by_scripts=len({a for (a, t) in edges if t == f}),
        reached_by_sites=sum(n for (a, t), n in edges.items() if t == f),
    )
    rows.append(r)

with open(os.path.join(OUT, "code_metrics.csv"), "w", newline="") as fh:
    w = csv.DictWriter(fh, fieldnames=list(rows[0].keys()))
    w.writeheader()
    for r in sorted(rows, key=lambda r: -r["lines"]): w.writerow(r)

fcols = ["script", "name", "start", "length", "params_n", "params_untyped", "ret_typed", "vars_typed", "vars_untyped",
         "new", "arr", "dic", "fmt", "kids", "lam", "tween", "load", "dkey", "mat", "mesh", "alloc", "loose_dot", "root", "hot", "depth"]
with open(os.path.join(OUT, "code_metrics_functions.csv"), "w", newline="") as fh:
    w = csv.writer(fh); w.writerow(fcols)
    for x in sorted(funcs, key=lambda x: -x["length"]):
        w.writerow([x[c] for c in fcols])

with open(os.path.join(OUT, "code_metrics_edges.csv"), "w", newline="") as fh:
    w = csv.writer(fh); w.writerow(["from", "to", "sites"])
    for (a, t), n in sorted(edges.items(), key=lambda kv: -kv[1]): w.writerow([a, t, n])

# ---- constant tables (content that is already table-shaped) -----------------------------------
tables = []
for f in files:
    L = src[f]; C = code[f]
    i = 0
    while i < len(L):
        t0 = C[i]
        m = None
        if t0.startswith(("const ", "static var ", "var ")):
            m = re.match(r'(?:static\s+)?(?:const|var)\s+(\w+)\s*(?::\s*[\w\[\]]+)?\s*:?=\s*([\[{])', t0)
        if not m:
            i += 1; continue
        opener = m.group(2)
        depth = 0; entries = 0; j = i
        while j < len(L):
            seg = C[j][C[j].index(opener, m.start(2)):] if j == i else C[j]
            for ch in seg:
                if ch in "[{(": depth += 1
                elif ch in "]})": depth -= 1
                elif ch == "," and depth == 1: entries += 1
            if depth <= 0: break
            j += 1
        txt = "\n".join(C[i:j + 1])
        trail = re.search(r',\s*[\]}]\s*$', txt) is not None
        empty = re.search(r'[\[{]\s*[\]}]\s*$', txt) is not None
        n = 0 if empty else (entries if trail else entries + 1)
        tables.append(dict(script=f, name=m.group(1), start=i + 1, lines=j - i + 1, entries=n,
                           kind="dict" if opener == "{" else "array", const=t0.startswith("const ")))
        i = j + 1
with open(os.path.join(OUT, "code_metrics_tables.csv"), "w", newline="") as fh:
    w = csv.writer(fh); w.writerow(["script", "name", "start", "lines", "entries", "kind", "const"])
    for t in sorted(tables, key=lambda t: -t["lines"]):
        w.writerow([t[c] for c in ["script", "name", "start", "lines", "entries", "kind", "const"]])

# ---- unreferenced symbols ---------------------------------------------------------------------
# Name-based: a symbol is a candidate when its name appears nowhere else as a whole word (comments ignored, string
# contents KEPT so call("name"), has_method("name"), connect("sig", ...) count as uses). Common words weaken the
# test (they match unrelated code), so a zero here is firm and a one or two is only a lead.
def nocomment(l):
    out, instr, q = "", False, ""
    for ch in l:
        if instr:
            out += ch
            if ch == q: instr = False
        elif ch in "\"'":
            instr = True; q = ch; out += ch
        elif ch == "#":
            break
        else:
            out += ch
    return out
alltext = {f: "\n".join(nocomment(l) for l in src[f]) for f in files}
VIRTUAL = {"_ready", "_process", "_physics_process", "_draw", "_input", "_unhandled_input", "_init", "_notification",
           "_enter_tree", "_exit_tree", "_gui_input", "_unhandled_key_input", "_get_property_list", "_to_string"}
SCENE_ROOTS = set()
dead_rows = []
def wc(name, text):
    return len(re.findall(r'(?<![\w])' + re.escape(name) + r'(?![\w])', text))
RUNTIME = [f for f in files if f not in TOOLING]
for f in files:
    syms = []
    for fn in funcs:
        if fn["script"] == f and fn["name"] not in VIRTUAL: syms.append(("func", fn["name"], fn["start"]))
    for i, l in enumerate(src[f]):
        m = re.match(r'(?:static\s+)?(const|var|signal|enum)\s+(\w+)', l)
        if m: syms.append((m.group(1), m.group(2), i + 1))
        m = re.match(r'@export\s+var\s+(\w+)', l)
        if m: syms.append(("export", m.group(1), i + 1))
    for kind, name, line in syms:
        total = sum(wc(name, alltext[g]) for g in files) - 1          # minus the declaration itself
        runtime = sum(wc(name, alltext[g]) for g in RUNTIME) - (1 if f in RUNTIME else 0)
        own = wc(name, alltext[f]) - 1
        if total <= 0 or (f in RUNTIME and runtime <= 0):
            dead_rows.append([f, kind, name, line, total, runtime, own])
        elif kind == "func" and total > 0:
            # same name defined in several scripts (hud._draw_title / world_hud._draw_title): count this script's own
            # bare uses (calls, Callable references) and `.name` / "name" uses in other scripts separately
            own_bare = len(re.findall(r'(?<![\w.])' + re.escape(name) + r'(?![\w])', alltext[f])) - 1
            elsewhere = sum(len(re.findall(r'(?:\.|")' + re.escape(name) + r'(?![\w])', alltext[g])) for g in files if g != f)
            if own_bare <= 0 and elsewhere == 0:
                dead_rows.append([f, kind, name, line, total, runtime, own])
with open(os.path.join(OUT, "code_metrics_unreferenced.csv"), "w", newline="") as fh:
    w = csv.writer(fh); w.writerow(["script", "kind", "name", "line", "mentions_anywhere", "mentions_outside_tooling", "mentions_in_own_script"])
    for r in sorted(dead_rows, key=lambda r: (r[4] > 0, r[0], r[3])): w.writerow(r)

# ---- summary --------------------------------------------------------------------------------
print(f"{sum(1 for r in dead_rows if r[4] <= 0)} symbols never mentioned elsewhere; {sum(1 for r in dead_rows if r[4] > 0)} mentioned only by tooling scripts")
print(f"{len(tables)} top-level literal tables, {sum(t['lines'] for t in tables)} lines")
tot = lambda k: sum(r[k] for r in rows)
print(f"{len(files)} scripts, {tot('lines')} lines ({tot('code_lines')} code), {len(funcs)} functions")
print(f"funcs > 60 lines: {tot('funcs_over_60')}; typed locals {tot('local_vars_typed')} / untyped {tot('local_vars_untyped')}; "
      f"params typed {tot('params_typed')} / untyped {tot('params_untyped')}; returns typed {tot('returns_typed')} / untyped {tot('returns_untyped')}")
print(f"material/mesh .new sites: {tot('mat_sites')} / {tot('mesh_sites')}; load()/preload sites {tot('load_sites')}; tweens {tot('tween_sites')}; lambdas {tot('lambda_sites')}")
print(f"hot functions: {tot('hot_funcs')} ({tot('hot_lines')} lines); alloc sites in them {tot('hot_alloc_sites')}, .new {tot('hot_new')}, dict-key {tot('hot_dict_key')}")
RESP = {
 "arena.gd": "Backdrop, sky and lights of the standalone duel scene (`duel.tscn`), reached only by test flags.",
 "attack_def.gd": "One enemy attack (direction, windup, damage, flags) as a Resource.",
 "combat_tune.gd": "Combat feel and rule numbers (`B1`, 80 keys) and sound layers as constant tables.",
 "craft.gd": "Skills, materials, recipes, perks as constants; xp curve; craft rules and checks.",
 "duel.gd": "Duel scene root: all duel state, player input, parry/slash/damage rules, rewards, result, hand-back.",
 "duel_bot.gd": "Duel test robots (solo and PvP) and screenshot timing.",
 "duel_enemy.gd": "Enemy state machine, combo choice, how a strike resolves, side foes in a pack.",
 "duel_fx.gd": "Duel camera, shake, sparks, hit-stop, slow motion, vibration.",
 "duel_posture.gd": "Posture, break and execution rules for both sides.",
 "duel_pvp.gd": "Player-versus-player turn protocol over the relay.",
 "duel_stage.gd": "Places the duel in the host world; seats side foes; switches target.",
 "enemy_def.gd": "Enemy definition plus the builders of enemy stats and attack patterns, in code, by tier and wild kind.",
 "fighter_visual.gd": "Base class every figure implements, plus the rig on/off switch and the hero factory.",
 "hud.gd": "Duel HUD: bars, tells, buttons, swipe input, result screen.",
 "items.gd": "Item tables (weapons, armour, ranged, spells, sets) and the hero's look from gear.",
 "land.gd": "The open land as data and pure functions: biomes, river, lake, roads, heights, colours, places, foes, gather nodes.",
 "mesh_kit.gd": "Mesh builders (lathe, tube, blade, horn, shield) with a result cache, and `merge`.",
 "online.gd": "Autoload: MQTT relay connections over WebSocket, presence, direct messages.",
 "overworld.gd": "Land scene root and state bus: setup, per-frame order, biome change, periodic save, map texture, look-test and asset-test code.",
 "overworld_bot.gd": "Land test robots (tour, gather, golden shots, agility, quest robots) and screenshot timing.",
 "overworld_duels.gd": "Starting land duels (pack grouping), cleanup, the PvP handshake and aftermath.",
 "overworld_hero.gd": "Hero movement, dash, sub-stepping, unstick, follow camera, stat refresh.",
 "overworld_interact.gd": "What is near the hero each frame, foe spawn and chase, prompt, interact, gathering, beasts, taskmaster.",
 "overworld_kit.gd": "Static prop mesh and material cache (`mat`, `mesh`) and the `_part` helper.",
 "overworld_places.gd": "Village and places built in code: houses, stalls, NPC figures, stations, tower gate, walkers.",
 "overworld_remote.gd": "Publishing our position; showing, easing and removing other players.",
 "overworld_sky.gd": "Sky, sun, ambient light and fog by time of day and biome; rain.",
 "overworld_terrain.gd": "Chunk streaming, ground and water meshes, scatter, gather nodes, spawn records, collision (`_blocked`).",
 "overworld_travel.gd": "Fast travel between discovered places (markers, jump, arrival, refusal rules); has its own `_process`.",
 "perf.gd": "Autoload: crash breadcrumb and death diagnosis, restart banner, performance overlay, debug dumps, physics-server workaround.",
 "placeholder_visual.gd": "The code-built character: body, limbs by IK, weapons, trails, animation by tweens (`_build` 211 lines).",
 "quality.gd": "The two quality levels (full, safe) and what each switches.",
 "quest_data_act1.gd": "Act 1 quests, lore, barks, idle talk as one constant table.",
 "quest_data_act2.gd": "Act 2 part one quests, lore, barks, idle talk as constant tables.",
 "quest_data_core.gd": "The five quests that shipped before Act 1, as constant data.",
 "quest_data_side.gd": "Side quests and idle talk as constant tables.",
 "quests.gd": "Runs quest data: steps, NPC talk, kill and reach hooks, tracker, journal text.",
 "rig_check.gd": "Automated checks of the KayKit rig (clips, bones, poses), run by the bot suite.",
 "rig_clips.gd": "Rig clip names and action-to-clip tables.",
 "rig_cycle.gd": "Debug counter that cycles scenes to test rig release.",
 "rig_looks.gd": "Maps the game's look data to what the rig shows (sword, shield, armour).",
 "rig_looktest.gd": "Debug scene showing the rig at several framings.",
 "rig_visual.gd": "KayKit rig figure (glb, atlas, clips, gear), flag-only, parallel to `placeholder_visual`.",
 "run.gd": "The save and character progress: data, migrate, stats, skills, perks, rewards, quality setting, session state.",
 "sfx.gd": "Sound effects pool, layered stacks, the ambience loop.",
 "soak_bot.gd": "Long-run memory soak robot and debug switches.",
 "story.gd": "Inscriptions, enemy barks, heir letters, relics, lore backfill.",
 "tex_kit.gd": "Shader strings and cached materials for ground, water, trees (used) and look-test surfaces (not used in play).",
 "tex_looktest.gd": "Debug scene comparing texture treatments.",
 "tiers.gd": "Tower tier themes and room rectangles, as data and a few functions.",
 "world.gd": "The tower scene root: tier geometry, entities, movement, camera, duels, interact (unsplit).",
 "world_bot.gd": "Tower test robots and wall checks.",
 "world_hud.gd": "HUD for land and tower plus bag, shop, lists, skills, quests, map, players, talk, perks screens.",
}
if "--table" in sys.argv:       # the table in docs/audit/CODE.md section 1
    by = {r["script"]: r for r in rows}
    print("| Script | Lines | Fns | Longest | Flags | Responsible for | In: scripts / refs | Out: scripts / refs |")
    print("|---|---:|---:|---:|---|---|---:|---:|")
    for r in sorted(rows, key=lambda r: -r["lines"]):
        f = r["script"]
        flags = ("T" if r["tooling_or_debug"] else "") + ("D" if f.startswith("quest_data") or f in ("combat_tune.gd", "tiers.gd") else "") \
            + ("R" if f in ("rig_visual.gd", "rig_clips.gd", "rig_looks.gd") else "") + ("S" if r["compiled_at_startup"] else "") + ("." if not r["in_release_pack"] else "")
        print(f"| `{f}` | {r['lines']:,} | {r['funcs']} | {r['longest_func']} | {flags} | {RESP.get(f, '')} | {r['reached_by_scripts']} / {r['reached_by_sites']} | {r['reaches_into_scripts']} / {r['reaches_into_sites']} |")
if "--members" in sys.argv:    # what other scripts reach for most in each widely-used script
    for t in ("duel.gd", "overworld.gd", "run.gd", "land.gd", "items.gd", "world_hud.gd", "hud.gd"):
        print(t, ", ".join(f"{k} {n}" for k, n in members[t].most_common(14)))
if "--top" in sys.argv:
    for x in sorted(funcs, key=lambda x: -x["length"])[:40]:
        print(f'{x["length"]:5d} {x["script"]}:{x["name"]}')
