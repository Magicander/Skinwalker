"""Deterministic understory, replacement ledger and five control layers. No source rewrites."""
from survey31 import *
from collections import Counter
if '--stage31' not in sys.argv:raise RuntimeError('use --stage31')
proto='--prototype' in sys.argv
verify='--verify' in sys.argv
lib=read(work/'library.json')['meshes']
atlas=read(work/'atlas.json')
names=variants+list(lib)
kind=np.repeat(groups[:,3],groups[:,5])
cell=np.repeat(groups[:,0],groups[:,5])
kind[kind==len(variants)]=len(names)
trees=(bodies[:,-1]<=18)
assert len(set(bodies[trees,16]))==trees.sum()==11642
basehash=read(base/'raport/etap3/scatter.json')
for data,name in [(source,'buffers'),(groups,'groups'),(bodies,'colliders')]:
    assert hashlib.sha256(data.tobytes()).hexdigest()==basehash['hashes'][name]
def grid(rows):
    a=np.zeros_like(H)
    np.add.at(a,ix(rows[:,3],rows[:,11]),1)
    return a
gap=distance(mask,14)
bank=distance(H<6,12)
canopy=grid(bodies[trees])
shade=sat(box(canopy,5)*26+box(canopy,8)*14+density*.22)
birch=sat(box(grid(bodies[bodies[:,-1]<5]),6)*76+.24*(zone==3))
logs=bodies[np.isin(bodies[:,-1],[31,36,38,39])]
rocks=bodies[np.isin(bodies[:,-1],[34,35])]
debris=sat(box(grid(logs),4)*68)
root=sat(box(canopy,2)*21)
edge=sat((10-gap)*.15)
pool=sat((box(H,6)-H)*1.6)
coarse=field(17,11)
patch=field(6,23)*.71+field(11,24)*.46
grain=field(2,25)
wet=sat((10.5-H)*.23+.46*(zone==5)+.22*shade+.29*pool+.19*patch)
exposed=sat((slope-.23)*2.65+.74*(zone==4)+.48*(H>88))
turn=np.hypot(X+104,Z-100)
camp=np.hypot(X+152,Z-121)
storm=(zone==6)|(np.hypot(X-223,Z-225)<55)|(np.hypot(X-334,Z-103)<43)
ruts=(np.hypot(X-397,Z+96)<78)|storm
lake=(bank<4.2+patch)&(slope<.52)
prototype=(X>-185)&(Z>0)&(X<0)&(Z<178)
# Keep old dominant substrate, replace only one slot locally. No material reads in the road shader.
old=a[1][inner]
dominant=np.where(((old>>14)&255)>128,(old>>22)&31,old>>27)
fieldmix=patch+.27*grain+.39*coarse
layer=np.select([lake|((gap<3)&(grain>.12)&(slope>.12)),(ruts&(gap<9))|(pool>.66),
    (wet>.59)|((zone==5)&(pool>.2)),birch>.36],[17,16,15,19],default=18)
strength=np.select([layer==15,layer==16,layer==17,layer==19],
 [.42+.34*wet,.29+.35*edge+.31*pool,.41+.32*lake,.34+.43*birch],
 default=.14+.46*shade+.27*root-.22*(zone==2)-.16*exposed)
