import json,sys,collections
import os; S=os.environ.get('BARBL_DUMP','.')+'/'
L=lambda f:{(d:=json.loads(l))['k']:d for l in open(S+f+'.jsonl')}
a,b=L(sys.argv[1]),L(sys.argv[2])
for c in sys.argv[3:]:
  g=collections.defaultdict(list)
  for k in b:
    x=[f[1] for f in b[k]['f'] if f[0]==c]; y=[f[1] for f in a[k]['f'] if f[0]==c]
    if x and not y: g[k.rsplit('-s',1)[0]].append((k.rsplit('-s',1)[1],x))
  print('##',c,sum(map(len,g.values())))
  for k,v in sorted(g.items(),key=lambda x:-len(x[1]))[:14]: print(len(v),k,v[0])
