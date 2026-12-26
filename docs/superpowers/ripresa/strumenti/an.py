"""an.py show DUMP KEY | crit DUMP CRIT [n] | cmp A B"""
import json,sys,collections,random
def load(p): return {d['k']:d for d in map(json.loads,open(p))}
def vol(d):
    w=collections.Counter()
    for s in d['s']:
        for b in s['b']:
            for e in b:
                if e.get('o'): continue
                for i,m in enumerate(e['mu']): w[m]+=e['s']*(1 if i==0 else .5)
    return w
def show(d):
    print('###',d['k'],round(d.get('t',0),1))
    for s in d['s']:
        print(f" {d['d'].get(s['id'],'?')[:3]} {s['id']} ({s['m']})")
        for i,b in enumerate(s['b']):
            for e in b:
                print('  ','|' if len(b)>1 else ' ',f"{e['x']:38}{e['s']}{'+'+str(e['ra']) if 'ra' in e else ''}x{e['r'][0]}-{e['r'][1]} {e['q']}s{' W' if e['w'] else ''}{' (f)' if e.get('o') else ''} {(e.get('l') or '')}")
    print('  ',dict(sorted(vol(d).items()))); 
    for f in d['f']: print('   -',f[0],f[1][:150])
def dims(ks):
    ks=[k.split('-') for k in ks]
    for i,n in enumerate(['g','ob','dur','pal','liv']): print('  ',n,dict(collections.Counter(k[i] for k in ks)))
if __name__=='__main__':
    m=sys.argv[1]; A=load(sys.argv[2])
    if m=='show':
        for k in sys.argv[3:]: show(A[k])
    if m=='crit':
        c=sys.argv[3]; L=[(k,f[1]) for k,d in A.items() for f in d.get('f',[]) if f[0]==c]; print(c,len(L)); dims([k for k,_ in L]); random.seed(3)
        for k,x in random.sample(L,min(int(sys.argv[4]) if len(sys.argv)>4 else 8,len(L))): print('   ',k,'|',x[:170])
    if m=='cmp':
        B=load(sys.argv[3]); 
        def st(D):
            t=sorted(d['t'] for d in D.values() if 't' in d); return f"n {len(t)} media {sum(t)/len(t):.2f} p5 {t[len(t)//20]:.1f} min {t[0]:.1f}"
        print(st(A),'->',st(B))
        def cn(D):
            p=collections.Counter();q=collections.Counter()
            for d in D.values():
                q.update(f[0] for f in d.get('f',[])); p.update({f[0] for f in d.get('f',[])})
            return p,q
        (a,b),(c,e)=cn(A),cn(B)
        for k in sorted(set(b)|set(e)):
            if (a[k],b[k])!=(c[k],e[k]): print(f"{k:28}{a[k]}/{b[k]} -> {c[k]}/{e[k]}")
        print('cambiati',sum(A[k].get('s')!=B[k].get('s') for k in B if k in A))
