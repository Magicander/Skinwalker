"""Offline 3.7 pass over the immutable 3.6 field. Seed 3707."""
from habitat36 import *
from roots37 import root_mesh
work=base/'.build37'
prior=read(cache/'scatter.json')
for k,h in prior['hashes'].items():assert hashlib.sha256((cache/k).read_bytes()).hexdigest()==h
names=read(cache/'variants.json')
old_count=len(names)
source=np.fromfile(cache/'buffers','f').reshape(-1,16)
groups=np.fromfile(cache/'groups','i').reshape(-1,7)
bodies=np.fromfile(cache/'colliders','f').reshape(-1,19)
kind=np.repeat(groups[:,3],groups[:,5]);cell=np.repeat(groups[:,0],groups[:,5])
models=read(work/'library.json')['meshes']
atlas=read(work/'atlas.json')
names+=list(models)
kind[kind==old_count]=len(names)
for tag in models:
    tri=np.fromfile(work/(tag+'.tri'),'<f').reshape(-1,3,3)
    bins=np.zeros(200)
    np.maximum.at(bins,np.clip(np.floor(tri[:,:,1].min(1)*5).astype(int),0,199),np.hypot(tri[:,:,0],tri[:,:,2]).max(1))
    profiles[tag]=np.maximum.accumulate(bins)
g=np.random.default_rng(3707)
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

