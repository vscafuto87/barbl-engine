import json,sys,collections
import os; S=os.environ.get('BARBL_DUMP','.')+'/'
C=['volume_below_band','duplicate_in_week','frequency_below_2','rear_delts_forgotten','quad_ham_imbalance','strength_muscle_low','main_lift_behind','calves_once','priority_inversion','too_few_exercises','session_underused','push_pull_imbalance']
def cnt(f):
    c=collections.Counter()
    for l in open(S+f+'.jsonl'):
        for x in {x[0] for x in json.loads(l)['f']}: c[x]+=1
    return c
T={f:cnt(f) for f in sys.argv[1:] if f!='-a'}
print(' '*24+' '.join(f'{f[-8:]:>8}' for f in T))
al=list(C)+sorted({k for t in T.values() for k in t}-set(C)) if '-a' in sys.argv else C+['novice_volume','no_direct_arms','superset_uneven','no_incline','lateral_before_press','strength_lift_once','strength_heavy_share','vertical_pull_once','minor_filler','superset_walking','muscle_absent']
for c in al:
    print(f'{c[:24]:24}'+' '.join(f'{T[f][c]:8}' for f in T))
