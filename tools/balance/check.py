"""Proves fast.exe gives the same results as the game code: plays the same teams in both and compares.
Run from the repo root after `lune run tests/lune/export`:   python tools/balance/check.py [TEAMS] [THREADS]"""
import os,subprocess,sys,time
N=int(sys.argv[1]) if len(sys.argv)>1 else 140; T=sys.argv[2] if len(sys.argv)>2 else str(os.cpu_count()); B='tools/balance/'
open(B+'c_teams.txt','w').write(''.join(open(B+'teams.txt').readlines()[:N]))
t=time.time(); ps=[subprocess.Popen(['lune','run','tests/lune/teams','file',B+'c_teams.txt',str(i),T],stdout=subprocess.PIPE,text=True) for i in range(int(T))]
game=dict(l.split(' ',1) for p in ps for l in p.communicate()[0].splitlines()); a=time.time()-t
t=time.time(); subprocess.run([os.path.abspath(B+'fast.exe'),B+'data.txt',B+'c_teams.txt',T],input=f'dump {B}c_out.txt\n',capture_output=True,text=True,check=True,env=dict(os.environ,EXACT='1')); b=time.time()-t
fast=dict(l.rstrip().split(' ',1) for l in open(B+'c_out.txt'))
bad=[k for k in game if game[k]!=fast.get(k)]
print(f'{len(game)} teams: {len(game)-len(bad)} the same, {len(bad)} different. Game code {a:.1f}s, fast.exe {b:.2f}s')
for k in bad[:6]: print(k,'| game',game[k],'| fast',fast.get(k))
sys.exit(1 if bad or not game else 0)
