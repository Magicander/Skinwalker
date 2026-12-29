"""Create local asset usage and author ledgers using actual placement and embedded metadata."""
from pathlib import Path
import numpy as np, struct, os, sys, json, zipfile, hashlib, csv
base=Path("maps/krucze")
out=base/"etap31"
work=base/".build31"
report=base/"raport/etap31"
ref=next(p for p in (Path("krucze_ref_031"),Path("Krucze_Etap31/krucze_ref_031")) if p.exists())
def read(path):return json.loads(Path(path).read_text(encoding="utf-8-sig"))
cat=read(ref/"KATALOG.json")

if '--stage31' not in sys.argv:raise RuntimeError('use --stage31')
lib=read(report/'library.json')['meshes']
stats=read(report/'scatter.json')
credits=read(report/'metadata.json')
paths=[m['path'] for m in cat['models'][:15]]+[cat['archives'][i]['path'] for i in [1,9]]
zones=['wysokie i średnie kępy na skrajach','drugie piętro podszytu','słoneczne odrosty',
       'skaliste pobocza i podnóża','wilgotne zbocza i cień','igliwie pod sosnami','P4 i wiatrołom',
       'paprocie na stokach i przy R03','u korzeni i głazów','rodziny w wilgotnej ściółce',
       'brzezina i obrzeże jeziora','P5 i zatoki','brzeg, pobocza, R10','przy złomach i pniakach',
       'wiatrołom, martwe gałęzie','próchniejące drewno','przerwy traw i wilgotne skraje']
rows=[]
def row(source,result,zone,amount,loc):
    rows.append([source,result,zone,str(amount),loc])
def point(ex):return f'{ex[0]:.2f}, {ex[1]:.2f}'
for i,path in enumerate(paths):
    keys=[key for key,v in lib.items() if v['source']==i]
    count=sum(stats['instances'][key] for key in keys)
    assert count>0 and all(stats['instances'][key]>0 for key in keys)
    row(path,'meshes/'+', '.join(keys),zones[i],count,point(stats['examples'][keys[0]]))
for j,name in enumerate(['mud_forest','brown_mud_02','floor_pebbles_01','forest_leaves_02','leaves_forest_ground']):
    n,x,z=stats['layers'][str(15+j)]
    assert n>0
    row('res://assets/krucze/details/'+name+'_2k.zip',f'ground/T{15+j}_{name}',
        ['torf i P5','wilgotne obniżenia, P3 i P7','żwir, brzeg','las mieszany','brzeziny'][j],f'{n} próbek',point([x,z]))
for name in ['tree_bark_03','moss_wood','rough_wood','weathered_planks']:
    detail=name in ['tree_bark_03','moss_wood']
    source='res://assets/krucze/'+('details/' if detail else 'wood/')+name+'_2k.zip'
    tree=name=='tree_bark_03'
    row(source,'wood/'+name,'szczegół kory' if tree else 'P2 i P5',
        {'tree_bark_03':'kora do 11 m','moss_wood':'nalot miejscowy','rough_wood':'belki i pale','weathered_planks':'deski pokładu'}[name],
        point(stats['examples']['split']) if tree else '-250, 320 i -13.66, 7.89')
assert len(rows)==26
with (report/'usage.csv').open('w',encoding='utf-8-sig',newline='') as fp:
    sheet=csv.writer(fp,delimiter=';')
    sheet.writerow(['Źródło','Wynik w etap31','Strefa','Instancje lub warstwa','Przykład X, Z'])
    sheet.writerows(rows)
with (report/'variants.csv').open('w',encoding='utf-8-sig',newline='') as fp:
    sheet=csv.writer(fp,delimiter=';')
    sheet.writerow(['Źródło','Siatka','Liczba','X','Z','Strefa'])
    for k,obj in lib.items():
        sheet.writerow([paths[obj['source']],k,stats['instances'][k],*stats['examples'][k]])
lines=['# Pochodzenie zasobów Jeziora Kruczego','',
       'Wcześniejsze źródła opisuje [wykaz etapu 3](../forest/ATTRIBUTION.md). Zestawienie powstało na podstawie lokalnych metadanych asset.extras. Zobacz również [kopię metadanych](../raport/etap31/metadata.json) oraz [wykaz użycia](../raport/etap31/usage.csv).','',
       'Zmiany obejmują wydzielenie okazów, przeliczenie jednostek i podstaw, uproszczenia siatek, LOD, selekcję materiałów, korektę barwy, maski liści, ruch na wietrze i pakowanie tekstur z mipmapami. Źródła pozostały nienaruszone.','',
       '## Modele z potwierdzonymi danymi w GLB','']
pending=[]
for i,(file,asset,extra) in enumerate(credits):
    meta=asset.get('extras',{})
    if not meta.get('license'):
        pending.append(file)
        continue
    lines.append(f"- [{meta['title']}]({meta['source']}) — {meta['author']}, {meta['license']}. Plik {file}.")
lines.extend(['','## Do wyjaśnienia przed dystrybucją','',
    'W lokalnie sprawdzonych metadanych i spisach archiwów nie znaleziono potwierdzenia autora i licencji poniższych materiałów. Należy potwierdzić je u źródła przed publikacją.',''])
for f in pending+[Path(r[0]).name for r in rows[17:]]:lines.append('- '+f)
(out/'ATTRIBUTION.md').write_text('\n'.join(lines)+'\n',encoding='utf8')
print(len(rows),'sources;',len(lib),'models;',len(pending)+9,'missing local licence records')
