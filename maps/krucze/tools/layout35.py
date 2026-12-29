"""Rebuild from frozen 3.4 batches, using both mesh tiers exported by envelope36."""
from habitat36 import *
old=work
work=cache
assets=base/'.build35'
prior=read(base/'raport/etap34/scatter.json')
for k in ['groups','buffers','variants.json','colliders']:
    assert hashlib.sha256((old/k).read_bytes()).hexdigest()==prior['hashes'][k]
variants=read(old/'variants.json')
groups=np.fromfile(old/'groups','i').reshape(-1,7)
source=np.fromfile(old/'buffers','f').reshape(-1,16)
bodies=np.fromfile(old/'colliders','f').reshape(-1,19)
kind=np.repeat(groups[:,3],groups[:,5])
cell=np.repeat(groups[:,0],groups[:,5])
lib=read(assets/'library.json')['meshes']
names=variants+[k for k in lib if k!='picnic']
kind[kind==len(variants)]=len(names)
atlas={**read(old/'atlas.json'),**read(assets/'atlas.json')}
models={**read(old/'library.json')['meshes'],**lib}
g=np.random.default_rng(3636)

camp=np.hypot(X+135,Z-134)
# Preserve named site and deck buffers, replace only road shoulders and P0 landscape.
guard=(H<6.32)|(bridge<4.4)|((X>=-48)&(X<=-9)&(Z>2)&(Z<16))
for site in sites[1:]:
    x,_,z=site['center'];rx,rz=site['radii_m']
    guard|=np.hypot((X-x)/(rx+2.8),(Z-z)/(rz+2.8))<1
guard|=axis_distance(X,Z,(-158,-120),(-163,-124))<1.
guard|=axis_distance(X,Z,(-290,-286),(-247,-260))<5.

gap=distance(guard,12)
grade=slope.copy()
for i in [-2,0,2]:
    for j in [-2,0,2]:grade=np.maximum(grade,np.roll(slope,(i,j),(0,1)))
wet=sat((18-H)/17+.5*np.isin(zone,[4,5])+.21*field(49,31))
dry=field(67,100)+.45*field(19,101)+.55*gz-.93*wet+.16*slope
canopy=.68*field(47,22)+field(14,32)+.33*field(5,42)+.45*density
young=field(21,51)+.71*field(6,61)-.22*canopy
under=field(34,71)+.64*field(10,81)+.49*field(3,91)+.26*wet
far={tuple(source[i,[3,11]]):i for i in np.flatnonzero(kind==len(names))}
templates=defaultdict(list)
for row in bodies:
    tag=names[int(row[18])]
    if tag not in solids:
        f=source[far[row[3],row[11]]]
        templates[tag].append((np.linalg.norm(row[:12].reshape(3,4)[:,:3],axis=0),row[12:16],np.linalg.norm(f[:12].reshape(3,4)[:,:3],axis=0),f[12:]))
# Break inherited rows, preserving isolated veterans and protected anchors.
sx,sz=source[:,3],source[:,11]
remove=(cell==20)&(((abs(sx+142.35)<1.53)&(abs(sz-133.65)<1.98))|(np.hypot(sx+141.8,sz-137.65)<1.12))
shrubs=np.isin(kind,[i for i,n in enumerate(names) if woody(n)])
ind=np.flatnonzero(shrubs)
jj,kk=ix(sx[ind],sz[ind])
edge_weight=sat(1-corridor[jj,kk]/13)
remove[ind]|=(g.random(len(ind))<sat((.24-under[jj,kk])*(.45+.84*edge_weight)))&~np.isin(zone[jj,kk],[4,5])&(kind[ind]!=25)
for i in ind[(abs(sx[ind]+134)<25)&(abs(sz[ind]-141)<30)]:
    mat=source[i,:12].reshape(3,4)[:,:3]
    if p0(float(sx[i]),float(sz[i]))<profile(names[kind[i]])[-1]*max(np.linalg.norm(mat,axis=0))+.4:remove[i]=True
deleted=set()
keep=[]
for b in bodies:
    tag=names[int(b[18])];x,z=float(b[3]),float(b[11])
    if tag not in solids and b[16]!=20001:
        j,k=round(z)+500,round(x)+500
        dist=p0(x,z)
        kill=False
        if dist<16 or corridor[j,k]<12:
            mat=b[:12].reshape(3,4)[:,:3]
            a,h,c=np.linalg.norm(mat,axis=0)
            lean=np.hypot(mat[0,1],mat[2,1])/h
            width=spread(tag,max(a,c),h,lean,grade[j,k],at(x,z)-b[7],4.3)
            kill=dist<width or edge(x,z)<width+.08
            if corridor[j,k]<10 and not kill and zone[j,k] not in [4,5]:
                kill=g.random()<max(0,.35-canopy[j,k])*.42*(1 if b[14]<12 else .48)
        if kill:
            deleted.add((x,z));remove[far[x,z]]=True
            continue
    keep.append(b)