def root(r):return (float(r[3]),float(r[11]))
def grid(x,z):return round(z)+500,round(x)+500
def tagof(b):return names[int(b[18])]
def around(x,z,dist):
    i,j=int(x//10),int(z//10);n=math.ceil(dist/10)
    for a in range(i-n,i+n+1):
        for c in range(j-n,j+n+1):
            for ix,u,v in spatial[a,c]:
                d=(x-u)**2+(z-v)**2
                if d<=dist**2:yield d,ix
spatial=defaultdict(list)
def register(i,x,z):spatial[int(x//10),int(z//10)].append((i,x,z))
far={root(source[i]):i for i in np.flatnonzero(kind==len(names))}
near={root(source[i]):i for i in np.flatnonzero((kind<len(names))&(cell==32))}
templates=defaultdict(list)
for i,r in enumerate(bodies):
    register(i,*root(r))
    if tagof(r) not in solids:templates[tagof(r)].append((r.copy(),source[far[root(r)]].copy()))
adults={i for i,r in enumerate(bodies) if r[14]>=12 and tagof(r) not in solids}
hood={i:[j for d,j in sorted(around(*root(bodies[i]),18)) if j in adults][:8] for i in sorted(adults)}
def score(ids):return max(Counter(tagof(bodies[j]) for j in ids).values())
before=Counter(score(ids) for ids in hood.values())
worst=max(hood,key=lambda i:score(hood[i]))
print('before',before,'worst',root(bodies[worst]),flush=True)
def clear(x,z,reach,traffic=.22):
    j,k=grid(x,z)
    if max(abs(x),abs(z))>496 or guard[j,k] or p0(x,z)<=reach+.24 or gap[j,k]<=min(3,reach)+1.15:return False
    if corridor[j,k]>reach+2:return True
    if edge(x,z)<reach+traffic:return False
    return edge_distance(x+reach*cs,z+reach*sn).min()>traffic+.12
angles=np.arange(24)*math.pi/12;cs=np.cos(angles);sn=np.sin(angles)
def orientation(yaw,pitch):
    c,s=math.cos(yaw),math.sin(yaw);u,v=math.cos(pitch),math.sin(pitch)
    return np.array([[c*u,-c*v,s],[v,u,0],[-s*u,s*v,c]])
def transform(mat,pos):return np.column_stack((mat,pos)).ravel().tolist()
def tree(tag,x,z,uid,area,height):
    j,k=grid(x,z)
    if tag in atlas:
        m=models[tag];scale=height/m['size'][1];axis=np.full(3,scale)
        rad=m['radius']*scale;dims=np.array(m['size'])*scale
        slot,h,w,tip=atlas[tag];proxy=axis*[h/2,h,h/2];params=[slot,1.,2*w/h,tip/h]
    else:
        samples=templates[tag];b,f=samples[g.integers(len(samples))]
        scale=height/b[14]
        if scale<.74 or scale>1.3:return
        axis=np.linalg.norm(b[:12].reshape(3,4)[:,:3],axis=0)*scale
        proxy=np.linalg.norm(f[:12].reshape(3,4)[:,:3],axis=0)*scale
        params=list(f[12:]);rad=b[12]*scale;dims=b[13:16]*scale
    tilt=g.uniform(-.022,.022);depth=.12+rad*slope[j,k]
    low=spread(tag,max(axis[0],axis[2]),axis[1],abs(tilt),grade[j,k],depth,4.35)
    if not clear(x,z,max(low,rad+.32)):return
    if any(.001<d<(rad+bodies[i,12]+.25)**2 for d,i in around(x,z,3) if i<len(bodies)):return
    rot=orientation(g.uniform(-math.pi,math.pi),tilt)
    pos=[x,at(x,z)-depth,z];tone=g.uniform(.82,1.04);params[1]=tone
    tr=transform(rot*axis,pos)
    return tr+[tone*.97,tone,tone*.96,uid],transform(rot*proxy,pos)+params,tr+[rad,*dims,uid,area,names.index(tag)]
changed={}
pine=['george','pine_big_1','pine_big_2','pine_big_3','wildpine','pine_medium_1']
fir=['tevy','alpine','spruce_dense','abies','picea22']
for i in sorted(hood,key=lambda i:-score(hood[i])):
    ids=hood[i]
    freq=Counter(tagof(bodies[j]) for j in ids)
    prev,n=freq.most_common(1)[0]
    if n<4 or prev.startswith(('birch','snag','oak','spruce_broken')):continue
    for j in g.permutation(ids):
        b=bodies[j];x,z=root(b)
        if tagof(b)!=prev or b[16]==20001 or j in changed:continue
        family=pine if prev.startswith(('pine','wildpine')) else fir
        local=Counter(tagof(bodies[t]) for t in hood[j])
        candidates=sorted(family,key=lambda t:local[t]+freq[t]+g.random()-(.67 if t==family[0] else 0))
        for tag in candidates:
            if local[tag]>=3 or freq[tag]>=3:continue
            height=g.uniform(16.2,21.6) if tag!='picea22' else g.uniform(12.1,13.8)
            result=tree(tag,x,z,b[16],b[17],height)
            if result is None:continue
            source[near[x,z]],source[far[x,z]],b[:]=result
            kind[near[x,z]]=names.index(tag);changed[j]=tag
            break
        if j in changed:break
print('after',Counter(score(ids) for ids in hood.values()),Counter(changed.values()),flush=True)

# Sparse woodland cells only. Count existing low crowns and shrubs as occlusion.
def blocks(x,z):return (np.floor((x+505)/28).astype(int)*64+np.floor((z+505)/28).astype(int))
indices=blocks(bodies[:,3],bodies[:,11])
density37=Counter(indices)
young_tags=['fir4','fir5','fir6','spruce_young','noble','fir3','pine_small_1']
young_before=Counter(indices[i] for i,b in enumerate(bodies) if 2<=b[14]<=7 and tagof(b) in young_tags)
brush=np.isin(kind,[i for i,t in enumerate(names) if woody(t)])
screen=Counter(blocks(source[brush,3],source[brush,11]))
sparse={int(key) for key,n in density37.items() if 8<=n<=26 and screen[key]<105}
goal=round(.135*sum(young_before[k] for k in sparse))
print('sparse cells',len(sparse),'young target',goal,flush=True)
sizes=[];labels=[];extra=[];physics=[];young_pos=[]
def uid():return 12000000+len(extra)
def add(tag,row,size=20):
    sizes.append(size);labels.append(names.index(tag) if tag else len(names));extra.append(row)
def body(row):
    register(len(bodies)+len(physics),*root(row))
    physics.append(row)
def planted(x,z,tag,h):
    j,k=grid(x,z)
    if not clear(x,z,1.3) or slope[j,k]>.38 or any(around(x,z,2.55)):return False
    result=tree(tag,x,z,uid(),int(zone[j,k]) or 7,h)
    if result is None:return False
    row,proxy,b=result
    add(tag,row,32);add(None,proxy,32);body(b)
    return True
def detail(tag,x,z,sc):
    if max(abs(x),abs(z))>495:return
    j,k=grid(x,z)
    reach=profile(tag)[-1]*sc
    if slope[j,k]>.42 or not clear(x,z,reach+.14) or any(around(x,z,.49)):return
    yaw=g.uniform(0,math.tau)
    c,s=math.cos(yaw),math.sin(yaw)
    dx,dz=gx[j,k],gz[j,k]
    axis=np.array([c,dx*c-dz*s,-s]);axis/=np.linalg.norm(axis)
    up=np.array([-dx,1.,-dz]);up/=np.linalg.norm(up)
    mat=np.column_stack([axis,up,np.cross(axis,up)])*sc
    y=at(x,z)-min(.036,.015*sc)
    tone=g.uniform(.76,1.03)
    add(tag,transform(mat,[x,y,z])+[tone*.96,tone,tone*.94,uid()])
patch=field(29,371)
heights37={}
for t in names:
    if woody(t) or t.startswith(('broad','shade')) or t=='heath':
        heights37[t]=float(np.fromfile(cache/(t+'.tri'),'f').reshape(-1,3)[:,1].max())
for i in g.permutation(sorted(adults)):
    x,z=root(bodies[i]);j,k=grid(x,z)
    if not clear(x,z,1.2) or zone[j,k] in [0,4,5]:continue
    if indices[i] in sparse and g.random()<.54:
        u,v=g.normal([x,z],3.7)
        a,b=grid(u,v)
        if max(abs(u),abs(v))>492 or blocks(u,v) not in sparse or zone[a,b] in [0,4,5] or corridor[a,b]<4:continue
        if len(young_pos)<goal and len(list(around(u,v,8)))<6:
            tag=g.choice(['fir4','fir5','fir6','spruce_young'])
            if planted(u,v,tag,g.uniform(3.55,5.25) if tag in ['fir4','fir5'] else g.uniform(5.,6.95)):
                young_pos.append((u,v))
        if patch[a,b]>.28:family=['pinebush','heath','brush35']
        elif patch[a,b]<-.2:family=['shade'+str(g.integers(9)),'broad'+str(g.integers(4)),'shrub']
        else:family=['bush%02d'%g.integers(15),'brush','sap35']
        for t in family[:g.integers(1,4)]:
            if heights37[t]<.08:continue
            for _ in range(g.integers(1,4)):
                detail(t,*g.normal([u,v],.98),min(1.7,g.uniform(.23,.88)/heights37[t]))
    if g.random()<.105:
        u,v=g.normal([x,z],1.22)
        for _ in range(g.integers(2,6)):
            t=g.choice(['twigs','stick'+str(g.integers(9)),'billet','chip'+str(g.integers(4))])
            detail(t,*g.normal([u,v],.46),g.uniform(.56,1.17))
        if patch[j,k]<.1:
            detail('fern35'+str(g.integers(4)),u+.33,v,.81)
            detail('moss',u-.45,v,6.8)
        elif g.random()<.6:detail('tuft',u,v,.8)
    if g.random()<.009:planted(x+3.1,z-1.6,'dry37',g.uniform(3.2,5.4))
# Fill unoccupied pockets without repeatedly seeding one stand.
pockets=np.argwhere(np.isin(blocks(X,Z),list(sparse))&(zone>0)&(zone!=4)&(zone!=5)&(gap>3.5)&(corridor>4.)&(slope<.36))
accepted=Counter(int(blocks(x,z)) for x,z in young_pos)
for j,k in pockets[g.permutation(len(pockets))[:9000]]:
    if len(young_pos)>=goal:break
    x=k-500+g.uniform(-.45,.45);z=j-500+g.uniform(-.45,.45)
    sector=int(blocks(x,z))
    if sector not in sparse or accepted[sector]>=3 or len(list(around(x,z,8)))>5:continue
    tag=g.choice(['fir4','fir5','fir6','spruce_young'])
    if planted(x,z,tag,g.uniform(3.55,5.25) if tag in ['fir4','fir5'] else g.uniform(5.,6.95)):
        young_pos.append((x,z));accepted[sector]+=1
print('young added',len(young_pos),'details',sizes.count(20),flush=True)
# Low debris at both ends of a sloped trunk. Reject concave sites or obstructions.
logs=[]
def log_at(x,z,angle,tag):
    j,k=grid(x,z)
    if not clear(x,z,3.) or slope[j,k]>.3:return False
    dims=np.array([3.04,.29,.28] if tag=='log' else [4.06,1.06,1.04])
    sc=g.uniform(.78,1.1);dims*=sc
    t=np.linspace(-.5,.5,15)*dims[0]
    c,s=math.cos(angle),math.sin(angle)
    y=at(x+t*c,z+t*s)
    line=np.linspace(y[0],y[-1],len(t))
    if max(abs(y-line))>dims[1]*.19:return False
    for d,i in around(x,z,6):
        b=bodies[i] if i<len(bodies) else physics[i-len(bodies)]
        u,v=root(b)
        if axis_distance(u,v,(x+t[0]*c,z+t[0]*s),(x+t[-1]*c,z+t[-1]*s))<dims[2]*.55+(.6 if tagof(b) not in solids else 2.5):return False
    angle_y=math.atan2(y[-1]-y[0],dims[0])
    tr=transform(orientation(-angle,angle_y)*sc,[x,line[7]-.22*dims[1],z])
    key=uid()
    add(tag,tr+[.89,.88,.84,key]);body(tr+[.42*dims[1],*dims,key,int(zone[j,k]) or 7,names.index(tag)])
    logs.append((x,z,angle))
    return True
# Ground splats and branching roots share the very same local envelope.
mask37=np.zeros((2048,2048,4),'u1')
roots=defaultdict(list);picks=[];paired=[]
for i in g.permutation(sorted(adults)):
    b=bodies[i];x,z=root(b);j,k=grid(x,z)
    if b[12]<.17 or tagof(b).startswith(('snag','birch')) or zone[j,k] in [0,4,5]:continue
    if g.random()>.108+.34*slope[j,k] or not clear(x,z,2.62):continue
    if any(d>0 and (d<2.4**2 or (idx>=len(bodies) and d<4.6**2)) for d,idx in around(x,z,4.6)):continue
    size=g.uniform(1.36,2.04);yaw=g.uniform(-math.pi,math.pi)
    col,row=round((x+512)*2),round((z+512)*2)
    zz,xx=np.mgrid[row-5:row+6,col-5:col+6]
    u=(xx*.5-512-x)/size;v=(zz*.5-512-z)/size
    weight=sat(1-u*u-v*v)
    dest=mask37[row-5:row+6,col-5:col+6]
    write=weight*255>dest[:,:,3]
    dest[write]=np.stack([sat(u*.45+.5),sat(v*.45+.5),np.full_like(u,yaw/math.tau+.5),weight],-1)[write]*255
    if g.random()>.43:continue
    angle=math.atan2(-gz[j,k],-gx[j,k])+g.uniform(-1.26,1.26)
    count=0
    for limb in range(1+int(g.random()<.36)):
        variant=int(g.integers(16));direction=angle+limb*g.uniform(1.38,2.68)
        versions=[]
        for mid in [False,True]:
            pts,uv,faces=root_mesh(variant,x,z,direction,b[12],lambda x,z:0.,mid)
            pts=np.array(pts);u,v=pts[:,0],pts[:,2]
            length=np.hypot(u-x,v-z).max()
            if not clear(x,z,length+.12):break
            if any(d>0 and d<(length+.42)**2 for d,idx in around(x,z,length+.5)):break
            pts[:,1]+=at(u,v)
            versions.append((pts,np.array(uv),np.array(faces)))
        if len(versions)==2:
            roots[math.floor(x/24),math.floor(z/24)].append(versions)
            count+=1
    if count:
        picks.append((x,z,angle))
        if len(paired)<4 and count>1:
            u=x+2.55*math.cos(angle);v=z+2.55*math.sin(angle)
            if log_at(u,v,angle+1.57,'log'):paired.append((x,z,angle))
for i in g.permutation(sorted(adults)):
    if len(logs)>=76:break
    x,z=root(bodies[i])
    if zone[grid(x,z)] not in [0,4,5] and clear(x,z,2.):
        u,v=g.normal([x,z],3.)
        log_at(u,v,g.uniform(0,math.tau),'log' if g.random()<.74 else 'fallen')
mask37.tofile(work/'mask')
print('roots',len(picks),'logs',len(logs),'pair',paired[:1],flush=True)

# Weld lighting across UV wraps with area-weighted normals. Godot uses clockwise faces.
with (work/'roots').open('wb') as fp:
    for (x,z),bunch in roots.items():
        fp.write(struct.pack('<ii',x,z))
        for lod in range(2):
            streams=[];indices=[];offset=0
            for pair in bunch:
                p,t,f=pair[lod]
                p-=np.array([24*x,0,24*z])
                a,b,c=p[f].transpose(1,0,2)
                n=np.cross(b-a,c-a)
                _,weld=np.unique(p.round(5),axis=0,return_inverse=True)
                normal=np.zeros_like(p)
                for col in f.T:np.add.at(normal,weld[col],n)
                normal=normal[weld];normal/=np.maximum(1e-10,np.linalg.norm(normal,axis=1)[:,None])
                assert np.isfinite(normal).all()
                streams.append((p,normal,t));indices.append(f[:,[0,2,1]]+offset);offset+=len(p)
            f=np.vstack(indices);fp.write(struct.pack('<ii',offset,f.size))
            for vals in zip(*streams):np.vstack(vals).astype('<f').tofile(fp)
            f.astype('<i').tofile(fp)
(work/'spots.json').write_text(json.dumps(dict(group=root(bodies[worst]),young=young_pos[:12],paired=paired,roots=picks[:25],logs=logs[:8],new=[[*root(bodies[i]),t] for i,t in changed.items() if t in atlas][:30]),default=float))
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



summary={k:prior[k] for k in ['zones','notes','omitted','extra','thinned']}
num=len(near)+int((sizes==32).sum())//2
summary.update(seed=3707,physical_trees=num,planted=num-1,shapes=len(bodies),new_stems=num-19202+prior['thinned'],replaced=len(changed),clusters=dict(before))
totals=np.bincount(kind,minlength=len(names)+1)+np.bincount(labels,minlength=len(names)+1)
summary['instances']={t:int(totals[i])+prior['zones']['-1'].get(t,0) for i,t in enumerate(names)}
summary['extra'].update({tag:1 for tag in set(changed.values())})
summary['hashes']={f:hashlib.sha256((work/f).read_bytes()).hexdigest() for f in ('buffers','groups','colliders','variants.json','bounds')}
print('total',num,'changed',len(changed))
(work/'scatter.json').write_text(json.dumps(summary,default=float))
