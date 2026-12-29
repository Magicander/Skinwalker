"""Deterministic stage 3.4. Rebuild only from the saved 3.1 field, never from this stage's own output."""
from survey34 import *
from collections import Counter,defaultdict
if '--stage34' not in sys.argv:raise RuntimeError('use --stage34')
verify='--verify' in sys.argv
folder=next(p for p in (Path("krucze_ref_034"),Path("Krucze_Etap34/krucze_ref_034")) if p.exists())
data=read(folder/'dane.json')
prior=base/'raport/etap31'
assert hashlib.sha256((prior/'trunks.csv').read_bytes()).hexdigest()==data['trunks_sha256']
def rows(path):
    with path.open(encoding='utf-8-sig') as f:return list(csv.DictReader(f))
adds=rows(folder/'dosadzenia.csv')
changes=rows(folder/'zamiany.csv')
ledger=rows(prior/'trunks.csv')
assert (len(ledger),len(adds),len(changes))==(11642,7567,1524)
lib=read(work/'library.json')['meshes']
atlas=read(work/'atlas.json')
names=variants+list(lib)
kind=np.repeat(groups[:,3],groups[:,5])
cell=np.repeat(groups[:,0],groups[:,5])
kind[kind==len(variants)]=len(names)
basehash=read(prior/'scatter.json')
for buf,name in [(source,'buffers'),(groups,'groups'),(bodies,'colliders')]:
    assert hashlib.sha256(buf.tobytes()).hexdigest()==basehash['hashes'][name]
tree=(bodies[:,18]<19)|(bodies[:,18]==129)|(bodies[:,18]==131)
lookup={int(source[k,15]):k for k in np.flatnonzero((cell==32)&(kind<len(variants)))}
far={(source[k,3],source[k,11]):k for k in np.flatnonzero((cell==32)&(kind==len(names)))}
index_by_id={int(bodies[i,16]):i for i in np.flatnonzero(tree)}
assert len(lookup)==len(far)==len(index_by_id)==11642
for r in ledger:
    uid=int(r['ID'])
    b=bodies[index_by_id[uid]]
    assert variants[int(b[-1])]==r['after'] and (b[3],b[11])==(float(r['X_after']),float(r['Z_after']))
    assert np.array_equal(source[lookup[uid],:12],b[:12])
templates={k:np.flatnonzero(bodies[:,18]==k) for k in range(19)}
original_bodies=bodies.copy()
# P0 was the only site covering this interior. Reconstruct the independent
# road and trail margins from the actual quarter-metre distance channels.
dx=X+135;dz=Z-134
camp=np.hypot(dx,dz)
p0=np.hypot(dx/22,dz/18)
local=p0<.988
a,b=np.where(local)
xx=X[a,b];zz=Z[a,b]
near_road=np.zeros_like(exclude)
near_road[a,b]=edge_distance(xx,zz)<1.70
paths=next(d for d in (Path("krucze_ref_02"),Path("Krucze_Etap2/krucze_ref_02")) if d.exists())
routes=read(paths/'trasy.json')['routes']
for route in routes:
    axis=np.array(route['axis'])-500
    for v,u in zip(axis,axis[1:]):
        if math.hypot(v[0]+135,v[1]-134)>32:continue
        near_road[a,b]|=axis_distance(xx,zz,v,u)<route['width_m']*.5+(2.2 if route['width_m']>3 else 1.8)
