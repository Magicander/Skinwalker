"""Local comparison gallery and detailed benchmarks from the measured frame times."""
from pathlib import Path
import json,csv,re,sys
if '--stage31' not in sys.argv:raise RuntimeError('use --stage31')
out=Path(__file__).resolve().parents[1]/'raport/etap31'
data=json.loads((out/'performance.json').read_text())
profiles={'base':'Etap 3','high':'Wysokie','balanced':'Zrównoważone'}
labels={'fpp':'Łącznie FPP','all':'Wszystkie odcinki','camp':'Kamper','spruce':'Bór','turn':'Obrót 360°','sprint':'Sprint R01','marsh':'Bagna','shore':'Brzeg','brush':'Krzewy','R03':'Marsz R03','P2':'Pomost P2','P5':'Kładka P5','fly':'Lot 60 m/s','return':'Lot powrotny','map':'Z góry'}
def fmt(a):return a if isinstance(a,str) else str(a).replace('.',',')
def line(a):return '| '+' | '.join(map(fmt,a))+' |'
def table(headers):return [line(headers),'|'+'---|'*len(headers)]
report=['# Pomiary w pełnym renderowaniu','',
'Godot 4.7.2, Forward+, D3D12, GeForce RTX 2080 Ti, 1920 × 1080, skala 1, FOV 75°, VSync wyłączony. Każdy profil uruchomiono w osobnym procesie. Etap 3 i Wysokie zarejestrowano przed przerwą, Zrównoważone po wznowieniu. System i sterownik mogły zachować pamięć podręczną. Brak zapisu temperatury GPU.','',
'W teście bench31.gd powtórzono te same pozycje i ruch kamery. Dziesięć odcinków FPP obejmuje także P2 i P5. W bazie kamera przechodzi tam przez miejsca przyszłych konstrukcji. Lot i widok mapy wchodzą tylko do wyniku ogólnego. Chodzenie kontrolerem sprawdzono oddzielnie.','',
'FPS obliczono z liczby renderowanych klatek i sumy ich czasów. Percentyle liczone są z pojedynczych próbek, p95 i p99 metodą najbliższej rangi. Dla kosztu GPU, liczby wywołań rysowania i liczby prymitywów pokazano medianę median z poszczególnych odcinków i przebiegów. Licznik prymitywów obejmuje wszystkie przebiegi renderowania. Osobnego licznika samych trójkątów brak.','',
'## Uruchomienie i pamięć','',
'Godot mierzy czas od rozpoczęcia wczytywania sceny do pierwszego sygnału po rysowaniu. Pamięć to najwyższy odczyt na końcu czterech przebiegów, z monitorów Godota. Pamięć statyczna silnika jest częścią pamięci procesu.','']
report+=table(['Profil','Wczytanie i dodanie [ms]','Pierwsza klatka [ms]','VRAM [MiB]','Statyczna [MiB]','Węzły'])
for k,name in profiles.items():
    p=data[k];report.append(line([name,p['load'],p['first'],max(p['video']),max(p['memory']),int(max(p['nodes']))]))
headers=['Profil','Próba','Klatki','FPS','p50 ms','p95 ms','p99 ms','Maks. ms','>16,67 ms','>33 ms','GPU ms','Draw calls','Prymitywy']
def measurement(k,label,p):
    return line([profiles[k],label]+[p[t] for t in 'frames fps median p95 p99 maximum over16_67 over33 gpu draws primitives'.split()])
report+=['','## Pierwsze przejście i trzy kolejne próby','']+table(headers)
for k,p in data.items():
    for i,part in enumerate(p['passes']):
        report.append(measurement(k,'Pierwsze' if not i else 'Ciepłe '+str(i),part))
for g,title in [('warm','Trzy rozgrzane przebiegi razem'),('first_pass','Pierwsze przejście w nowym procesie')]:
    report+=['','## '+title,'']+table(headers)
    for tag,label in labels.items():
        for k in data:report.append(measurement(k,label,data[k][g][tag]))
report+=['','## Dodatkowy test benchmark.gd','',
'Osobny przebieg z ruchem kontrolera. Wyniki w FPS. Każda kolumna odpowiada temu samemu miejscu lub ruchowi.','']+table(['Profil','Kamper','Brzeg','Z góry','Szybki lot','Marsz R01'])
for k,n in profiles.items():
    raw=(out/'logs'/(k+'Native.txt')).read_text(encoding='utf8')
    v=re.findall(r' ([0-9.]+) FPS ',raw)
    assert len(v)==5
    report.append(line([n]+[float(x) for x in v]))
report+=['','Pełne dane są w [bench.csv](bench.csv), [performance.json](performance.json), [samples.zip](samples.zip) i [logach](logs/).']
(out/'WYDAJNOSC.md').write_text('\n'.join(report)+'\n',encoding='utf8')

