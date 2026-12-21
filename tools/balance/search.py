"""Overnight hero balancer: changes hero numbers until every hero is inside its target band. Numbers only, never rules.
Run from the repo root after `lune run tests/lune/export`:   python tools/balance/search.py [HOURS]
Reads the game's numbers, writes tools/balance/search.json (state, resumes from it) and RESULTS.txt after every round.
Make an empty file tools/balance/STOP to end it early. Delete search.json to start over. See README.md."""
import itertools, json, math, os, random, re, subprocess, sys, time
from statistics import mean, pstdev
B = 'tools/balance/'; STATE, RESULTS = B + 'search.json', B + 'RESULTS.txt'
ROUNDS = 3  # rounds per hero in one pass
CLEAR = .005  # a change must take off at least this share of the score (and .03) to count as better; nothing is random, so small gains are real
BAND = {'alone': .10, 'best': .08, 'share': 1.0}  # share: at most 2x above or below the rarity's usual share
MYTHIC = {'alone': .12, 'best': .08, 'share': 1.0}; CARRY = .35  # a Mythic with weak teammates stays below this
NAMES = ('alone', 'best', 'share', 'carry')
RARITIES = ('Common', 'Rare', 'Epic', 'Legendary', 'Mythic')
LIMITS = {'spd': (.92, 1.08), 'value': (.5, 2)}
ROLE = {'Tank': ((.85, 1.4), (.75, 1.25)), 'DPS': ((.78, 1.3), (.75, 1.4)), 'Support': ((.78, 1.35), (.7, 1.25)), 'Healer': ((.78, 1.35), (.7, 1.25))}  # health and attack limits, so a tank stays a tank

def read_data():
    """Heroes and every number the search may change: {key: (hero, value now, low, high, step)}; step 1 = whole numbers."""
    heroes, knobs, hero = {}, {}, None
    def add(key, v, lo, hi, step): knobs[key] = (hero, v, lo, hi, step)
    def value(key, v):
        if v: add(key, v, max(.01, round(v * LIMITS['value'][0], 2)), round(v * LIMITS['value'][1], 2), .01)
    for line in open(B + 'data.txt', encoding='utf-8'):
        t = line.split()
        if t[0] == 'unit':
            hero = t[2] if t[1] == 'H' else None; ab = 0
            if not hero: continue
            heroes[hero] = t[3]; hp, atk, spd = map(float, t[5:8]); k = f'HeroData.{hero}.'; p = k + 'passive.'
            (h0, h1), (a0, a1) = ROLE[t[4]]; add(k + 'hp', hp, max(600, hp * h0), min(1450, hp * h1), 10)
            add(k + 'atk', atk, max(40, atk * a0), min(230, atk * a1), 1)
            add(k + 'spd', spd, spd * LIMITS['spd'][0], spd * LIMITS['spd'][1], 1)
            value(p + 'value', float(t[11])); value(p + 'team', float(t[12])); value(p + 'ambush.value', float(t[15])); value(p + 'triggers.1.value', float(t[17]))
            turns = int(t[13])
            if turns: add(p + 'turns', turns, max(2, turns - 1), turns + 1, 1)
            if int(t[18]) and hero != 'Acrobat': add(p + 'triggers.1.turns', int(t[18]), max(1, int(t[18]) - 1), int(t[18]) + 1, 1)
            if int(t[19]): add(p + 'cap', int(t[19]), max(2, int(t[19]) - 2), int(t[19]) + 2, 1)
        elif t[0] == 'ability' and hero:
            ab += 1; k = f'HeroData.{hero}.abilities.{ab}.'; cd = int(t[2])
            value(k + 'value', float(t[3])); value(k + 'bonus', float(t[4])); add(k + 'cooldown', cd, max(2, cd - 1), min(5, cd + 1), 1)
        elif t[0] == 'const':  # hero numbers that live outside HeroData
            hero = {'Tuning.PROTECT_SHIELD_RATIO': 'Guard', 'Tuning.GUARD_DAMAGE_REDUCTION': 'Guard', 'Tuning.FRONT_SHIELD_RATIO': 'Warden',
                    'Tuning.BULWARK_SHIELD_RATIO': 'Warden', 'AutoUse.Snowglobe.below': 'SnowglobeKeeper'}.get(t[1])
            if hero: value(t[1], float(t[2]))
            hero = {'Effects.PYRE_ATTACK_BURN_TICKS': 'Pyre', 'Effects.FLARE_BURN_TICKS': 'Pyre'}.get(t[1])
            if hero: add(t[1], int(float(t[2])), max(1, int(float(t[2])) - 1), int(float(t[2])) + 1, 1)
            hero = None
    return heroes, knobs