fire=np.hypot(X+141,Z-138)<3.15
walk=axis_distance(X,Z,(-137,136),(-139,141))<1.6
spawn=np.hypot(X+138.8431,Z-138.3409)<1.35
c=math.cos(.62);s=math.sin(.62)
u=dx*c-dz*s;v=dz*c+dx*s
van=((abs(u)<1.86)&(abs(v+.47)<3.31))|((abs(u)<.79)&(abs(v-2.8)<1.08))|((abs(u+1.65)<1.1)&(abs(v-1.1)<1.28))
blocked=near_road|fire|walk|spawn|van
# The separate grass mask permits low foreground outside the tyre and access envelopes.
inner_camp=np.hypot(dx/12.6,dz/10.3)<1.+.094*np.cos(np.arctan2(dz,dx)*3)+.075*np.sin(dx*.46+dz*.4)
opened=local&~blocked&~inner_camp
protected=mask.copy()
protected[opened]=False
protected|=blocked
protected|=(axis_distance(X,Z,(-158,-120),(-163,-124))<.96)
grassmask=exclude.copy()
grassmask[local]=blocked[local]
grassmask|=blocked
# Sample a complete projected disc against all intersecting mask pixels.
def clear(x,z,r,grid):
    if max(abs(x),abs(z))+r>=499.45:return False
    x+=500;z+=500
    for j in range(math.floor(z-r+.5),math.floor(z+r+.5)+1):
        width=math.sqrt(max(0,r*r-max(abs(z-j)-.5,0)**2))
        if grid[j,math.floor(x-width+.5):math.floor(x+width+.5)+1].any():return False
    return True
# Exact transformed low crown envelope for both mesh tiers. No crown enters traffic.
solid=protected|(H<6.12)
bins=defaultdict(list)
def insert(x,z,reach,hard=0):bins[math.floor(x/8),math.floor(z/8)].append((x,z,reach,hard))
for i,row in enumerate(bodies):
    x,z=float(row[3]),float(row[11])
    if tree[i]:insert(x,z,max(row[13],row[15])*.5)
    else:insert(x,z,0,math.hypot(row[13],row[15])*.5+.64)
def spaced(x,z,reach):
    for i in range(math.floor(x/8)-1,math.floor(x/8)+2):
        for j in range(math.floor(z/8)-1,math.floor(z/8)+2):
            for u,v,r,h in bins[i,j]:
                gap=h if h else max(3.65,.53*(reach+r))
                if (x-u)**2+(z-v)**2<gap**2:return False
    return True
def rot(yaw,tilt):
    c,s=math.cos(yaw),math.sin(yaw)
    a,b=math.cos(tilt),math.sin(tilt)
    return np.array([[c*a,-c*b,s],[b,a,0],[-s*a,s*b,c]])
def choose(group,x,z,g):
    if group=='spruce_hd':return 'norway'
    if group=='fir':return 'fir'+str(int(g.choice([1,2,3,4,5,6,7,8,9],p=[.18,.18,.16,.13,.11,.14,.04,.03,.03])))
    if group=='pine':return variants[int(g.choice([5,6,7,10,10,11]))]
    if group=='existing_wet':return 'willow'
    if group=='existing_conifer':return variants[int(g.choice([5,7,10,15,16,17,17]))]
    return 'abies'
# Each prototype has a close and a matching distant transform with identical root.
def sample(tag,sc,yaw,g):
    tilt=g.uniform(-.037,.037)
    tone=g.uniform(.86,1.08)
    mat=rot(yaw,tilt)
    if tag in atlas:
        m=lib[tag]
        scale=sc*(g.uniform(.66,1.02) if tag=='abies' else g.uniform(.93,1.13))
        axis=mat*scale
        radius=m['radius']*scale
        dims=np.array(m['size'])*scale
        slot,height,width,tip=atlas[tag]
        distant=axis*[height*.5,height,height*.5]
        params=[slot,tone,2*width/height,tip/height]
        reach=max(m['near_reach'],m['mid_reach'])*scale+.16
        depth=.046 if dims[1]<2.5 else .10
    else:
        o=original_bodies[g.choice(templates[variants.index(tag)])]
        f=source[far[o[3],o[11]]]
        axis=mat*np.linalg.norm(o[:12].reshape(3,4)[:,:3],axis=0)*sc
        radius=o[12]*sc
        dims=o[13:16]*sc
        distant=mat*np.linalg.norm(f[:12].reshape(3,4)[:,:3],axis=0)*sc
        params=[f[12],tone,*f[14:]]
        reach=max(dims[0],dims[2])*.52+.15
        depth=.17
    return axis,distant,params,radius,dims,reach,depth,tone
