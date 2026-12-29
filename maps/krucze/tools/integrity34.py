"""Cross-check the rollback archive and the files actually installed under res://."""
from pathlib import Path
import hashlib,json,sys,zipfile
if '--stage34' not in sys.argv:raise RuntimeError('use --stage34')
base=Path('maps/krucze')
report=base/'raport/etap34'
def digest(path):
    with path.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
original=json.loads((report/'base_hash.json').read_text())
changed=[]
with zipfile.ZipFile(report/'stage31.zip') as archive:
    assert len(archive.namelist())==len(original)
    for name,value in original.items():
        with archive.open(name) as stream:
            assert hashlib.file_digest(stream,'sha256').hexdigest()==value,name
        if not Path(name).is_file() or digest(Path(name))!=value:changed.append(name)
print('Verified',len(original),'files in rollback ZIP. Changed:',changed)
assert set(changed)=={'maps/krucze/'+p for p in ['jezioro_krucze.tscn','tests/forest_check.gd','tests/forest_resources.gd']}
assert digest(base/'stage31.tscn')==original['maps/krucze/jezioro_krucze.tscn']
assert digest(base/'jezioro_krucze.tscn')==digest(base/'etap34/preview.tscn')
files={}
for pattern in ['stage31.tscn','jezioro_krucze.tscn','etap34/**/*','tools/*34.*','tests/*34.*','tests/forest_check.gd','tests/forest_resources.gd']:
    for path in base.glob(pattern):
        if path.is_file():files[path.as_posix()]=digest(path)
print(len(files),'installed files')
(report/'installed.json').write_text(json.dumps(files,indent=2,sort_keys=True))
