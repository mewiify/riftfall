#!/usr/bin/env python3
"""Proves tools/battle-sim plays exactly like the game code. Run from the repo root:

    python tools/battle-sim/check.py                 1,000 random fights, every turn compared
    python tools/battle-sim/check.py 10000 2         10,000 fights from seed 2
    python tools/battle-sim/check.py 1000 1 teams 40 also 40 TeamPower teams vs tests/lune/teams

Needs `lune` and `cargo` on PATH. Exports data.json fresh from the game files first, so the check always
uses the current HeroData, EnemyData, Effects, Evolutions and SmartAuto numbers. Exit code 1 on any
difference.
"""
import os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SIM = os.path.join(ROOT, "tools", "battle-sim")
OUT = os.path.join(SIM, "out")
EXE = os.path.join(SIM, "target", "release", "battle-sim" + (".exe" if os.name == "nt" else ""))
DATA = os.path.join(SIM, "data.json")
SHARES = os.cpu_count() or 4


def run(*cmd, cwd=ROOT, out=None):
    r = subprocess.run(list(cmd), cwd=cwd, stdout=subprocess.PIPE if out else subprocess.DEVNULL, text=True)
    if r.returncode != 0:
        sys.exit(f"failed: {' '.join(cmd)}")
    if out:
        with open(out, "w") as f:
            f.write(r.stdout)


def fights(paths):
    d, cur = {}, None
    for p in paths:
        for line in open(p):
            if line.startswith("F "):
                cur = line.strip()
                d[cur] = []
            else:
                d[cur].append(line.rstrip("\n"))
    return d


def main():
    a = sys.argv[1:]
    count, seed = int(a[0]) if a else 1000, int(a[1]) if len(a) > 1 else 1
    teams = int(a[3]) if len(a) > 3 and a[2] == "teams" else 0
    os.makedirs(OUT, exist_ok=True)
    print("exporting game data and building...")
    run("lune", "run", "tests/lune/sim_export", DATA)
    run("cargo", "build", "--release", "--quiet", cwd=SIM)

    specs = os.path.join(OUT, f"specs{seed}.json")
    run("lune", "run", "tests/lune/sim_trace", "gen", str(count), str(seed), specs)
    print(f"playing {count} fights in the game code (Lune, {SHARES} at once) and in Rust...")
    lua = [os.path.join(OUT, f"lua{seed}.{i}.txt") for i in range(SHARES)]
    with ThreadPoolExecutor(SHARES) as ex:
        list(ex.map(lambda i: run("lune", "run", "tests/lune/sim_trace", "trace", specs, lua[i], str(i), str(SHARES)), range(SHARES)))
    rust = os.path.join(OUT, f"rust{seed}.txt")
    run(EXE, "trace", DATA, specs, rust)
    L, R = fights(lua), fights([rust])
    bad = [k for k in L if L[k] != R.get(k)]
    turns = sum(len(v) for v in L.values())
    print(f"fights: {len(L)} compared, {turns} turn lines, {len(bad)} different, {len(set(R) - set(L))} extra in Rust")
    for k in bad[:3]:
        for i, (x, y) in enumerate(zip(L[k], R.get(k, []))):
            if x != y:
                print(f"  {k} line {i}\n    lua  {x[:300]}\n    rust {y[:300]}")
                break
    ok = not bad and len(L) == len(R)

    if teams:
        print(f"measuring {teams} TeamPower teams in both...")
        tfile = os.path.join(OUT, f"teams{seed}.txt")
        run("lune", "run", "tests/lune/teams", "random", str(teams), str(seed), out=tfile)
        lines = [l.split(" ")[0] for l in open(tfile).read().split("\n") if l.strip()]
        with open(tfile, "w") as f:
            f.write("\n".join(lines) + "\n")
        parts = [os.path.join(OUT, f"lteams{seed}.{i}.txt") for i in range(SHARES)]
        with ThreadPoolExecutor(SHARES) as ex:
            list(ex.map(lambda i: run("lune", "run", "tests/lune/teams", "file", tfile, str(i), str(SHARES), out=parts[i]), range(SHARES)))
        rt = os.path.join(OUT, f"rteams{seed}.txt")
        run(EXE, "teams", DATA, tfile, rt)
        lt = sorted(l for p in parts for l in open(p).read().split("\n") if l.strip())
        rs = sorted(l for l in open(rt).read().split("\n") if l.strip())
        same = lt == rs
        print(f"teams: {len(lt)} in Lua, {len(rs)} in Rust, {'identical' if same else 'DIFFERENT'}")
        ok = ok and same

    print("PASS: Rust matches the game code exactly" if ok else "FAIL")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
