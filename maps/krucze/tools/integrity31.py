"""Check original map dependencies and installed stage 3.1 files without changing sources."""
from pathlib import Path
import hashlib, json, zipfile, csv, sys
if "--stage31" not in sys.argv: raise RuntimeError("expected --stage31")
base=Path("maps/krucze")
out=base/"raport/etap31"
def sha(p):
    h=hashlib.sha256()
    with p.open("rb") as fp:
        for buf in iter(lambda:fp.read(1<<20),b""):h.update(buf)
    return h.hexdigest()
old=json.loads((out/"base_hash.json").read_text(encoding="utf-8-sig"))
changed=[f for f,d in old.items() if not Path(f).is_file() or sha(Path(f))!=d]
print(len(old),"baseline dependencies. Changed:",changed)
assert sha(base/"stage3.tscn")==old[str(base.as_posix()+"/jezioro_krucze.tscn")]
with zipfile.ZipFile(out/"etap3.zip") as arc:
    assert arc.testzip()==None
    print(len(arc.namelist()),"archived files OK")
files={}
for glob in ["jezioro_krucze.tscn","stage3.tscn","etap31/**/*","tools/*31.*","tests/*31.*","tests/stage3/*","tests/benchmark.gd","tests/forest_check.gd","tests/forest_resources.gd"]:
    for p in base.glob(glob):
        if p.is_file():files[p.as_posix()]=sha(p)
(out/'installed.json').write_text(json.dumps(files,indent=2,sort_keys=True))
print(len(files),"installed files.")
print('geometry',len(list((base/'etap31'/'meshes').glob('*_near.res'))))
for k in ['P2','P5']:
    r=list(csv.DictReader((out/(k+'_piles.csv')).open()))
    assert all(float(a['bed'])>float(a['foot']) for a in r)
    print(k,len(r),'piles below terrain, min depth',min(float(a['bed'])-float(a['foot']) for a in r))
print("Integrity OK")
