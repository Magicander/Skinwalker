"""Check both sides of each route and all three representations after packing."""
from habitat36 import *
from itertools import groupby
a=read(cache/'scatter.json')
for name,digest in a['hashes'].items():
    assert hashlib.sha256((cache/name).read_bytes()).hexdigest()==digest
v=read(cache/'variants.json')
def stems(path):
    b=np.fromfile(path,'<f').reshape(-1,19)
    return b[[v[int(i)] not in solids for i in b[:,18]]]
old=stems(cache/'before')
current=stems(cache/'colliders')
assert len(current)==a['physical_trees']
def key(r):return tuple(r[[3,11]])
def tall(b):
    h=b[:,14]>=15
    local=(np.hypot(b[:,3]+135,b[:,11]-134)<=50)&[p0(float(x),float(z))>0 for x,z in b[:,[3,11]]]
    return len(b),h.sum(),(h&local).sum()
print('total, >=15, local >=15',tall(old),tall(current))
rows=np.fromfile(cache/'buffers','<f').reshape(-1,16)
groups=np.fromfile(cache/'groups','<i').reshape(-1,7)
k=np.repeat(groups[:,3],groups[:,5])
cell=np.repeat(groups[:,0],groups[:,5])
far={key(r):r for r in rows[k==len(v)]}
near={key(rows[i]):i for i in np.flatnonzero((k!=len(v))&(cell==32))}
print('near/far',len(near),len(far))
assert len(far)==len(current)+12450 and len(near)==len(current)
bins=defaultdict(list)
previous={key(r):r for r in stems(work/'colliders')}
assert len(previous.keys()-near.keys())==a['thinned']
minsep=20
for r in current:
    root=key(r);x,z=map(float,root)
    i=near[root];tag=v[k[i]]
    assert r[16]==rows[i,15] and k[i]==int(r[18])
    assert np.allclose(rows[i,:12],r[:12],atol=.0002)
    assert np.allclose(far[root][[3,7,11]],r[[3,7,11]],atol=.0001)
    if root in previous:assert np.array_equal(previous[root],r)
    else:assert r[16]>=2000000
    j,l=int(x//5),int(z//5)
    for u in range(j-1,j+2):
        for t in range(l-1,l+2):
            for m,n,rad in bins[u,t]:
                dist=math.hypot(m-x,n-z)
                assert dist>rad+r[12]+.04
                minsep=min(minsep,dist)
    bins[j,l].append((x,z,r[12]))
    if p0(x,z)<16 or (root not in previous and corridor[round(z)+500,round(x)+500]<12):
        mat=r[:12].reshape(3,4)[:,:3]
        sx,sy,sz=np.linalg.norm(mat,axis=0)
        lean=np.hypot(mat[0,1],mat[2,1])/sy
        low=spread(tag,max(sx,sz),sy,lean,slope[round(z)+500,round(x)+500],at(x,z)-r[7],4.3)
        assert p0(x,z)>low and edge(x,z)>low,(tag,x,z,low)
assert all(p0(float(x),float(z))>0 for x,z in far)
x,z=rows[:,3],rows[:,11]
assert not np.any(np.hypot(x+141.8,z-137.65)<.61)
for i in np.flatnonzero((abs(x+134)<25)&(abs(z-141)<30)&(cell==20)):
    tag=v[k[i]]
    if woody(tag):
        size=max(np.linalg.norm(rows[i,:12].reshape(3,4)[:,:3],axis=0))
        assert p0(float(x[i]),float(z[i]))>size*profile(tag)[-1],tag
print('P0, ring, roots, pairs OK; min stem spacing',minsep)
# Compare near-edge trunk distributions in contiguous ~10m windows.
def survey(b):
    pos=b[:,[3,11]]
    worst=[];gaps=[];scatter=[];jumps=[[],[]];summary=[]
    for route in routes:
        line=np.array(route['axis'])-500
        side=[[],[]]
        for j in range(0,len(line)-1,10):
            start,end=line[j],line[min(j+10,len(line)-1)]
            d=end-start;length=np.linalg.norm(d)
            if length<.001:continue
            u=d/length
            delta=pos-start
            along=delta@u;lat=delta@np.array([-u[1],u[0]])
            for h in range(2):
                distance=lat*(2*h-1)-route['width_m']/2
                use=(distance>=0)&(distance<=9)&(along>=0)&(along<length)
                ids=b[use,18].astype(int)
                dom=Counter(ids).most_common(1)
                side[h].append((v[dom[0][0]] if dom else '-',float(distance[use].min()) if dom else 9.,length))
                scatter.extend(distance[use])
        for h,seq in enumerate(side):
            if not seq:continue
            label=route['id']+'LR'[h]
            for tag,group in groupby(seq,lambda r:r[0]):
                length=sum(item[2] for item in group)
                (gaps if tag=='-' else worst).append((round(length,1),label,tag))
            summary.append((label,Counter(q[0] for q in seq).most_common(1)[0][0],sum(q[0]=='-' for q in seq),round(float(np.std([q[1] for q in seq])),2)))
            for i in range(1,len(seq)):
                seam=np.any(line[10*i-5]//32!=line[min(10*i+5,len(line)-1)]//32)
                jumps[int(seam)].append(abs(seq[i][1]-seq[i-1][1]))
    print('worst, gap, spread, mean jump within/across cells',max(worst),max(gaps),round(float(np.std(scatter)),2),[round(float(np.mean(g)),2) for g in jumps])
    return summary
for before,after in zip(survey(old),survey(current)):
    print(before[0],before[1:],after[1:])