class Sim:
    """One fast.exe that plays every possible team against every opponent. Nothing is random, so two tries always meet the same fights."""
    def __init__(s, teams, exact):
        env = {k: v for k, v in os.environ.items() if k != 'EXACT'} | ({'EXACT': '1'} if exact else {}) | {'FOUGHT': '1'}
        s.p = subprocess.Popen([os.path.abspath(B + 'fast.exe'), B + 'search.txt', teams, os.environ.get('THREADS', '14')], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                               stderr=subprocess.PIPE, text=True, env=env, creationflags=0x4000 if os.name == 'nt' else 0)
        s.spent = s.fought = 0
    def ask(s, cmd, nums=None):
        t = time.time(); s.p.stdin.write(cmd + ''.join(f' {k} {v:g}' for k, v in (nums or {}).items()) + '\n'); s.p.stdin.flush(); out = s.p.stdout.readline(); s.spent += time.time() - t
        if not out: raise RuntimeError('fast.exe stopped')
        s.fought += int(s.p.stderr.readline().split()[1])  # FOUGHT=1: one 'fought N of M' line per command
        return out.split()
    def dump(s, path, nums=None):
        s.ask('dump ' + path, nums); return [[float(x) for x in l.split()[1:]] for l in open(path)]
    def setref(s, ref): s.p.stdin.write('ref ' + ' '.join(map(str, ref)) + '\n')
    def read(s, nums):
        """[campaign average, then alone, best, share and carry for each hero in H]; share = log2 of times its fair share."""
        w = s.ask('eval', nums); d, c, i = {}, {}, 4
        while i < len(w):
            if w[i] == 'pair': i += 2
            elif w[i] == 'carry': c[w[i + 1]] = float(w[i + 2]); i += 3
            else: d[w[i]] = list(map(float, w[i + 1:i + 4])); i += 4
        out = [float(w[0])]
        for h in H: a, b, n = d[h]; out += [a, b, math.log2(max(n / FAIR[h], .05)) if FAIR[h] else 0, c[h]]
        return out

def devs(m, h):
    """How far a hero is from its target in each number, in bands: 1 or less = inside."""
    i = 1 + 4 * H.index(h); r = HEROES[h]; t = TARGET[r]; b = MYTHIC if r == 'Mythic' else BAND
    d = [(m[i] - t[0]) / b['alone'], (m[i + 1] - t[1]) / b['best'], (m[i + 2] - t[2]) / b['share'] if FAIR[h] else 0]
    return d + [max(0, (m[i + 3] - CARRY) / .1 + 1)] if r == 'Mythic' else d
def inside(m, h): return all(abs(x) <= 1 for x in devs(m, h))
def off(m, h): return max(map(abs, devs(m, h)))
def drift(nums): return sum(.15 * ((math.log(v / K[k][1]) / .3) ** 2 if K[k][4] != 1 or k.endswith('.atk') else (v != K[k][1]) * .5) for k, v in nums.items() if v != K[k][1])
def score(m, nums):
    """0 is perfect: every hero on target, the campaign as hard as before, and few numbers changed much."""
    s = 4 * max(0, abs(m[0] - CAMP) / .02 - .5) ** 2
    for h in H:
        for j, d in enumerate(devs(m, h)): a = abs(d); s += (.5 if j == 2 else 1) * (.25 * a * a + 2 * max(0, a - .8) ** 2)
    return s + drift(nums)

def whole(k): return K[k][4] == 1 and not k.endswith(('.atk', '.spd'))
def snap(k, v):
    _, now, lo, hi, step = K[k]; v = min(max(round(v / step) * step, math.ceil(lo / step - 1e-6) * step), math.floor(hi / step + 1e-6) * step); return round(v, 2) if step < 1 else int(v)
def moved(k, a, b): return b - a if whole(k) else math.log(b / a)
def steps(k, v, sizes):
    out = {v + s for s in (-1, 1)} if whole(k) else {snap(k, v * math.exp(x * s)) for x in sizes for s in (-1, 1)}
    return [x for x in out if x != v and K[k][2] - 1e-6 <= x <= K[k][3] + 1e-6]
