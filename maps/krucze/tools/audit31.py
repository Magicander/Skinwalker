"""Verify transformed footprints (including wind), one-to-one crowns and source hashes."""
from survey31 import *
if '--stage31' not in sys.argv:raise RuntimeError('use --stage31')
lib=read(work/'library.json')['meshes']
atlas=read(work/'atlas.json')
data=np.fromfile(work/'buffers','<f').reshape(-1,16)
table=np.fromfile(work/'groups','<i').reshape(-1,7)
new=np.fromfile(work/'colliders','<f').reshape(-1,19)
names=read(work/'variants.json')
ids=np.repeat(table[:,3],table[:,5])
cells=np.repeat(table[:,0],table[:,5])
stems=bodies[:,-1]<=18
assert np.array_equal(new[:,[3,11,16,17]],bodies[:,[3,11,16,17]])
assert len(set(new[stems,16]))==11642
oldbg=source[np.repeat(groups[:,0],groups[:,5])==128]
assert np.array_equal(oldbg,data[cells==128])
near=data[(cells==32)&(ids!=len(names))]
far=data[(cells==32)&(ids==len(names))]
assert set(zip(near[:,3],near[:,11]))==set(zip(far[:,3],far[:,11]))==set(zip(new[stems,3],new[stems,11]))
assert len(far)==len(near)==11642
ledger=read(report/'scatter.json')
for token,sha in ledger['hashes'].items():
    assert hashlib.sha256((work/token).read_bytes()).hexdigest()==sha
checks={}
integral=np.pad(exclude,((1,0),(1,0))).cumsum(0).cumsum(1)
for tag,mesh in lib.items():
    buf=data[ids==names.index(tag)]
    assert len(buf)==ledger['instances'][tag] and len(buf)>0
    xyz=buf[:,[3,7,11]]
    x,y,z=xyz.T
    mats=buf[:,:12].reshape(-1,3,4)[:,:,:3]
    assert (np.linalg.det(mats)>0).all()
    if tag in atlas:
        for i,p in enumerate(xyz):
            sample=far[(far[:,3]==p[0])&(far[:,11]==p[2])]
            assert len(sample)==1 and sample[0,12]==atlas[tag][0]
        # Test actual low vertices, including roots and any branch at head height.
        with (work/(tag+'_near')).open('rb') as fp:
            pts=[]
            for _,n,f in mesh['near']:
                pts.append(np.fromfile(fp,'<f',3*n).reshape(n,3))
                fp.seek(20*n+12*f,1)
        low=0
        for mat,p in zip(mats,xyz):
            cloud=np.vstack(pts)@mat.T+p
            u,v,w=cloud.T
            k=v-at(u,w)<2.45
            low+=int(k.sum())
            assert not exclude[ix(u[k],w[k])].any()
        checks[tag]=dict(count=len(buf),near_vertices=low)
        continue
    # Project corners of both AABBs using full transform, then dilate by the worst-case wind.
    dims=np.maximum(mesh['near_extent'],mesh.get('mid_extent',[0,0,0]))
    spans=abs(mats[:,::2])@dims+(.055 if mesh['source'] in [0,1,7,8,11] else .002)
    sx,sz=spans.T
    x0,z0=np.floor(np.vstack((x-sx,z-sz))+.5).astype('i')+500
    x1,z1=np.floor(np.vstack((x+sx,z+sz))+.5).astype('i')+501
    count=integral[z1,x1]-integral[z1,x0]-integral[z0,x1]+integral[z0,x0]
    apron=(count>0)&(tag=="shingle")&(x>=-144)&(x<=-127)&(z>=141)&(z<=151)
    if apron.any():
        assert (edge_distance(x[apron],z[apron])>.31).all()
        assert len(x[apron])==ledger['r10_gravel']
    conflicts=int(((count>0)&~apron).sum())
    checks[tag]=dict(count=len(buf),masked=conflicts,R10=int(apron.sum()),max_width_xz_m=round(float(np.max(2*spans)),4))
    assert conflicts==0,(tag,conflicts)
    assert (bridge[ix(x,z)]>3.+np.maximum(sx,sz)).all()
    assert (np.hypot(x+141,z-138)>2.4+np.maximum(sx,sz)).all()
    assert (at(x,z)>(5.72 if tag.startswith('rush') else 6.03)).all()
assert len(checks)==92
print('Audit:',len(near),'stems,',len(oldbg),'unchanged background trees,',len(checks),'new variants,',sum(r.get('masked',0) for r in checks.values()),'protected intrusions')
(report/'footprints.json').write_text(json.dumps(checks,indent=2))