strength=sat(strength+.65*fieldmix-.14)
ok=(gap>.4)&(H>6.04)&(strength>.11)&~np.isin(dominant,[4,6,9])
if proto:ok&=prototype
patches=np.full((1536,1536,4),255,'u1')
tile=patches[inner]
tile[:,:,0]=np.where(ok,dominant,255)
tile[:,:,1]=layer
tile[:,:,2]=np.minimum(239,np.round(strength*255))
tile[:,:,3]=np.clip(200-18*root-12*wet+9*coarse-12*debris,138,211)
# Small, unreflective damp depressions painted into existing roughness, no floating meshes.
moisture=np.zeros((1536,1536),'u1')
lowland=ok&((layer==15)|(layer==16))&(slope<.078)&(gap>1.3)
moisture[inner]=np.where(lowland,224*sat((field(4,995)+grain*.37-.32)*1.45),0)
moisture.reshape(6,256,6,256).transpose(0,2,1,3).tofile(work/"wetness")
patches.reshape(6,256,6,256,4).transpose(0,2,1,3,4).tofile(work/"patches")
# Match each real trunk to its close and distant records by actual identity and coordinates.
before=bodies.copy()
near_idx=np.where((cell==32)&(kind<len(variants)))[0]
far_idx=np.where((cell==32)&(kind==len(names)))[0]
assert len(near_idx)==len(far_idx)==11642
lookup={int(source[k,15]):k for k in near_idx}
far={(source[k,3],source[k,11]):k for k in far_idx}
assert len(lookup)==len(far)==11642
swaps=[]
def replace(k,key):
    row=bodies[k]
    x,y,z=row[[3,7,11]]
    uid=int(row[16])
    a=lookup[uid];b=far[(x,z)]
    assert kind[a]==row[-1] and np.array_equal(source[a,:12],row[:12])
    geom=lib[key]
    old=variants[int(row[-1])]
    s=float(np.clip(row[14]/geom['size'][1],.78,1.04)) if key=='oak' else .94
    axis=row[:12].reshape(3,4)
    axis[:,:3]*=s/np.linalg.norm(axis[:,:3],axis=0)
    axis[1,3]=at(x,z)-(.20 if key=='oak' else .15)
    row[12]=s*geom['radius'];row[13:16]=np.array(geom['size'])*s
    row[-1]=kind[a]=names.index(key)
    source[a,:12]=row[:12]
    slot,height,width,tip=atlas[key]
    source[b,:12]=(axis*np.array([height*.5,height,height*.5,1.])).ravel()
    source[b,[12,14,15]]=slot,2*width/height,tip/height
    swaps.append([uid,float(x),float(z),old,key,round(float(row[12]),4)])
tx,tz=bodies[:,3],bodies[:,11]
tp=ix(tx,tz)
eligible=(gap[tp]>3.1)&(slope[tp]<.33)&(bank[tp]>2.5)
r=rng(307)
for x,z in [(-232,-73),(223,225),(334,103)]:
    choices=np.where(eligible&np.isin(before[:,-1],[13,14]))[0]
    k=choices[np.argmin(np.hypot(tx[choices]-x,tz[choices]-z))]
    replace(k,"split")
chosen=[]
for k in r.permutation(np.where(eligible&(bodies[:,-1]<5)&((zone[tp]==3)|(H[tp]<15))&(gap[tp]>6.8))[0]):
    if all(math.hypot(tx[k]-tx[j],tz[k]-tz[j])>25 for j in chosen):
        replace(k,'oak');chosen.append(k)
        if len(chosen)>=43:break
assert len(chosen)>0 and np.array_equal(before[:,[3,11,16]],bodies[:,[3,11,16]])
forest=[(cell,kind,source)]
# Root centres already covered by an old bush are less valuable. Prefer edges and gaps.
bushgrid=grid(source[(cell==20)&np.isin(kind,[22,23,29,30])])
oldcover=sat(box(bushgrid,4)*10)
habitat=sat(.34+.37*shade+.18*wet+.25*pool+.19*edge+.39*debris-.41*oldcover)
clusters=sat(habitat+.37*coarse+.73*patch+.17*grain+.34*(turn<25)+.52*(camp<13)-.16)
clusters*=sat(1.-.84*exposed-.31*(zone==5)-.33*(zone==7))
clusters[(zone==0)|(H<6.45)|(gap<3)|(slope>.54)]=0
# A few directly surveyed openings. Leave the eastern sightline of P0 and the approach to water open.
clusters[(np.hypot(X+45,Z-15)<14)|((Z>137)&(Z<155)&(X>-136)&(X<-113))]=0
solid=grid(bodies)>0
block=distance(solid,5)
ranges={}
examples={}
accepted=Counter()
occupied=set()
reserved=np.pad(exclude,((1,0),(1,0))).cumsum(0).cumsum(1)
def cloud(stream,prob,lo,hi,long,short,extra=()):
    r=rng(stream)
    j,k=np.where(r.random(H.shape)<prob)
    anchor=np.column_stack((k-500.+r.uniform(-.48,.48,len(j)),j-500.+r.uniform(-.48,.48,len(j))))
    if len(extra):anchor=np.vstack([anchor,np.array(extra)])
    n=len(anchor)
    ids=np.repeat(np.arange(n),r.integers(lo,hi+1,n))
    phi=r.uniform(-math.pi,math.pi,n)[ids]
    a=r.uniform(*long,n)[ids];b=r.uniform(*short,n)[ids]
    theta=r.uniform(-math.pi,math.pi,len(ids));radius=np.sqrt(r.random(len(ids)))
    u=a*radius*np.cos(theta);v=b*radius*np.sin(theta)
    return (anchor[ids,0]+np.cos(phi)*u-np.sin(phi)*v,anchor[ids,1]+np.sin(phi)*u+np.cos(phi)*v,phi,ids)