def plus(m, k, x): J = S['slopes'].get(k); return [a + x * b for a, b in zip(m, J)] if J else m
def learn(before, after, change):
    """Corrects what each changed number is believed to do, from what really happened."""
    size = sum(x * x for x in change.values())
    if not size: return
    guess = before
    for k, x in change.items(): guess = plus(guess, k, x)
    miss = [a - g for a, g in zip(after, guess)]
    for k, x in change.items(): S['slopes'][k] = [j + .7 * e * x / size for j, e in zip(S['slopes'].get(k) or [0] * len(miss), miss)]
def problem(m, h):
    """Which way the hero is off, for example 'alone+ best-'. A failed change is remembered for that problem."""
    return ' '.join(n + ('+' if d > 0 else '-') for n, d in zip(NAMES, devs(m, h)) if abs(d) > .8) or 'fine'
def tag(m, changes):
    return ' & '.join(sorted(f"{k.replace('HeroData.', '')}{'+' if b > S['nums'][k] else '-'}" for k, b in changes.items())) + ' @ ' + ', '.join(sorted({f'{K[k][0]} {problem(m, K[k][0])}' for k in changes}))

def say(*a):
    line = time.strftime('%H:%M ') + ' '.join(map(str, a)); print(line, flush=True); S['log'] = S['log'][-400:] + [line]
def teams():
    """The 3 best teams and each hero's best team, scored like the search (campaign 49%, bosses 21%, PvP 30%).
    Exact results for the current numbers are already in fast.exe's cache, so this fights almost nothing."""
    W = (.49, .3, .21); scored = []
    EXACT.ask('dump ' + B + 'view.txt', S['nums'])
    for line in open(B + 'view.txt'):
        t, *x = line.split(); scored.append((sum(w * (float(v) - REF[2 * g]) / REF[2 * g + 1] for g, (w, v) in enumerate(zip(W, x))), t))
    scored.sort(reverse=True); mine = {}
    for v, t in scored:
        for h in re.split('[,|]', t): mine.setdefault(h, t)
    return [[t, round(v, 3)] for v, t in scored[:3]], mine
def view(done):
    """What the balance dashboard shows (search_dash.py in Gabr's riftfall-balance folder reads it)."""
    m, m0 = S['now'], S['before']; out = {}
    for h in H:
        i = 1 + 4 * H.index(h); r = HEROES[h]; t = TARGET[r]; b = MYTHIC if r == 'Mythic' else BAND
        out[h] = {'rarity': r, 'inside': inside(m, h), 'problem': problem(m, h), 'now': m[i:i + 4], 'before': m0[i:i + 4],
                  'target': [t[0], t[1], t[2] if FAIR[h] else None, CARRY if r == 'Mythic' else None], 'band': [b['alone'], b['best'], b['share'], None]}
    top, mine = teams()
    for h in out: out[h]['team'] = mine.get(h)
    return {'heroes': out, 'teams': top, 'began': BEGAN, 'ends': END, 'done': done, 'fights': S['fights'], 'camp': [CAMP, m[0]], 'score': [score(m0, dict(ORIG)), score(m, S['nums'])]}
def write(done=''):
    S['fights'] = S.get('fights0', 0) + QUICK.fought + EXACT.fought; S['view'] = view(done)
    with open(STATE + '.tmp', 'w') as f: json.dump(S, f)
    os.replace(STATE + '.tmp', STATE)
    m, m0 = S['now'], S['before']; good = [h for h in H if inside(m, h)]; secs = time.time() - BEGAN; sims = QUICK.spent + EXACT.spent
    out = [f"{done or 'STILL RUNNING'} {time.strftime('%H:%M')}  pass {S['pass']}, {S['rounds']} rounds, {S['tries']} tries, {S['kept']} kept, {len(S['bad'])} directions ruled out. "
           f"{len(good)} of {len(H)} heroes inside their band (at the start: {sum(inside(m0, h) for h in H)}). Score {score(m, S['nums']):.1f}, was {score(m0, dict(ORIG)):.1f} (0 is perfect)",
           f'Campaign strength {CAMP:.4f} -> {m[0]:.4f}. {sims / max(secs, 1):.0%} of the time went to fights.', '',
           'alone = value with random teammates, best = value in its best teams, share = times its fair share of the best teams, carry = with weak teammates', '']
    for r in RARITIES:
        hs = [h for h in H if HEROES[h] == r]; t = TARGET[r]; b = MYTHIC if r == 'Mythic' else BAND
        out.append(f"{r}: target alone {t[0]:.2f} +-{b['alone']}, best {t[1]:.2f} +-{b['best']}, share x{2 ** t[2]:.2f} (half to double)" + (f', carry below {CARRY}' if r == 'Mythic' else ''))
        for h in sorted(hs, key=lambda h: off(m, h)):
            i = 1 + 4 * H.index(h); f = lambda m: f'{m[i]:6.2f} {m[i + 1]:5.2f} x{2 ** m[i + 2]:.2f} {m[i + 3]:5.2f}'
            out.append(f"  {'ok ' if h in good else 'OFF'} {h:16} {f(m0)}  ->  {f(m)}   {'' if h in good else problem(m, h)}")
    out += ['', 'CHANGED NUMBERS'] + [f'  {k}: {ORIG[k]:g} -> {v:g}' for k, v in sorted(S['nums'].items()) if v != ORIG[k]]
    out += ['', 'RULED OUT (made things worse, never tried again for the same problem)'] + ['  ' + x for x in S['bad'][-200:]] + ['', 'LOG'] + S['log'][-60:]
    with open(RESULTS, 'w', encoding='utf-8') as f: f.write('\n'.join(out) + '\n')

