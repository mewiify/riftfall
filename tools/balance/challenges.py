"""After a hero balance change: re-fits the Daily Challenges that no longer pass tests/challenge.luau, on every CPU core.
Run from the repo root:   python tools/balance/challenges.py [MARGIN]
Keeps each challenge's name, pool, enemies and trait; changes only its enemy level and, if needed, its answer.
Challenges no pool team can make work again are listed at the end and left as they are."""
import os, re, subprocess
N = os.cpu_count() or 8; P = 'src/server/DailyChallengeList.luau'
import sys; MARGIN = sys.argv[1:2]  # optional: a smaller safety gap than the default 3%, e.g. 0.01
ps = [subprocess.Popen(['lune', 'run', 'tests/lune/challenge_refit', str(i), str(N), *MARGIN], stdout=subprocess.PIPE, text=True) for i in range(N)]
out = ''.join(p.communicate()[0] for p in ps); open(f'tools/balance/challenges{MARGIN[0] if MARGIN else ""}.txt', 'w').write(out)  # kept, in case writing fails
lines = [l.split() for l in out.splitlines() if re.match(r'\d+ ', l)]
src = open(P, encoding='utf-8', newline='').read(); start = src.index('local LIST'); rows = [m.start() for m in re.finditer(r'^\t\{ name = ', src[start:], re.M)]
fixed, stuck = [], []
for i, scale, team, *rest in sorted(lines, key=lambda l: -int(l[0])):  # last row first, so edits never move the rows still to come
    if scale == 'none': stuck.append(f'{i} (its best pool team beats level {float(team):.2f}, a fill team {float(rest[0]):.2f})'); continue
    a = start + rows[int(i) - 1]; b = src.index('\n', a); row = src[a:b]; front, back = (x.split(',') for x in team.split('|'))
    row = re.sub(r'scale = [\d.]+', f'scale = {scale}', row)
    row = re.sub(r'answer = \{.*?\} \}', 'answer = { Front = { ' + ', '.join(f'"{x}"' for x in front) + ' }, Back = { ' + ', '.join(f'"{x}"' for x in back) + ' } }', row)
    src = src[:a] + row + src[b:]; fixed.append(int(i))
open(P, 'w', encoding='utf-8', newline='').write(src)
print(f'{len(fixed)} challenges re-fitted: {sorted(fixed)}'); print('Could not fix:', ', '.join(stuck) or 'none')