def scatter(stream,x,z,tags,s,yaw=None,tilt=.84,depth=.12,large=False,allow_wet=False,shoulder=False,apron=False):
    r=rng(stream)
    x=np.asarray(x);z=np.asarray(z)
    n=len(x)
    tags=np.broadcast_to(tags,n)
    s=np.broadcast_to(s,n)
    yaw=r.uniform(-math.pi,math.pi,n) if yaw is None else yaw
    j,k=ix(x,z)
    q=np.where((np.abs(x)<497)&(np.abs(z)<497))[0]
    j,k=j[q],k[q]
    if proto:q=q[prototype[j,k]]
    for tag in np.unique(tags):
        ids=q[tags[q]==tag]
        if not len(ids):continue
        X0=x[ids];Z0=z[ids];p=ix(X0,Z0)
        model=lib[tag]
        scale=s[ids]
        w,h,d=np.maximum(model['near_extent'],model.get('mid_extent',[0,0,0]))
        span=scale*(math.hypot(w,d)+h*tilt*slope[p])+.055
        y=at(X0,Z0)
        margin=gap[p] if not apron else np.where((X[p]>=-144)&(X[p]<=-127)&(Z[p]>141)&(Z[p]<=151),3.,0.)
        good=(margin>span+1.22)&(slope[p]<(.49 if large else .60))&(bridge[p]>4.05+span)
        if shoulder:
            # Fine gravel only on unpainted margins outside reserved sites and outside the L8 road reject.
            good&=edge_distance(X0,Z0)>span+.23
        if not allow_wet:good&=(y>6.03)&(bank[p]>span+.78)
        else:good&=y>5.72
        if large:good&=(block[p]>.91)&(zone[p]!=0)
        idx=np.where(good)[0]
        if large:
            keep=[]
            for l in idx:
                key=(round(float(X0[l])/.72),round(float(Z0[l])/.72))
                if key not in occupied:
                    occupied.add(key);keep.append(l)
            idx=np.asarray(keep,dtype=int)
        if not len(idx):continue
        ids=ids[idx]
        px,pz=x[ids],z[ids];p=ix(px,pz)
        sc=s[ids];angle=yaw[ids]
        dx=gx[p]*tilt;dz=gz[p]*tilt
        if tilt>.6:
            # Submetre twigs and stones follow the local surface, including grid-cell transitions.
            e=np.maximum(.09,span[idx]*.6)
            dx=(at(px+e,pz)-at(px-e,pz))/(2*e)*tilt
            dz=(at(px,pz+e)-at(px,pz-e))/(2*e)*tilt
        c,sn=np.cos(angle),np.sin(angle)
        normal=np.column_stack((-dx,np.ones_like(px),-dz))
        normal/=np.linalg.norm(normal,axis=1)[:,None]
        right=np.column_stack((c,c*dx-sn*dz,-sn))
        right/=np.linalg.norm(right,axis=1)[:,None]
        forward=np.cross(right,normal)
        sy=sc*r.uniform(.94,1.05,len(idx))
        if large:sy=np.minimum(sy,2.38/h)
        py=y[idx]-sy*h*depth
        if tag=='billet' or tag.startswith(('stick','chip')):
            # Fit to both ends as well as the centre to limit floating at a crease.
            reach=d*sc*.72
            ends=np.array([at(px+sn*reach*i,pz+c*reach*i)-forward[:,1]*reach*i for i in [-1,1]])
            py=np.minimum(py,ends.min(0)-sy*h*.06)
        xf=np.stack((right*sc[:,None],normal*sy[:,None],forward*sc[:,None],np.column_stack((px,py,pz))),axis=2).reshape(-1,12)
        tint=r.uniform(.76,1.16,len(idx))*(1+.10*coarse[p]-.07*shade[p])
        packed=np.column_stack((xf,tint,tint*r.uniform(.91,1.07,len(idx)),tint*.90,1000000+accepted[tag]+np.arange(len(idx)))).astype('<f')
        if not apron:
            # Final check on transformed AABBs in the installed L8 mask, after random tilt and scaling.
            projected=abs(packed[:,:12].reshape(-1,3,4)[:,::2,:3])@np.array([w,h,d])+.056
            location=packed[:,[3,11]]
            x0,z0=np.floor(location-projected+.5).astype('i').T+500
            x1,z1=np.floor(location+projected+.5).astype('i').T+501
            blocked=reserved[z1,x1]-reserved[z0,x1]-reserved[z1,x0]+reserved[z0,x0]
            packed=packed[blocked==0]
            if not len(packed):continue
        packed[:,15]=1000000+accepted[tag]+np.arange(len(packed))
        accepted[tag]+=len(packed)
        forest.append((np.full(len(packed),20,'i'),np.full(len(packed),names.index(tag),'i'),packed))
        if tag not in examples:
            px,pz=packed[:,3],packed[:,11];p=ix(px,pz)
            sample=np.argmin(np.hypot(px+107,pz-104))
            examples[tag]=[float(px[sample]),float(pz[sample]),int(zone[p][sample])]
