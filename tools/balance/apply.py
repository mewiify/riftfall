"""Writes the balance search's numbers into the game files, then exports the game again and checks every number reads back.
Run from the repo root:   python tools/balance/apply.py
Texts that spell out a number instead of using {v} are listed at the end: fix those by hand."""
import json, re, subprocess, sys
sys.path.insert(0, 'tools/balance')
import search
C = 'src/shared/Combat/'; S = json.load(open(search.STATE)); new = {k: v for k, v in S['nums'].items() if v != S['orig'][k]}
def fmt(v): return f'{v:g}'
def load(f): return open(C + f, encoding='utf-8', newline='').read()
def save(f, s): open(C + f, 'w', encoding='utf-8', newline='').write(s)
def swap(s, a, b, pattern, v):
    """Replaces the number in group 1 of the only match of pattern in s[a:b]."""
    m = re.compile(pattern, re.M | re.S).search(s, a, b); assert m, pattern
    return s[:m.start(1)] + fmt(v) + s[m.end(1):]
NUM = r'([\d.]+)'
src = load('HeroData.luau'); spoken = []
for k, v in new.items():
    if not k.startswith('HeroData.'): continue
    _, h, rest = k.split('.', 2); m = re.compile(rf'^\t{h} = ', re.M).search(src); a = m.start(); e = re.compile(r'^\t\w+ = |^}', re.M).search(src, m.end()); b = e.start()
    short = src.startswith('hero(', m.end()); p = re.compile(r'\{\s*id = "').search(src, a + (0 if short else src[a:b].index('passive = ')), b).start()
    abil = [x.start() for x in re.compile(r'\{\s*id = "\w+",\s*name = ').finditer(src, p, b)] + [b]
    if rest in ('hp', 'atk', 'spd'):
        skip = {'hp': '', 'atk': NUM.replace('(', '(?:') + ', ', 'spd': (NUM.replace('(', '(?:') + ', ') * 2}[rest]
        src = swap(src, a, p, r'hero\("\w+", "\w+", "\w+", ' + skip + NUM if short else rf'^\t\t{rest} = {NUM}', v)
    elif rest.startswith('abilities.'):
        _, n, f = rest.split('.'); src = swap(src, abil[int(n) - 1], abil[int(n)], rf'\b{f} = {NUM}', v)
    else:
        f = rest.split('.')[-1]; part = src[p:abil[0]]
        if 'triggers' in rest: i = p + part.index('triggers = '); src = swap(src, i, abil[0], rf'\b{f} = {NUM}', v)
        elif 'ambush' in rest: i = p + part.index('ambush = '); src = swap(src, i, abil[0], rf'\b{f} = {NUM}', v)
        else:
            hide = re.sub(r'(ambush|triggers) = \{.*?\}(?: \})?', lambda x: ' ' * len(x[0]), part, flags=re.S); m = re.search(rf'\b{f} = {NUM}', hide); assert m, k
            src = src[:p + m.start(1)] + fmt(v) + src[p + m.end(1):]
    if rest.endswith('turns'): spoken.append(k)
save('HeroData.luau', src)
for f, root, pat in (('BattleEngine.luau', 'Tuning.', r'^\t{} = '), ('Effects.luau', 'Effects.', r'^Effects\.{} = '), ('AutoUse.luau', 'AutoUse.', r'^\t{} = \{{[^}}\n]*\bbelow = ')):
    s = load(f)
    for k, v in new.items():
        if k.startswith(root): s = swap(s, 0, len(s), pat.format(k.split('.')[1]) + NUM, v); spoken.append(k)
    save(f, s)
subprocess.run(['lune', 'run', 'tests/lune/export'], check=True); now = search.read_data()[1]
bad = [(k, v, now[k][1]) for k, v in S['nums'].items() if abs(now[k][1] - v) > 1e-9]
print(f'{len(new)} numbers written, {len(bad)} read back wrong', bad[:5]); print('Check these texts:', *[f'{k} {S["orig"][k]:g} -> {new[k]:g}' for k in spoken], sep='\n  ')
sys.exit(bool(bad))
