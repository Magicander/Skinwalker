"""Local comparison gallery and detailed benchmarks from the measured frame times."""
from pathlib import Path
import json,csv,re,sys
if '--stage34' not in sys.argv:raise RuntimeError('use --stage34')
out=Path(__file__).resolve().parents[1]/'raport/etap34'
data=json.loads((out/'performance.json').read_text())
profiles={'base':'3.3 Wysokie','baseB':'3.3 Zrównoważone','high':'3.4 Wysokie','balanced':'3.4 Zrównoważone'}
labels={'fpp':'Łącznie FPP','flight':'Lot w obu kierunkach','all':'Wszystkie odcinki','camp':'Kamper','spruce':'Bór','turn':'Obrót 360°','sprint':'Sprint R01','marsh':'Bagna','shore':'Brzeg','brush':'Krzewy','R03':'Marsz R03','P2':'Pomost P2','P5':'Kładka P5','fly':'Lot 60 m/s','return':'Lot powrotny','map':'Z góry'}
def fmt(a):return a if isinstance(a,str) else str(a).replace('.',',')
def line(a):return '| '+' | '.join(map(fmt,a))+' |'
def table(headers):return [line(headers),'|'+'---|'*len(headers)]
report=['# Pomiary w pełnym renderowaniu','',
'Godot 4.7.2, Forward+, D3D12, GeForce RTX 2080 Ti, 1920 × 1080, skala 1, FOV 75°, VSync wyłączony. Każdy profil uruchomiono w osobnym procesie. Obie jakości bazy zmierzono ponownie na stage31.tscn przed przełączeniem F6. Etap 3.4 zmierzono ponownie po aktualizacji atlasu brzóz w późniejszej sesji. System i sterownik mogły zachować pamięć podręczną. Brak zapisu temperatury GPU.','',
'W teście bench34.gd powtórzono te same pozycje i ruch kamery. Dziesięć odcinków FPP obejmuje także P2 i P5. Wszystkie cztery konfiguracje zawierają te same pomosty. Lot i widok mapy wchodzą tylko do wyniku ogólnego. Chodzenie kontrolerem sprawdzono oddzielnie.','',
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
report+=['','## Klatki powyżej 33 ms','']
for folder,title in [(out,'Wynik końcowy'),(out/'preAtlas','Pierwsza seria przed korektą atlasu')]:
    rows=list(csv.DictReader((folder/'bench.csv').open()))
    slow=[r for r in rows if int(r['over33'])]
    report+=['### '+title,'']
    if not slow:report+=['Brak klatek powyżej 33 ms.','']
    else:
        report+=table(['Profil','Próba (0 = pierwsza)','Miejsce','Liczba','Maks. ms'])
        for r in slow:
            report.append(line([profiles[r['profile']],r['pass'],labels[r['segment']],r['over33'],float(r['max_ms'])]))
        report+=['']
report+=['W obu zestawieniach wykorzystano tę samą, świeżo zmierzoną bazę 3.3. [Dane sprzed ostatniej korekty](preAtlas/performance.json) są dostępne oddzielnie.','']
report+=['','Pełne dane są w [bench.csv](bench.csv), [performance.json](performance.json), [samples.zip](samples.zip) i [logach](logs/).']
(out/'WYDAJNOSC.md').write_text('\n'.join(report)+'\n',encoding='utf8')

# Use a single pair of full-size, pixel-aligned frames. No external dependencies.
pairs=[]
def cameras(directory):
    with (out/directory/'cameras.csv').open() as f:
        return list(csv.reader(f))[1:]
reference=cameras('before')
for folder in ['after','balanced','clear','day']:
    assert cameras(folder)==reference,folder
labels=['Start','Drzwi z boku','Opony','Północ','Wschód','Południe','Zachód','Tył przyczepy','R10 do obozu','Od drzwi do ścieżki','Wysoka trawa','Prześwit','Młodnik','Skraj polany','R03','Wejście na P2','Pomost','P5','Brzezina','Bór','Podszyt','R01','Stok wieży','Nad kamperem','Lot','Zejście 80 m','Zejście 36 m','Zejście 14 m','Zejście 6 m']
assert len(labels)==len(reference)
for row,desc in zip(reference,labels):
    f=row[0]+'.jpg'
    for folder in ['before','after','balanced','clear','day']:
        assert (out/folder/f).stat().st_size>10000,(folder,f)
    pairs.append([f,desc,'before'])
html="""<!doctype html><html lang="pl"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Krucze • kontrola FPP</title>
<style>
*{box-sizing:border-box}body{background:#101816;color:#dde6de;font:16px/1.5 system-ui;margin:auto;max-width:1550px;padding:2vw}h1{font-size:clamp(22px,3vw,34px);font-weight:550;margin:0}header,nav,footer{display:flex;flex-wrap:wrap;justify-content:space-between;align-items:center;gap:12px;margin:12px 0}
a{color:#c6dab3}small{color:#99b2a1}select,button{padding:.55rem .8rem;font:inherit;background:#25342e;color:white;border:1px solid #54645d;border-radius:4px}button:hover{background:#355143}
main{position:relative;overflow:hidden}img{display:block;width:100%;aspect-ratio:16/9;object-fit:contain;background:#101816}
#prev{position:absolute;inset:0;clip-path:inset(0 50% 0 0)}
input{width:100%;accent-color:#accb9e}#line{position:absolute;top:0;bottom:0;left:50%;width:2px;background:#dce7d7}
</style><header><h1>Jezioro Krucze</h1><small>ETAP 3.4 &nbsp; / &nbsp; GODOT 4.7.2 &nbsp; / &nbsp; FOV 75°</small></header>
<nav><button id="back" aria-label="Wstecz">←</button><select id="view" aria-label="Kadr"></select><button id="next" aria-label="Dalej">→</button><select id="profile" aria-label="Profil"><option value="after">Wysokie</option><option value="balanced">Zrównoważone</option><option value="clear">Bez mgły</option><option value="day">Wcześniejsze światło</option></select></nav>
<main><img id="post" alt="Po zmianach"><img id="prev" alt="Przed zmianami"><div id="line"></div></main>
<input type="range" min="0" max="100" value="50" id="amount" aria-label="Porównaj obrazy">
<footer><a id="left">Etap 3.3</a><small>Przesuń suwak lub otwórz oryginały w pełnej rozdzielczości</small><a id="right">Etap 3.4</a></footer>
<script>
const frames=LIST,el=id=>document.getElementById(id),select=el('view')
frames.forEach(([file,desc],i)=>select.add(new Option((i+1)+' / '+frames.length+' · '+desc,i)))
function show(){const [f,d,r]=frames[select.selectedIndex];el('prev').src=el('left').href=r+'/'+f;el('post').src=el('right').href=el('profile').value+'/'+f}
function move(x){select.selectedIndex=(select.selectedIndex+x+frames.length)%frames.length;show()}
el('next').onclick=()=>move(1);el('back').onclick=()=>move(-1);select.onchange=el('profile').onchange=show
document.addEventListener('keydown',e=>{if(['SELECT','INPUT','BUTTON'].includes(e.target.tagName))return;if(e.key==='ArrowRight')move(1);if(e.key==='ArrowLeft')move(-1)})
el('amount').oninput=e=>{let v=e.target.value;el('prev').style.clipPath='inset(0 '+(100-v)+'% 0 0)';el('line').style.left=v+'%'}
show()
</script></html>"""
(out/'porownanie.html').write_text(html.replace('LIST',json.dumps(pairs)),encoding='utf8')
print('Gallery',len(pairs),'pairs of views per profile.')