extra=[];tags=[];physics=[];log=[];skips=[];apron=[]
def place(uid,x,z,tag,model,old=None,mode="csv",start=None):
    axis,distant,params,radius,dims,reach,depth,tone=model
    j,k=round(z)+500,round(x)+500
    h=at(x,z)
    y=h-min(.57,depth+radius*slope[j,k])
    pos=[x,y,z]
    visual=np.r_[np.column_stack((axis,pos)).ravel(),tone*.965,tone*1.012,tone*.984,uid]
    proxy=np.r_[np.column_stack((distant,pos)).ravel(),params]
    code=names.index(tag)
    area=int(zone[j,k]) or 7
    body=np.r_[visual[:12],radius,dims,uid,area,code]
    if old is not None:
        i=lookup[uid];f=far[x,z]
        kind[i]=code;source[i]=visual;source[f]=proxy
        bodies[old]=body
    else:
        insert(x,z,reach)
        tags.extend((code,len(names)));extra.extend((visual,proxy));physics.append(body)
    if local[j,k]:apron.append(uid)
    log.append([uid,mode,x,z,tag,area,round(float(h),4),round(float(radius),3),round(float(reach),3),*(start or (x,z))])
# Never move a replacement. On a constrained site, use a small fir or a high, open pine.
for row in changes:
    uid=int(row['id']);x=float(row['x']);z=float(row['z'])
    i=index_by_id[uid]
    assert (bodies[i,3],bodies[i,11])==(x,z) and variants[int(bodies[i,-1])]==row['old'] and row['old'].startswith('birch')
    g=rng(uid);tag=choose(row['group'],x,z,g)
    for choice,sc in [(tag,1.),(tag,.85),('fir5',.89),('fir8',.8),('pine_medium_1',.84)]:
        m=sample(choice,sc,g.uniform(0,math.tau),g)
        reach=m[5] if choice in atlas or choice=='willow' else m[3]+.36
        if clear(x,z,reach,solid):break
    else:
        # Keep the trunk envelope of this previously validated birch.
        choice='pine_medium_1';m=sample(choice,.74,g.uniform(0,math.tau),g)
        assert clear(x,z,m[3]+.22,exclude)
    place(uid,x,z,choice,m,i,"replace")
# Per-candidate random streams keep variants stable independently of sector order.
def attempt(uid,x,z,group,yaw,scale,custom=False):
    g=rng(uid)
    tag=group if custom else choose(group,x,z,g)
    locations=[(x,z)]
    for radius in ([.65,1.35,2.4] if custom else [1.55,3.35,5.5,8.5,12.,15.]):
        first=g.uniform(0,math.tau)
        for t in range(16):
            ang=first+t*math.tau/16
            locations.append((round(x+math.cos(ang)*radius,2),round(z+math.sin(ang)*radius,2)))
    for choice,size in [(tag,scale),('fir'+str(4+uid%2),.89),('fir'+str(7+uid%3),.93)]:
        model=sample(choice,size,yaw,g)
        reach=model[5]
        for u,v in locations:
            if max(abs(u),abs(v))>498:continue
            k=round(u)+500;j=round(v)+500
            if (not custom and (zone[j,k]==0 or local[j,k])) or protected[j,k] or H[j,k]<6.37 or slope[j,k]>.59:continue
            if zone[j,k]==4 and slope[j,k]>.40:continue
            if not spaced(u,v,reach) or not clear(u,v,reach,solid):continue
            place(uid,u,v,choice,model,mode="P0" if custom else "csv",start=(x,z))
            return
    skips.append((uid,x,z,tag))
for n,row in enumerate(adds):
    attempt(30000+n,float(row['x']),float(row['z']),row['group'],math.radians(float(row['yaw_deg'])),float(row['scale']))
# Peninsulas of young growth, with the trail side left open.
for n,(x,z,t) in enumerate([(-145,123,'fir6'),(-142,120,'norway'),(-139,124,'fir7'),(-136,119,'fir3'),(-131,122,'fir5'),(-127,126,'fir2'),(-121,128,'norway'),(-119,133,'fir4'),(-121,137,'fir8'),(-149,126,'fir7'),(-147,131,'fir9'),(-152,141,'fir4'),(-147,146,'fir7'),(-124,122,'fir9'),(-133,124,'fir8'),(-150,123,'fir4')]):
    attempt(40000+n,x,z,t,n*2.39,.97,True)