bodies=np.array(keep)
for i in np.flatnonzero((cell==32)&(kind<len(names))):
    if (sx[i],sz[i]) in deleted:remove[i]=True
print('thinned',len(deleted),'trees and',sum(remove[ind]),'shrubs',flush=True)
bins=defaultdict(list)
def put(x,z,r):bins[x//8,z//8].append((float(x),float(z),float(r)))
for b in bodies:
    name=variants[int(b[18])]
    if name in ['roots','log','stump','stump2','fallen','erratic','granite']:r=.55*math.hypot(b[13],b[15])
    else:r=min(2.2,max(.85,max(b[13],b[15])*.24))
    put(b[3],b[11],r)
def space(x,z,r):
    for i in range(int(x//8)-1,int(x//8)+2):
        for j in range(int(z//8)-1,int(z//8)+2):
            for u,v,d in bins[i,j]:
                if (x-u)**2+(z-v)**2<(r+d)**2:return False
    return True

# Distance to existing canopy provides shade and seed sources.
occupied=np.zeros_like(guard)
occupied[ix(bodies[:,3],bodies[:,11])]=True
shade=sat(1-distance(occupied,9)/9)
labels=[];extra=[];physics=[];sizes=[];minimum=20.;counts=Counter()
theta=np.arange(24)*math.pi/12
cs=np.cos(theta);sn=np.sin(theta)
def place(x,z,tag,sc):
    global minimum
    if max(abs(x),abs(z))>496:return False
    j=round(z)+500;k=round(x)+500
    if slope[j,k]>.43 or guard[j,k]:return False
    tree=tag in atlas or tag in templates
    rock=tag.startswith(('crag','moss35'))
    axis=np.full(3,sc)
    rad=0
    if tree:
        if tag in atlas:
            m=models[tag];rad=m['radius']*sc;dims=np.array(m['size'])*sc
            slot,h,w,tip=atlas[tag]
            proxy=axis*[h*.5,h,h*.5];params=[slot,1.,2*w/h,tip/h]
        else:
            samples=templates[tag]
            a,v,f,t=samples[g.integers(len(samples))]
            axis=a*sc;rad=v[0]*sc;dims=v[1:]*sc;proxy=f*sc;params=list(t)
        r=min(2.18,max(.81,.17*max(dims[0],dims[2])+rad+.33))
    else:r=.26
    if not space(x,z,r):return False
    tilt=g.uniform(-.019,.019)
    depth=.105+rad*slope[j,k] if tree else .31*sc*models[tag]['size'][1] if rock else .038
    low=spread(tag,max(axis[0],axis[2]),axis[1],abs(tilt),grade[j,k],depth,4.35)
    if gap[j,k]<min(low,3.)+1.12 or p0(x,z)<=low+.12:return False
    d=edge(x,z)
    clearance=max(.18,rad+.32-low) if tree else .04
    if d<low+clearance:return False
    if d<low+2:
        if np.min(edge_distance(x+low*cs,z+low*sn))<clearance+.13:return False
    y=at(x,z);uid=2000000+len(extra)
    yaw=g.uniform(0,math.tau);c=math.cos(yaw);s=math.sin(yaw)
    u=math.cos(tilt);v=math.sin(tilt)
    rot=np.array([[c*u,-c*v,s],[v,u,0],[-s*u,s*v,c]])
    pos=[x,y-depth,z];tone=g.uniform(.79,1.05);idx=names.index(tag)
    tr=np.column_stack((rot*axis,pos)).ravel().tolist()
    extra.append(tr+[tone*.97,tone,tone*.98,uid]);labels.append(idx);sizes.append(32 if tree else 20)
    if tree:
        put(x,z,r)
        params[1]=tone
        extra.append(np.column_stack((rot*proxy,pos)).ravel().tolist()+params)
        labels.append(len(names));sizes.append(32)
        physics.append(tr+[rad,*dims,uid,int(zone[j,k]) or 7,idx])
    minimum=min(minimum,d-low)
    counts[tag]+=1
    return True

for x,z,name,sc in [(-132,122,'spruce_old',.94),(-146,128,'spruce_old',.91),(-119,133,'pine_large_1',.82),(-126,125,'picea22',1.25),(-149,136,'spruce_old',.89),(-139,122,'alpine',1.12)]:
    place(x,z,name,sc)
# Sample continuous habitats in world space. Extra trials in disturbed soil
# compensate for rejected footprints. Species and age use no road coordinates.
habitat=(zone>0)|(corridor<11)|(camp<45)
allowed=habitat&(gap>1.3)&(slope<.43)
exposure=sat(.49+.35*canopy+.16*shade)
lottery=(.115+.28*sat(1-corridor/13)+.13*sat(1-camp/58))*exposure
lottery*=np.where(np.isin(zone,[4,5]),.22,1.)
pool=np.argwhere(allowed&(g.random(H.shape)<lottery))
pine=['pine_large_1','pine_large_2','wildpine','pine_medium_1','pine_big_2','pine_big_1','spruce_old']
cold=['spruce_old','spruce_old','spruce_old','alpine','alpine','abies','abies','spruce_dense','fir1','noble']
for j,k in pool[g.permutation(len(pool))]:
    x=k-500+g.uniform(-.49,.49);z=j-500+g.uniform(-.49,.49)
    arid=dry[j,k]+g.normal(0,.27)>.22
    group=pine if arid else cold
    tag=group[g.integers(len(group))]
    if wet[j,k]>.76 and g.random()<.54:tag='willow'
    elif young[j,k]+g.normal(0,.32)>.57:
        tag='pine_small_1' if arid else g.choice(['fir3','fir4','fir5','fir6','spruce_young'])
    elif g.random()<.012:tag='picea22'
    place(x,z,tag,g.uniform(.77,1.15))
print('planted',len(physics),flush=True)
mass=sat(.37+under*.55+.21*shade)
pool=np.argwhere(allowed&(g.random(H.shape)<(.04+.065*sat(1-corridor/11))))
for j,k in pool:
    x=k-500+g.random()-.5;z=j-500+g.random()-.5
    arid=dry[j,k]>.18
    if g.random()<.047:
        tag=('crag35'+str(g.integers(2))) if g.random()<.25 else 'moss35'+str(g.integers(6))
        place(x,z,tag,g.uniform(.08,.27))
    if g.random()>mass[j,k]:continue
    if under[j,k]>.04 and g.random()<.54:
        if young[j,k]>.25 and wet[j,k]<.6:tag='sap35'
        elif arid:tag='pinebush' if young[j,k]<0 else 'brush35'
        elif wet[j,k]>.54:tag='bush'+str(g.integers(15)).zfill(2)
        else:tag=g.choice(['brush35','shrub','brush','sap35'])
    elif arid:tag='heath'
    elif g.random()<.6:tag='fern35'+str(g.integers(4))
    else:tag=g.choice(['bracken','polypody','shade2','shade4','fern'])
    width=g.uniform(.52,2.38)
    for _ in range(g.integers(1,6)):
        u,v=g.normal([x,z],[width,width*.64])
        place(u,v,tag,g.uniform(.57,1.16))
# Keep the original table clearance and bare soil inside the ring.
lost=Counter(names[t] for t in kind[remove] if t<len(names))
cell=cell[~remove];kind=kind[~remove];source=source[~remove]
bodies=np.vstack([bodies,physics]).astype('f')
forest=[(cell,kind,source)]
sizes=np.array(sizes);extra=np.array(extra,'f');labels=np.array(labels)
for size in [20,32]:
    t=sizes==size;forest.append((sizes[t],labels[t],extra[t]))
# Preserve the old per-cell permutation for unchanged sets, especially balanced grass.
table=[];offset=0;bounds=[]
with (work/'buffers').open('wb') as file:
    for size in (20,32,128):
        chunks=[(k[c==size],f[c==size]) for c,k,f in forest if c[0]==size or f is source]
        k=np.concatenate([q[0] for q in chunks])
        buf=np.vstack([q[1] for q in chunks])
        x=np.floor(buf[:,3]/size).astype('i');z=np.floor(buf[:,11]/size).astype('i')
        group=((x+64)*128+z+64)*256+k
        order=np.argsort(group,kind='stable')
        buf[order].tofile(file)
        cuts=np.r_[0,np.flatnonzero(np.diff(group[order]))+1,len(group)]
        for lo,hi in zip(cuts[:-1],cuts[1:]):
            j=order[lo]
            if size==20 and k[j]>=42:
                centers=buf[order[lo:hi]][:,[3,7,11]]
                mid=(centers.min(0)+centers.max(0))*.5
                dist=np.linalg.norm(centers-mid,axis=1).max()
                bounds.append([*mid,dist])
            else: bounds.append([0.,0.,0.,-1.])
            table.append([size,x[j],z[j],k[j],offset+lo,hi-lo,round(float(np.mean(buf[order[lo:hi],7])))])
        offset+=len(buf)
np.asarray(bounds,'<f').tofile(work/'bounds')
np.asarray(table,'<i').tofile(work/'groups')
bodies.tofile(work/'colliders')
(work/'variants.json').write_text(json.dumps(names))


summary={k:prior[k] for k in ['zones','notes','omitted','instances']}
for tag,n in lost.items():summary['instances'][tag]-=n
for tag,n in counts.items():summary['instances'][tag]=summary['instances'].get(tag,0)+n
num=19202-len(deleted)+len(physics)
summary.update(seed=3636,physical_trees=num,planted=num-1,added=num-11642,shapes=len(bodies),thinned=len(deleted),new_stems=len(physics),extra=dict(counts),removed=dict(lost),clearance=minimum,camp=sum(math.hypot(q[3]+135,q[11]-134)<=50 and names[int(q[18])] not in solids for q in bodies))
summary['hashes']={f:hashlib.sha256((work/f).read_bytes()).hexdigest() for f in ('buffers','groups','colliders','variants.json','bounds')}
print('total',num,'camp',summary['camp'],'lost',lost)
(work/'scatter.json').write_text(json.dumps(summary,default=float))