def choose(prefix,n,id):return np.array([prefix+str(k) for k in range(n)])[np.asarray(id)%n]

# Clumps of two to six tall plants. Successive age groups share the axis but not a repeating pattern.
r=rng(90)
manual=[(-115,99),(-116,96),(-118,99),(-116,98),(-117,96),(-114,94),(-111,94),(-110,94),(-114,93),(-110,90),(-101,111),(-99,112),(-96,107),(-102,117),(-105,121),(-108,93),(-95,109),(-96,103),(-93,95),(-113,112),
 (-160,126),(-157,119),(-149,115),(-144,111),(-152,116),(-147,113),(-180,-122),(-183,-128)]
x,z,ang,group=cloud(91,clusters*.034,2,6,(2,6),(.88,2.38),manual)
bushes=np.array(['bush%02d'%j for j in range(15)])
def group_choice(g,start,total):
    return start+(g*13+r.integers(0,3,len(g)))%total
ids=group_choice(group,0,5)
# Compact asymmetric copses on the sheltered, uphill side of the R03 bend.
extra=np.array([[-113.3,94.6],[-112.4,93.7],[-113.2,92.9],[-114.64,94.2],[-114.1,92.7],
                [-115.9,95.3],[-116.3,96.2],[-114.6,96.1],[-115.7,94.3],[-113.1,91.6],
                [-119.,98.4],[-118.2,97.3],[-118.,99.2],[-117.2,98.1],[-119.9,97.4]])
scatter(89,*extra.T,bushes[np.arange(len(extra))*3%5],rng(89).uniform(1.17,1.31,len(extra)),tilt=.20,depth=.044,large=True)
scatter(92,x,z,bushes[ids],r.uniform(1.29,2.16,len(x))/np.array([lib[b]['size'][1] for b in bushes])[ids],tilt=.25,depth=.044,large=True)
w=r.choice([-1,1],len(x))*r.uniform(.46,1.88,len(x))
x1=x-np.sin(ang)*w;z1=z+np.cos(ang)*w
tag=np.where(r.random(len(x))<.32,choose('shade',9,group+r.integers(0,2,len(x))),bushes[group_choice(group,5,5)])
scatter(93,x1,z1,tag,r.uniform(.81,1.24,len(x)),tilt=.38,depth=.06,large=True)
scatter(94,x1+r.normal(0,.82,len(x)),z1+r.normal(0,.82,len(x)),bushes[group_choice(group,10,5)],r.uniform(.71,1.33,len(x)),tilt=.6,depth=.08)
sun=(shade[np.clip(ix(x,z),0,1000)[0],np.clip(ix(x,z),0,1000)[1]]<.63)
scatter(95,x1[sun]+.31,z1[sun]-.47,choose('sun',9,group[sun]),r.uniform(.8,1.36,sun.sum()),depth=.045)
# Broad ferns on sheltered slopes and in a short section of R03.
fern=sat(.09+.46*shade+.27*wet+.44*patch+.51*(turn<22)-.43*exposed)
x,z,ang,g=cloud(102,.028*fern,3,7,(1,3.8),(.46,1.7),manual[:8])
scatter(103,x,z,choose('broad',4,g),r.uniform(.52,1.04,len(x)),tilt=.42,depth=.055)
wood=bodies[trees]
def by(rows,n,lo,hi):
    a=np.repeat(rows,n,axis=0)
    d=r.uniform(lo,hi,len(a));theta=r.uniform(-math.pi,math.pi,len(a))
    return a[:,3]+np.cos(theta)*d,a[:,11]+np.sin(theta)*d,theta