def test(options, label):
    """Plays a few candidate changes in Quick mode and lets the best one in only if EXACT mode agrees. True if one was kept."""
    q0, e0 = S['quick'], S['now']; s0 = score(e0, S['nums']); need = max(.03, CLEAR * s0); found = []
    for c in options:
        nums = {**S['nums'], **c}; q = QUICK.read(nums); S['tries'] += 1
        s = score([e + b - a for e, a, b in zip(e0, q0, q)], nums); learn(q0, q, {k: moved(k, S['nums'][k], v) for k, v in c.items()})
        if s < s0 - need: found.append((s, c, q))
        elif s > s0: S['bad'].append(tag(e0, c))
    for s, c, q in sorted(found, key=lambda f: f[0])[:2]:
        nums = {**S['nums'], **c}; e = EXACT.read(nums); s = score(e, nums)
        if s < s0 - need / 2:
            say(f"{label}: score {s0:.1f} -> {s:.1f}, {sum(inside(e, h) for h in H)} inside. " + ', '.join(f"{k.replace('HeroData.', '')} {S['nums'][k]:g}->{v:g}" for k, v in c.items())[:300])
            S.update(nums=nums, now=e, quick=q, kept=S['kept'] + 1); return True
        S['bad'].append(tag(e0, c))
    return False
def rank(ks, sizes=(.04, .1, .2)):
    """Every one- and two-number change of these numbers, best guess first."""
    m, n = S['now'], S['nums']; s0 = score(m, n); bad = set(S['bad']); one = [(k, v) for k in ks for v in steps(k, n[k], sizes)]; out = []
    for c in itertools.chain(((x,) for x in one), itertools.combinations(one, 2)):
        if len(c) == 2 and c[0][0] == c[1][0]: continue
        g = m
        for k, v in c: g = plus(g, k, moved(k, n[k], v))
        s = score(g, {**n, **dict(c)})
        if s < s0 - max(.03, CLEAR * s0): out.append((s, dict(c)))
    out.sort(key=lambda o: o[0]); picked, seen = [], set()
    for s, c in out:
        t = tag(m, c)
        if t not in bad and t not in seen: seen.add(t); picked.append(c)
        if len(picked) == 3: break
    return picked
def joint(ks, label):
    """Moves all these numbers a little at once, towards the best mix the learned slopes predict."""
    random.shuffle(ks); n = dict(S['nums']); g = S['now']; best = score(g, n); bad = set(S['bad']); start = S['nums']
    for _ in range(25):
        before = best
        for k in ks:
            if not S['slopes'].get(k): continue
            for v in steps(k, n[k], (.02, .06)):
                if abs(moved(k, start[k], v)) > (1 if whole(k) else .16) or tag(S['now'], {k: v}) in bad: continue
                g2 = plus(g, k, moved(k, n[k], v)); n2 = {**n, k: v}; s = score(g2, n2)
                if s < best - .002: n, g, best = n2, g2, s
        if before - best < .02: break
    full = {k: n[k] for k in ks if n[k] != start[k]}
    if not full: return False
    part = lambda x: {k: v for k, v in ((k, v if whole(k) else snap(k, start[k] * math.exp(moved(k, start[k], v) * x))) for k, v in full.items() if x > .3 or not whole(k)) if v != start[k]}
    return test([c for c in (full, part(.5), part(.25)) if c], label)
def measure(why):
    say(f'{why}: measuring what each of the {len(K)} numbers does')
    for k in K:
        n = S['nums'][k]; up = steps(k, n, (.1,))
        if not up: continue
        v = max(up) if len(up) > 1 and random.random() < .5 else up[0]
        S['slopes'][k] = [(b - a) / moved(k, n, v) for a, b in zip(S['quick'], QUICK.read({**S['nums'], k: v}))]
        if stop(): return