# Use a single pair of full-size, pixel-aligned frames. No external dependencies.
pairs=[]
for label,desc in [
 ('approach','R03 · zejście na P2'),('pier','P2 · widok na brzeg'),('pilings','P2 · podpory z poziomu wody'),('boards','P2 · deski i śruby'),
 ('camp','P0 · kamper'),('exit','P0 · ku drodze'),('campbank','Skraj polany'),('route03','R03 · ścieżka'),('thicket','R03 · zakręt'),('enclave','Podszyt z bliska'),
 ('branches','Kępy krzewów'),('fronds','Paprocie'),('moss','Kamienie w mchu'),('family','Grzyby'),('bark','Kora'),('pinecones','Szyszki'),('litter','Ściółka'),('split','Pęknięty pień'),('oak','Wymiana drzewa'),
 ('hub','P5 · rozwidlenie'),('bogW','P5 · w stronę zachodu'),('bogE','P5 · w stronę wschodu'),('bogDark','Mokradła · grunt'),('shoreDark','Brzeg · grunt'),
 ('birches','Brzezina'),('windthrow','Wiatrołom'),('tower','Stok wieży'),('spruce','Bór'),('ridge','Grzbiet'),('R05','R05 · odgałęzienie'),
 ('panorama','Panorama'),('fly','W locie'),('far','Daleki plan'),('map','Mapa')]:
    f=label+('.png' if label=='map' else '.jpg')
    ref='before' if (out/'before'/f).exists() else 'before_close'
    for folder in [ref,'after','balanced','clear']:assert (out/folder/f).exists(),(folder,f)
    pairs.append([f,desc,ref])
html="""<!doctype html><html lang="pl"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Krucze • kontrola FPP</title>
<style>
*{box-sizing:border-box}body{background:#101816;color:#dde6de;font:16px/1.5 system-ui;margin:auto;max-width:1550px;padding:2vw}h1{font-size:clamp(22px,3vw,34px);font-weight:550;margin:0}header,nav,footer{display:flex;flex-wrap:wrap;justify-content:space-between;align-items:center;gap:12px;margin:12px 0}
a{color:#c6dab3}small{color:#99b2a1}select,button{padding:.55rem .8rem;font:inherit;background:#25342e;color:white;border:1px solid #54645d;border-radius:4px}button:hover{background:#355143}
main{position:relative;overflow:hidden}img{display:block;width:100%;aspect-ratio:16/9;object-fit:contain;background:#101816}
#prev{position:absolute;inset:0;clip-path:inset(0 50% 0 0)}
input{width:100%;accent-color:#accb9e}#line{position:absolute;top:0;bottom:0;left:50%;width:2px;background:#dce7d7}
</style><header><h1>Jezioro Krucze</h1><small>ETAP 3.1–3.3 &nbsp; / &nbsp; GODOT 4.7.2 &nbsp; / &nbsp; FOV 75°</small></header>
<nav><button id="back" aria-label="Wstecz">←</button><select id="view" aria-label="Kadr"></select><button id="next" aria-label="Dalej">→</button><select id="profile" aria-label="Profil"><option value="after">Wysokie</option><option value="balanced">Zrównoważone</option><option value="clear">Bez mgły</option></select></nav>
<main><img id="post" alt="Po zmianach"><img id="prev" alt="Przed zmianami"><div id="line"></div></main>
<input type="range" min="0" max="100" value="50" id="amount" aria-label="Porównaj obrazy">
<footer><a id="left">Etap 3</a><small>Przesuń suwak lub otwórz oryginały w pełnej rozdzielczości</small><a id="right">Po zmianach</a></footer>
<script>
const frames=LIST,el=id=>document.getElementById(id),select=el('view')
frames.forEach(([file,desc],i)=>select.add(new Option((i+1)+' / '+frames.length+' · '+desc,i)))
function show(){const [f,d,r]=frames[select.selectedIndex];el('prev').src=el('left').href=r+'/'+f;el('post').src=el('right').href=el('profile').value+'/'+f}
function move(x){select.selectedIndex=(select.selectedIndex+x+frames.length)%frames.length;show()}
el('next').onclick=()=>move(1);el('back').onclick=()=>move(-1);select.onchange=el('profile').onchange=show
el('amount').oninput=e=>{let v=e.target.value;el('prev').style.clipPath='inset(0 '+(100-v)+'% 0 0)';el('line').style.left=v+'%'}
show()
</script></html>"""
(out/'porownanie.html').write_text(html.replace('LIST',json.dumps(pairs)),encoding='utf8')
print('Gallery',len(pairs),'pairs of views per profile.')