x,z,ang=by(np.vstack([wood[::2],np.repeat(rocks,3,axis=0)]),3,.46,1.49)
scatter(104,x,z,'polypody',r.uniform(.59,1.18,len(x)),yaw=ang+.5,tilt=.49,depth=.071)
x,z,ang,g=cloud(108,.012*sat(.09+.51*wet+.51*edge+.25*patch),4,10,(.3,1.86),(.26,.95),[(-48,11),(-245,309)])
scatter(109,x,z,choose('weed',5,g),r.uniform(.85,1.66,len(x)),depth=.10)
coves=(((bank<3.6)&(H>=5.89)&(slope<.32)) | ((zone==5)&(H<10.64)&(slope<.18)))&(patch+.52*coarse>-.1)
x,z,ang,g=cloud(111,.052*coves,8,21,(.7,3.9),(.42,1.59),[(-244,312),(-257,314),(-238,318),(-263,331),(-267,321),(-236,330),(-33,23)])
# Unaligned little bays along the N and W arms, clear of the actual deck corridor.
bx,bz,ba,bg=cloud(114,np.zeros_like(H),16,29,(1.,3.8),(.55,1.46),
    [(-257.15,311.2),(-257.9,307),(-245.2,309.5),(-244.7,304),(-262.8,317.3),(-262,331.1),(-236,317.7),(-232,332.9)])
