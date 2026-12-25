import json,sys
n={};t={};ok=0;done=False
for l in open(sys.argv[1]):
    try:d=json.loads(l)
    except: continue
    if d['type']=='testStart': n[d['test']['id']]=d['test']['name']
    elif d['type']=='error': t.setdefault(d['testID'],[]).append(d['error'])
    elif d['type']=='testDone' and d['result']=='success' and not d['hidden']: ok+=1
    elif d['type']=='done': done=True
print('ok',ok,'fail',len(t),'finito',done)
for i,e in t.items(): print('##',n[i],'\n   ',e[0][:int(sys.argv[2])].replace('\n','\n    '))
