from habitat36 import *
w=base/'.build37'
summary=read(w/'scatter.json')
for k,h in summary['hashes'].items():
    assert hashlib.sha256((w/k).read_bytes()).hexdigest()==h
names=read(w/'variants.json')
b=np.fromfile(w/'colliders','<f').reshape(-1,19)
base36=np.fromfile(cache/'colliders','<f').reshape(-1,19)
assert len(np.unique(b[:,16]))==len(b)
assert np.array_equal(b[:len(base36),[3,11,16]],base36[:,[3,11,16]])
rows=np.fromfile(w/'buffers','<f').reshape(-1,16)
groups=np.fromfile(w/'groups','<i').reshape(-1,7)
k=np.repeat(groups[:,3],groups[:,5]);cell=np.repeat(groups[:,0],groups[:,5])
def pos(r):return tuple(r[[3,11]])
far={pos(r):r for r in rows[k==len(names)]}
near={pos(rows[i]):i for i in np.flatnonzero((k!=len(names))&(cell==32))}
assert len(near)==summary['physical_trees'] and len(far)==len(near)+12450
assert all(p0(float(x),float(z))>0 for x,z in far)
atlas=read(w/'atlas.json')
for tag in atlas:
    tri=np.fromfile(w/(tag+'.tri'),'<f').reshape(-1,3,3)
    bins=np.zeros(200)
    np.maximum.at(bins,np.clip(np.floor(tri[:,:,1].min(1)*5).astype(int),0,199),np.hypot(tri[:,:,0],tri[:,:,2]).max(1))
    profiles[tag]=np.maximum.accumulate(bins)
angles=np.arange(32)*math.tau/32
def trace(x,z,r):
    assert p0(x,z)>r and edge(x,z)>r and at(x,z)>6.0,(x,z,r)
    if corridor[ix(x,z)]<r+2:assert edge_distance(x+np.cos(angles)*r,z+np.sin(angles)*r).min()>0,(x,z,r)
changed=Counter()
for j,r in enumerate(b):
    tag=names[int(r[18])]
    if tag in solids:continue
    pt=pos(r);i=near[pt]
    assert k[i]==int(r[18]) and np.array_equal(rows[i,:12],r[:12]) and rows[i,15]==r[16]
    assert np.allclose(far[pt][[3,7,11]],r[[3,7,11]],atol=.0002)
    if j<len(base36) and tag==names[int(base36[j,18])]:continue
    mat=r[:12].reshape(3,4)[:,:3]
    if tag in atlas:
        slot,h,width,tip=atlas[tag]
        assert far[pt][12]==slot and np.allclose(far[pt][:12].reshape(3,4)[:,:3],mat*[h*.5,h,h*.5],atol=.0001)
    x,z=map(float,pt);sx,sy,sz=np.linalg.norm(mat,axis=0)
    trace(x,z,spread(tag,max(sx,sz),sy,np.hypot(mat[0,1],mat[2,1])/sy,slope[ix(x,z)],at(x,z)-r[7],4.3))
    changed[tag]+=1
for i in np.flatnonzero((cell==20)&(rows[:,15]>=12000000)&(rows[:,15]<12100000)):
    r=rows[i];x,z=map(float,pos(r));tag=names[k[i]]
    trace(x,z,profile(tag)[-1]*max(np.linalg.norm(r[:12].reshape(3,4)[:,:3],axis=0)))
    if tag in ('log','fallen'):
        half=1.52 if tag=='log' else 2.03
        for t in [-half,half]:
            q=r[[3,7,11]]+r[[0,4,8]]*t
            assert q[1]<at(q[0],q[2])+.02
with (w/'roots').open('rb') as f:
    count=0
    while data:=f.read(8):
        x,z=struct.unpack('<ii',data)
        for lod in range(2):
            n,c=struct.unpack('<ii',f.read(8))
            points=np.fromfile(f,'f',n*3).reshape(-1,3)+[24*x,0,24*z]
            normals=np.fromfile(f,'f',n*3).reshape(-1,3)
            uv=np.fromfile(f,'f',2*n)
            idx=np.fromfile(f,'i',c)
            assert np.allclose(np.linalg.norm(normals,axis=1),1.,atol=.001) and idx.max()<n and idx.min()>=0
            assert np.isfinite(uv).all()
            u,y,v=points.T
            assert max(y-at(u,v))<.32 and edge_distance(u,v).min()>0
            if -190<x*24<-100 and 80<z*24<190:assert min(p0(px,pz) for px,pz in zip(u,v))>0
        count+=1
print('valid roots',count,'sectors, changes',changed)
assert changed['tevy'] and changed['george']