scatter(115,bx,bz,choose("rush",5,bg+rng(115).integers(0,3,len(bg))),rng(116).uniform(1.23,1.83,len(bx)),tilt=.08,depth=.045,allow_wet=True)
scatter(112,x,z,choose('rush',5,g+r.integers(0,2,len(g))),r.uniform(.94,1.84,len(x)),tilt=.09,depth=.058,allow_wet=True)
# Ground details with density driven by terrain and parent objects, not a random carpet.
x,z,ang,g=cloud(120,.012*sat(.12+.26*shade+.3*wet+.44*(gz<-.15)+.37*patch),2,4,(.46,2.),(.32,1.3))
scatter(121,x,z,'tor',r.uniform(.36,1.,len(x)),tilt=.86,depth=.193)
x,z,ang,g=cloud(122,.035*sat(.78*lake+.49*exposed+.59*edge+.37*pool+.12*grain),4,10,(.6,2.5),(.32,1.08))
scatter(123,x,z,choose("stone",17,g+r.integers(0,3,len(g))),r.uniform(.78,1.49,len(x)),tilt=1.,depth=.29)
x,z,ang,g=cloud(124,.036*sat(.81*lake+.53*edge+.63*(layer==17)+.08*grain),6,16,(.24,1.66),(.14,.83))
scatter(125,x,z,'shingle',r.uniform(.43,1.88,len(x)),tilt=1.,depth=.28,shoulder=True)
# R10 margin inside P0, separated from the wheel base, fire ring and painted corridor.
x=r.uniform(-144,-127,780);z=r.uniform(141.4,151,780)
e=edge_distance(x,z);q=(e>.32)&(e<1.38)&(np.hypot(x+141,z-138)>4.95)&(np.hypot(x+136,z-135)>9.7)
# The P0 exclusion covers all of R10. Allow ONLY the fine, non-colliding shoulder detail
# after comparing against the actual 25 cm path atlas. No modification of the L8 mask.
gravel_before=accepted['shingle']
scatter(126,x[q],z[q],'shingle',r.uniform(.44,1.18,q.sum()),tilt=1.,depth=.28,shoulder=True,apron=True)
gravel_count=accepted["shingle"]-gravel_before
print("R10 gravel",gravel_count)
x,z,ang=by(np.vstack([logs,np.repeat(logs,2,axis=0),wood[::6]]),2,.46,2.04)
scatter(130,x,z,'billet',r.uniform(.86,1.62,len(x)),tilt=1.,depth=.24)
a=np.repeat(x,3)+r.normal(0,.21,3*len(x));b=np.repeat(z,3)+r.normal(0,.21,3*len(x))
x,z,ang=by(np.vstack([wood[::3],logs]),2,.37,1.34)
a=np.r_[a,x];b=np.r_[b,z]
scatter(131,a,b,choose('chip',4,r.integers(0,4,len(a))),r.uniform(.49,.98,len(a)),tilt=1.,depth=.24)
x,z,ang,g=cloud(132,.019*sat(.11+.44*shade+.63*debris+.66*storm+.22*patch),3,9,(.38,1.77),(.23,.86))
sl=storm[ix(x.clip(-499,499),z.clip(-499,499))]
scatter(133,x,z,choose('stick',9,g+r.integers(0,3,len(g))),r.uniform(.65,1.53,len(x)),yaw=np.where(sl,.68,ang)+r.normal(0,.36,len(x)),tilt=1.,depth=.18)
x,z,ang=by(wood[(wood[:,-1]>=5)&(wood[:,-1]<=11)],7,.38,2.53)
scatter(134,x,z,'cone',r.uniform(.58,1.1,len(x)),tilt=1.,depth=.165)
x,z,ang,g=cloud(136,.009*sat(.26*shade+.54*debris+.21*wet+.11*patch-.13),3,8,(.22,.93),(.18,.42))
scatter(137,x,z,choose('fungus',8,g),r.uniform(.49,.97,len(x)),depth=.09,tilt=.48)
assert proto or set(accepted)==set(lib)-set(atlas),set(lib)-set(atlas)-set(accepted)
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
            if size==20 and k[j]>=len(variants):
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
summary=basehash.copy()
summary['instances']=dict(basehash['instances'],**accepted)
for uid,x,z,old,new,rad in swaps:
    summary['instances'][new]=summary['instances'].get(new,0)+1
    summary['instances'][old]-=1
    examples[new]=[x,z,int(zone[ix(x,z)])]
    area=summary['zones'][str(int(bodies[bodies[:,16]==uid][0,17]))]
    area[old]-=1
    area[new]=area.get(new,0)+1
summary.update(seed=seed,groups=len(table),physical_trees=int(trees.sum()),background=int(np.sum(cell==128)),
               damp_samples=int((moisture>0).sum()),r10_gravel=gravel_count,replacements=len(swaps),examples=examples,layers={})
for j in range(15,20):
    y,x=np.where((layer==j)&ok)
    if len(x):summary['layers'][j]=[int(len(x)),int(x[len(x)//2])-500,int(y[len(y)//2])-500]
summary['hashes']={f:hashlib.sha256((work/f).read_bytes()).hexdigest() for f in ('buffers','groups','colliders','patches','variants.json','bounds','wetness')}
text=json.dumps(summary,indent=2,sort_keys=True,default=int)
if verify:
    assert text==(report/'scatter.json').read_text(encoding="utf-8")
    print("DETERMINISTIC",summary['hashes'])
else:
    (work/'scatter.json').write_text(text,encoding="utf-8")
    if not proto:
        (report/'scatter.json').write_text(text,encoding="utf-8")
        with (report/'trees_diff.csv').open("w",newline='') as fp:
            tab=csv.writer(fp);tab.writerow(['ID','X','Z','before','after','radius']);tab.writerows(swaps)
        with (report/'trunks.csv').open("w",newline='') as fp:
            tab=csv.writer(fp);tab.writerow(['ID','X_before','Z_before','X_after','Z_after','zone','before','after'])
            for u,v in zip(before[trees],bodies[trees]):tab.writerow([int(u[16]),u[3],u[11],v[3],v[11],int(u[17]),names[int(u[18])],names[int(v[18])]])
print("rows",offset,"groups",len(table),"added",sum(accepted.values()),"replaced",len(swaps),"layers",summary['layers'])