def stop(): return time.time() > END or os.path.exists(B + 'STOP')

def main():
    stale = 0
    if len(S['slopes']) < len(K) * .9: measure('Start'); write()
    while not stop():
        S['pass'] += 1; kept = S['kept']
        for h in sorted(H, key=lambda h: -off(S['now'], h)):
            for _ in range(ROUNDS):
                if inside(S['now'], h) or stop(): break
                S['rounds'] += 1; options = rank([k for k in K if K[k][0] == h])
                worked = bool(options) and test(options, h); write()
                if not options: break
        for group in [(r,) for r in RARITIES] + [RARITIES]:
            fails = 0
            while fails < 2 and not stop():
                S['rounds'] += 1; ok = joint([k for k in K if HEROES[K[k][0]] in group], group[0] + ' together' if len(group) == 1 else 'Everyone together'); write()
                fails = 0 if ok else fails + 1
        if all(inside(S['now'], h) for h in H): return 'FINISHED, every hero is inside its band'
        say(f"pass {S['pass']}: score {score(S['now'], S['nums']):.2f}, {sum(inside(S['now'], h) for h in H)} of {len(H)} inside, {S['kept'] - kept} kept")
        if S['kept'] == kept:
            stale += 1
            if stale == 3: return 'STUCK, nothing left to try helps'
            measure('Nothing helped')
        else: stale = 0
        write()
    return 'STOPPED EARLY'

if __name__ == '__main__':
    BEGAN = time.time(); END = BEGAN + float(sys.argv[1] if len(sys.argv) > 1 else 10) * 3600
    HEROES, K = read_data(); H = sorted(HEROES); ORIG = {k: v[1] for k, v in K.items()}
    front = {h for h in H if re.search(rf'unit H {h} \S+ \S+ \S+ \S+ \S+ (?!0 )', open(B + 'data.txt').read()) and h != 'Pyre'}; back = {h for h in H if re.search(rf'unit H {h} (\S+ ){{6}}(?!0 )', open(B + 'data.txt').read())}
    every = [f"{','.join(f)}|{','.join(b)}" for f in itertools.combinations(sorted(front), 2) for b in itertools.combinations(sorted(back), 3) if not set(f) & set(b)]
    open(B + 'every.txt', 'w').write('\n'.join(every) + '\n')
    lines = [l for l in open(B + 'data.txt').read().splitlines() if not l.startswith('foe pvp')]  # 20 PvP opponents instead of 8
    lines += [f"foe pvp 0.25 4 2 3 {t.replace(',', ' ').replace('|', ' ')}" for t in random.Random(77).sample(every, 20)]
    open(B + 'search.txt', 'w').write('\n'.join(lines) + '\n')
    tk = [t for t in every if 'Timekeeper' not in t]; FAIR = {h: sum(h in t for t in tk) / len(tk) for h in H}  # the C sim counts share without Timekeeper teams
    QUICK, EXACT = Sim(B + 'every.txt', False), Sim(B + 'every.txt', True)
    rows = EXACT.dump(B + 'start.txt'); REF = ref = [f(c) for c in zip(*rows) for f in (mean, pstdev)]; QUICK.setref(ref); EXACT.setref(ref)
    before = EXACT.read(ORIG); CAMP = before[0]
    TARGET = {r: [mean(before[1 + 4 * H.index(h) + j] for h in H if HEROES[h] == r and (j < 2 or FAIR[h])) for j in range(3)] for r in RARITIES}  # each rarity stays as strong as it is now
    S = json.load(open(STATE)) if os.path.exists(STATE) else {}
    if S.get('orig') != ORIG: S = {'orig': ORIG, 'nums': dict(ORIG), 'slopes': {}, 'bad': [], 'log': [], 'pass': 0, 'rounds': 0, 'tries': 0, 'kept': 0}
    S.update(before=before, now=EXACT.read(S['nums']), quick=QUICK.read(S['nums'])); S['fights0'] = S.get('fights', 0)
    say(f"start: {len(every)} teams x {sum(l.startswith('foe') for l in lines)} opponents, {len(K)} numbers, score {score(S['now'], S['nums']):.1f}, {sum(inside(S['now'], h) for h in H)} of {len(H)} inside")
    write(); end = main(); say(end); write(end)
    QUICK.p.kill(); EXACT.p.kill()