print('extra',len(physics),'skipped',len(skips),'apron',len(apron),Counter(r[4] for r in log),flush=True)
bodies=np.vstack([bodies,physics]).astype('<f')
forest=[(cell,kind,source),(np.full(len(tags),32),np.array(tags),np.array(extra,'f'))]

# Leave all existing understory, introduce reed-grass islands with lower companion tufts.
def grass():
    g=rng(731)
    cloud=field(5,525)*.55+field(2,728)*.68+field(1,811)*.23
    m=(camp<24)&(cloud>-.41)
    band=np.zeros_like(m)
    for route in routes[:3]:
        path=np.array(route['axis'])-500
        for x,z in path[::3].round().astype(int):
            band[max(z+491,0):z+510,max(x+491,0):x+510]=True
    m|=band&(cloud>.16)&(slope<.32)&(H>7.)
    m&=~grassmask
    j,k=np.where(m)
    q=(np.column_stack((k-500,j-500))/.36).round().astype('i')
    q=np.unique(np.repeat(q,9,axis=0)+np.tile(np.mgrid[-1:2,-1:2].reshape(2,9).T,(len(q),1)),axis=0)
    x,z=(q*.36+g.uniform(-.12,.12,q.shape)).T
    j,k=ix(x,z)
    home=camp[j,k]<24
    sel=(abs(x)<498)&(abs(z)<498)&m[j,k]&(g.random(len(x))<np.where(home,.69,.22)+cloud[j,k]*.59)
    x,z,j,k,home=[u[sel] for u in (x,z,j,k,home)]
    intensity=sat(.46+cloud[j,k]*.74+g.normal(0,.22,len(x)))
    sc=.59+.71*intensity
    sc+=.22*(home&(camp[j,k]>11)&(g.random(len(x))<.045))
    tags=g.choice(['clearing','clumps','tuft','bent','grass','weed1','broad2'],len(x),p=[.43,.13,.12,.11,.13,.06,.02])
    good=np.array([clear(a,b,r,grassmask) for a,b,r in zip(x,z,np.where(tags=='broad2',1.3,.71*sc+.085))])
    x,z,j,k,home,tags,sc=[u[good] for u in (x,z,j,k,home,tags,sc)]
    # Existing meshes already have individual scale distributions and vertex colours.
    extra_counts={}
    for tag in np.unique(tags):
        idx=names.index(tag)
        t=tags==tag;n=int(t.sum())
        if tag in ['clearing','clumps']:
            a=np.zeros((n,16),'f')
            a[:,:12].reshape(n,3,4)[:,:,:3]=np.array([rot(yaw,0) for yaw in g.uniform(0,math.tau,n)])*sc[t,None,None]
            a[:,12:15]=g.uniform(.70,1.14,(n,1))*[.79,1.12,.66]
        else:
            samples=np.flatnonzero((kind==idx)&(cell==20))
            a=source[g.choice(samples,n)].copy()
            a[:,:12].reshape(n,3,4)[:,:,:3]*=.86 if tag!='broad2' else .61
        a[:,3]=x[t];a[:,11]=z[t]
        a[:,7]=at(x[t],z[t])-(.028 if tag in ['clearing','clumps'] else .017)
        a[:,15]=np.arange(n)+14500000
        forest.append((np.full(n,20),np.full(n,idx),a))
        extra_counts[str(tag)]=n
    # Loose groups of bushes under the new trees, not a continuous edge hedge.
    understory=read(prior/'library.json')['meshes']
    for i,tag in enumerate(['shade0','shade1','shade4','sun0','broad2','bush04']):
        idx=names.index(tag)
        samples=np.flatnonzero((kind==idx)&(cell==20))
        plants=[]
        m=understory[tag]
        reach=math.hypot(*m['near_extent'][::2])
        for r in log:
            if math.hypot(r[2]+135,r[3]-134)>31 or g.random()<.25:continue
            for _ in range(3 if i<4 else 1):
                u,z0=g.normal([r[2],r[3]],1.61)
                if not 9.3<math.hypot(u+135,z0-134)<24:continue
                scale=g.uniform(.76,1.29)
                if not clear(u,z0,reach*scale+.1,grassmask):continue
                a=source[g.choice(samples)].copy()
                a[:12].reshape(3,4)[:,:3]=rot(g.uniform(0,math.tau),.015)*scale
                a[[3,7,11]]=u,at(u,z0)-.038,z0
                a[15]=15000000+len(plants)
                plants.append(a)
        if plants:
            forest.append((np.full(len(plants),20),np.full(len(plants),idx),np.array(plants,'f')))
            extra_counts[tag]=extra_counts.get(tag,0)+len(plants)
    print('grass',extra_counts,'near P0',int(home.sum()),flush=True)
    return dict(by_species=extra_counts,camp=int(home.sum())+sum(extra_counts.values())-len(x),height_m=[round(float(v),3) for v in np.percentile(sc[tags=='clearing']*.7,[0,50,100])])
