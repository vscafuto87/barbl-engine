import sys; sys.path.insert(0,sys.path[0]); from an import *; import re
import os; S=os.environ.get('BARBL_DUMP','.')+'/'
A,B=load(S+sys.argv[1]+'.jsonl'),load(S+sys.argv[2]+'.jsonl'); n=int(sys.argv[3])
g=collections.defaultdict(list)
for k in B: g[k.rsplit('-s',1)[0]].append(k)
m=lambda D,ks: sum(D[k]['t'] for k in ks)/len(ks)
r=sorted(g,key=lambda x:(m(B,g[x])-m(A,g[x])) if len(sys.argv)<5 else m(B,g[x]))
for x in r[:n]:
    q=collections.Counter(); 
    for k in g[x]:
        q.update({f[0] for f in B[k]['f']}); q.subtract({f[0] for f in A[k]['f']} if len(sys.argv)<5 else {})
    print(f"{x:52}{m(A,g[x]):.1f} -> {m(B,g[x]):.1f}  "+' '.join(f'{a}:{b:+}' for a,b in q.most_common() if b))
