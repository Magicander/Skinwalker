"""Validate actual final buffers against the reference ledger, not candidate counts."""
from pathlib import Path
import numpy as np
from collections import Counter
import csv, json, hashlib, sys
if "--stage34" not in sys.argv:raise RuntimeError('use --stage34')
base=Path("maps/krucze")
out=base/"raport/etap34"
work=base/".build34"
def load(p):return json.loads(p.read_text(encoding="utf-8-sig"))
def rows(p):
    with p.open(encoding="utf-8-sig") as file:return {int(r['ID']):r for r in csv.DictReader(file)}
def sha(f):return hashlib.sha256(f.read_bytes()).hexdigest()
original=rows(base/"raport/etap31/trunks.csv")
current=rows(out/"trunks.csv")
info=load(out/"scatter.json")
changes=rows(out/"changes.csv")
names=load(work/"variants.json")
g=np.fromfile(work/"groups","i").reshape(-1,7)
b=np.fromfile(work/"buffers","f").reshape(-1,16)
col=np.fromfile(work/"colliders","f").reshape(-1,19)
ids=np.repeat(g[:,3],g[:,5])
sizes=np.repeat(g[:,0],g[:,5])
trees=(sizes==32)&(ids!=len(names))
far=(sizes==32)&(ids==len(names))
stems={int(b[k,15]):k for k in np.flatnonzero(trees)}
distant={(b[k,3],b[k,11]):k for k in np.flatnonzero(far)}
shapes={int(r[16]):r for r in col if r[16] in current}
assert len(stems)==len(distant)==len(current)==trees.sum()==far.sum()==info["physical_trees"]
assert set(stems)==set(current)==set(shapes) and set(original)<=set(current)
assert (sizes==128).sum()==12450
assert all(sha(work/p)==v for p,v in info["hashes"].items())
assert sha(base/"stage31.tscn")==load(out/"base_hash.json")["maps/krucze/jezioro_krucze.tscn"]
masks=np.fromfile(work/"masks","u1").reshape(4,1001,1001)
exclude=np.fromfile(work/"regions","u1",count=1002001).reshape(1001,1001)>127
slots=load(work/"atlas.json")
hits=0
probes=0
for uid,k in stems.items():
    record=b[k];x,z=record[3],record[11]
    name=names[ids[k]]
    assert np.array_equal(record[:12],shapes[uid][:12]) and names[int(shapes[uid][18])]==name
    assert name==current[uid]['species']
    assert (x,z)==(float(current[uid]['X']),float(current[uid]['Z']))
    imp=b[distant[x,z]]
    assert np.array_equal(record[[3,7,11]],imp[[3,7,11]])
    if name in slots:assert int(imp[12])==slots[name][0]
    if uid in original:
        old=original[uid]
        assert (x,z)==(float(old['X_after']),float(old['Z_after']))
        if old['after']!=name:assert old['after'].startswith('birch') and uid in changes
    if uid not in original:
        entry=changes[uid]
        reach=float(entry['crown'])
        # Sample projected perimeter, independent of generator's filled-disc test.
        angle=np.linspace(0,2*np.pi,64,endpoint=False)
        xx=np.rint(x+reach*np.cos(angle)).astype(int)+500
        zz=np.rint(z+reach*np.sin(angle)).astype(int)+500
        blocked=masks[2] if entry['mode']=='P0' else exclude
        hits+=int(blocked[zz,xx].sum())
        probes+=len(xx)
counts=Counter(r['species'] for r in current.values())
assert sum(counts[k] for k in names[:5])==960
assert all(counts[k]>0 for k in slots)
assert len(current)-len(original)==info['added']
assert sum(v['mode']=='replace' for v in changes.values())==1524
assert hits==0,hits
added=[r for r in changes.values() if r['mode']!='replace']
result=dict(physical=len(stems),physics=len(col),background=int((sizes==128).sum()),by_species=counts,
    new=len(added),csv=sum(r['mode']=='csv' for r in added),inner=sum(r['mode']=='P0' for r in added),
    moved=sum((r['X'],r['Z'])!=(r['startX'],r['startZ']) for r in added),
    mask_checks=probes,violations=hits,nearest_m=info['nearest'],
    forest_before=len(original),unchanged_positions=len(original))
(out/'audit.json').write_text(json.dumps(result,indent=2))
print(result)