tall=grass()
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

# Independent accounting by physical IDs, never by LOD rows.
planted=len(physics)
summary=basehash.copy()
orig=basehash["instances"].copy()
instances=Counter(orig)
for row in changes:instances[row['old']]-=1
for row in log:instances[row[4]]+=1
instances.update(tall['by_species'])
assert sum(instances[k] for k in variants[:5])==960
counted=[b for b in bodies if int(b[18])<19 or int(b[18]) in (129,131) or int(b[18])>=len(variants)]
assert len(counted)==11642+planted==len(set(b[16] for b in counted))
def within(rows,r):return sum(math.hypot(b[3]+135,b[11]-134)<=r for b in rows)
p0count=within(counted,54)
before=within(original_bodies[tree],54)
# Independent nearest-neighbour test across all old and new centres.
centres=np.array([[b[3],b[11]] for b in counted])
minimum=999.
for off in range(11642,len(centres),160):
    delta=centres[off:off+160,None,:]-centres[None,:,:]
    d=delta[:,:,0]**2+delta[:,:,1]**2
    i=np.arange(len(d))
    d[i,off+i]=1e8
    minimum=min(minimum,math.sqrt(d.min()))
assert minimum>=3.64999
# Stage 3 retained original rejection statistics. Keep the candidate pools separate.
summary.update(instances=dict(instances),seed=3434,groups=len(table),shapes=len(bodies),physical_trees=len(counted),
 planted=11641+planted,added=planted,replacements=len(changes),cohort=dict(Counter(r[4] for r in log)),
 birches=960,camp_before=before,camp_after=p0count,camp_inner=apron,grass=tall,
 variants=len(names),nearest=minimum,moved=sum(r[2:4]!=r[-2:] for r in log),skipped=skips)
def csvfile(name,header,rows):
    with (work/name).open('w',newline='') as fp:
        tab=csv.writer(fp);tab.writerow(header);tab.writerows(rows)
csvfile('trunks.csv',['ID','X','Z','zone','species','radius'],[[int(b[16]),b[3],b[11],int(b[17]),names[int(b[18])],b[12]] for b in counted])
csvfile('changes.csv',['ID','mode','X','Z','species','zone','terrain','radius','crown','startX','startZ'],log)
np.stack([opened,blocked,protected,grassmask]).astype('u1').tofile(work/'masks')
keys=('buffers','groups','colliders','variants.json','bounds','trunks.csv','changes.csv','masks')
summary['hashes']={f:hashlib.sha256((work/f).read_bytes()).hexdigest() for f in keys}
text=json.dumps(summary,indent=2,sort_keys=True,default=int)
if verify:
    assert text==(report/'scatter.json').read_text(encoding="utf-8")
    print("DETERMINISTIC",summary['hashes'])
else:
    import shutil
    (work/'scatter.json').write_text(text,encoding="utf-8")
    for f in ['scatter.json','trunks.csv','changes.csv','library.json','atlas.json','masks']:shutil.copyfile(work/f,report/f)
print('totals',len(counted),before,p0count,minimum,offset)
