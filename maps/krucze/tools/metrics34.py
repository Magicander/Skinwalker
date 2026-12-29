"""Join only exact sequential logs and raw frame times produced by bench34.gd."""
from pathlib import Path
import math, json, statistics, csv, sys, re, struct, zipfile

if "--stage34" not in sys.argv: raise RuntimeError("expected --stage34")
base=Path(__file__).resolve().parents[1]
work=base/".build34"
out=base/"raport/etap34"
scenes=["camp","spruce","turn","sprint","marsh","shore","brush","R03","P2","P5","fly","return","map"]
results={}
def combine(parts):
    frames=sum(i['frames'] for i in parts)
    data=sorted(t for i in parts for t in i['times'])
    def p(q): return round(data[math.ceil(q*len(data))-1],3)
    def med(name): return round(statistics.median(i[name] for i in parts),3)
    return dict(frames=frames,fps=round(frames*1000/sum(data),2),median=round(statistics.median(data),3),
                p95=p(.95),p99=p(.99),maximum=p(1),over33=sum(dt>33 for dt in data),
                over16_67=sum(dt>1000/60 for dt in data),draws=med('draws'),primitives=med('primitives'),gpu=med('gpu'))

with (out/"bench.csv").open("w",newline="",encoding="utf-8") as file:
    writer=csv.writer(file)
    writer.writerow(['profile','pass','segment','fps','p50_ms','p95_ms','p99_ms','max_ms','over33','draws_p50','primitives_p50','gpu_p50_ms','frames'])
    for name in ['base','baseB','high','balanced']:
        log=(out/"logs"/(name+'bench.txt')).read_text(encoding="utf-8")
        assert "ERROR" not in log and "(1920, 1080) 1.0 FOV 75.0" in log and "RTX 2080 Ti" in log
        config=next(s for s in log.splitlines() if s.startswith('START '))
        m=re.search(r'load_ms ([0-9.]+) first_ms ([0-9.]+)',config)
        result=dict(load=float(m[1]),first=float(m[2]),video=[],memory=[],nodes=[])
        parts=[]
        for line in log.splitlines():
            if line.startswith("MEM"):
                values=line.split()
                for key,val in zip(['video','memory','nodes'],[3,5,7]):
                    result[key].append(round(float(values[val]),3))
            if not line.startswith("BENCH "): continue
            row=line[6:].split(',')
            writer.writerow([name]+row)
            k,label=row[:2]
            raw=(work/(name+'_'+k+'_'+label+'.f64')).read_bytes()
            times=struct.unpack('<%sd'%(len(raw)//8),raw)
            part=dict(take=int(k),label=label,frames=int(row[-1]),times=times,draws=int(row[8]),
                      primitives=int(row[9]),gpu=float(row[10]))
            assert abs(float(row[2])-1000*part["frames"]/sum(times))<.011
            assert int(row[7])==sum(t>33 for t in times)
            parts.append(part)
        assert len(parts)==52 and len(result['video'])==4
        for group in ['first_pass','warm']:
            select=[p for p in parts if (p['take']==0)==(group=='first_pass')]
            items={}
            for s in scenes+["fpp","flight","all"]:
                labels=scenes[:10] if s=='fpp' else scenes[10:12] if s=='flight' else scenes if s=='all' else [s]
                items[s]=combine([p for p in select if p['label'] in labels])
            result[group]=items
        result['passes']=[combine([p for p in parts if p['take']==k]) for k in range(4)]
        results[name]=result
        print(name,result["warm"]["fpp"],result["warm"]["all"],result["first_pass"]["all"])
(out/"performance.json").write_text(json.dumps(results,indent=2))
# Archive the actual per-frame intervals so all percentiles can be checked.
with zipfile.ZipFile(out/"samples.zip","w",compression=zipfile.ZIP_DEFLATED) as z:
    for source in sorted(work.glob("*.f64")):
        if source.stem.split('_')[0] not in results:continue
        z.write(source,source.name)
