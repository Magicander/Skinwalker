"""Deterministic stage 3 scatter. Only NumPy is needed, e.g. Blender's bundled Python."""
from pathlib import Path
import numpy as np
from collections import Counter, defaultdict
import json, hashlib, sys, os, math, struct

if "--stage3" not in sys.argv: raise RuntimeError("expected --stage3")
os.chdir(Path(__file__).resolve().parents[3])
base=Path("maps/krucze")
work=base/".checks"
report=base/"raport/etap3"
ref=next(p for p in (Path("krucze_ref_03"),Path("Krucze_Etap3/krucze_ref_03")) if p.exists())
load=lambda f: json.loads(f.read_text(encoding="utf-8"))
lib=load(work/"library.json")["meshes"]
atlas=load(work/"atlas.json")
names=list(lib)
sites=load(base/"roads/sites.json")['sites']
plan=load(ref/"kladka.json")
N=1001
seed=3317
def rng(stream):
    return np.random.default_rng([seed,stream])
def ix(x,z):
    return np.rint(z).astype('i')+500,np.rint(x).astype('i')+500
def sat(x):
    return np.clip(x,0,1)
def field(step,key):
    r=rng(key)
    m=math.ceil(N/step)+1
    v=r.uniform(-1,1,(m,m)).astype('f')
    u=np.arange(N)/step
    k=u.astype("i")
    t=(u-k).astype('f')
    t=t*t*(3-2*t)
    a=v[:,k]*(1-t)+v[:,k+1]*t
    return a[k,:]*(1-t[:,None])+a[k+1,:]*t[:,None]
def box(a,r):
    a=np.pad(a,((r+1,r),(r+1,r))).cumsum(0,dtype='d').cumsum(1)
    n=2*r+1
    return ((a[n:,n:]-a[:-n,n:]-a[n:,:-n]+a[:-n,:-n])/(n*n)).astype('f')
def axis_distance(x,z,a,b):
    vx,vz=b[0]-a[0],b[1]-a[1]
    t=sat(((x-a[0])*vx+(z-a[1])*vz)/(vx*vx+vz*vz))
    return np.hypot(x-a[0]-vx*t,z-a[1]-vz*t)

# Godot tiles ordered z,x then height/control. The 1 km window is offset by 268.
raw=work/"regions"
exclude=np.fromfile(raw,dtype='u1',count=N*N).reshape(N,N)>127
a=np.fromfile(raw,offset=N*N,dtype='<u4').reshape(6,6,2,256,256).transpose(2,0,3,1,4).reshape(2,1536,1536)
heights=a[0].view('f')
def at(x,z):
    i=np.floor(x).astype('i')+768
    j=np.floor(z).astype('i')+768
    u=x+768-i
    v=z+768-j
    return ((1-u)*heights[j,i]+u*heights[j,i+1])*(1-v)+v*((1-u)*heights[j+1,i]+u*heights[j+1,i+1])
inner=np.s_[268:1269,268:1269]
H=heights[inner]
original=a[1][inner]>>27
zone=np.fromfile(ref/'strefy.u8','u1').reshape(N,N)
density=np.fromfile(ref/'gestosc.u8','u1').reshape(N,N).astype('f')/255
Z,X=np.mgrid[-500:501,-500:501].astype("f")
gz,gx=np.gradient(H)
slope=np.hypot(gx,gz)
mask=exclude.copy()
for site in sites:
    x,_,z=site['center']
    rx,rz=site['radii_m']
    mask|=((X-x)/(rx+.8))**2+((Z-z)/(rz+.8))**2<1
    if 'pad' in site:
        pad=site['pad']
        x,_,z=pad['center']
        sx,sz=pad['size_m']
        mask|=(abs(X-x)<sx*.5+1)&(abs(Z-z)<sz*.5+1)
bridge=np.full_like(H,99.)
for pts in plan['branches'].values():
    for start,end in zip(pts,pts[1:]):
        z,x=ix(*start)
        sl=np.s_[z-18:z+19,x-18:x+19]
        bridge[sl]=np.minimum(bridge[sl],axis_distance(X[sl],Z[sl],start,end))
mask|=bridge<plan["buffer_from_axis_m"]+.75
mask|=axis_distance(X,Z,(-40,10),(397,-96))<3.6
mask|=axis_distance(X,Z,(-139,138),(-43,7))<2.35
mask|=axis_distance(X,Z,(-290,-286),(-247,-260))<5.2
# Distance to nearest protected square, conservative at corners. No toroidal sampling.
def distance(b,n):
    d=np.where(b,0,n+2).astype('f')
    d[[0,-1],:]=0
    d[:,[0,-1]]=0
    for _ in range(n):
        tmp=np.minimum(d[2:,1:-1],d[:-2,1:-1])
        tmp=np.minimum(tmp,np.minimum(d[1:-1,2:],d[1:-1,:-2]))+1
        diag=np.minimum(np.minimum(d[2:,2:],d[:-2,:-2]),np.minimum(d[:-2,2:],d[2:,:-2]))+1.414
        d[1:-1,1:-1]=np.minimum(d[1:-1,1:-1],np.minimum(tmp,diag))
    return d*.92
gap=distance(mask,12)
bank=distance(H<6,9)
large=field(42,1)
patch=field(12,2)*.75+field(5,3)*.35
fine=field(3,4)
light=field(21,5)
wet=sat((10-H)*.23+.28*(zone==5)+.22*patch+.14*large+.18*gz)
exposed=sat((slope-.25)*2+.33*(zone==2)+.18*light)
# Stable offsets into nearby habitats soften ecotones without moving any roots.
def habitat(x,z):
    a,b=ix(x,z)
    q=zone[a,b]
    dz=(field(28,6)[a,b]*16+field(5,7)[a,b]*8).astype("i")
    dx=(field(28,8)[a,b]*16+field(5,9)[a,b]*8).astype("i")
    h=zone[np.clip(a+dz,0,1000),np.clip(b+dx,0,1000)]
    return np.where((q!=0)&(h!=0),h,q)
bio=habitat(X,Z)
counts=defaultdict(Counter)
history=defaultdict(Counter)
records=[]
# name, x,y,z, yaw, horizontal/vertical scale, slopes, tint, stable ID, radius, habitat
def add(key,x,y,z,yaw,s,h,dx,dz,tint,ids,r=0,area=None):
    if area is None: area=zone[ix(x,z)]
    values=np.column_stack(np.broadcast_arrays(x,y,z,yaw,s,h,dx,dz,tint,ids,r,area)).astype('f')
    if len(values):
        assert np.isfinite(values).all() and (values[:,4:6]>0).all()
        records.append((key,values))
        for k,n in zip(*np.unique(values[:,11].astype('i'),return_counts=True)): counts[int(k)][key]+=int(n)

# Trees. The CSV already accounts for density. Priority resolves close pairs and substitutions.
candidates=np.loadtxt(ref/'drzewa.csv',delimiter=",",skiprows=1)
assert len(candidates)==13573 and len(np.unique(candidates[:,:2],axis=0))==len(candidates)
xs,zs,zz,ys,sc,pr=candidates.T
assert max(abs(xs).max(),abs(zs).max())<=500
key=(xs.astype('i8')*73856093)^(zs.astype('i8')*19349663)^seed
order=np.lexsort((key,pr))
R=rng(101).random((len(xs),8))
angle=rng(102).uniform(-.025,.025,(len(xs),2))
stem=np.zeros_like(H)
canopy=np.zeros_like(H)
birches=np.zeros_like(H)
roots=[]
groups=defaultdict(list)
accepted=[]
rejected=[]
def choose(b,r,u,v,moist,p):
    spruce=[.00,.78,.13,.09,.13,.11,.11,.45][b]
    pine=[.00,.18,.81,.14,.12,.08,.23,.36][b]
    birch=[.00,.04,.06,.77,.57,.30,.15,.19][b]
    r+=p*.09
    if r<spruce:
        return "spruce_old" if u<.48 else ("spruce_dense" if u<.72 else "spruce_broken" if u<.89 else "spruce_young")
    if r<spruce+pine:
        return (["pine_big_1","pine_big_2","pine_big_3"][int(v*3)] if u<.51 else
                "pine_large_"+str(1+int(v*2)) if u<.72 else "pine_medium_1" if u<.91 else "pine_small_1")
    if r<spruce+pine+birch or b in (1,2,3,7):
        return "birch"+str(1+int(v*5))
    if b==4 or (b==5 and u<.22): return "willow"
    return "snag"

def plant(i,tag,x,z,b,yaw,scale,u,v,tilt,uid):
    j,k=ix(x,z)
    j=int(j); k=int(k)
    d=gap[j,k]
    def skip(why):
        history[b]["skip/"+why+"/"+tag]+=1
        rejected.append((uid,b,tag,why))
    if d==0: return skip('reserve')
    if zone[j,k]==0 or density[j,k]==0: return skip('open')
    if H[j,k]<6.27 or bank[j,k]<1.7: return skip('water')
    if slope[j,k]>.77 or exposed[j,k]>.6 and u<.57: return skip('rock')
    if abs(x)>497 or abs(z)>497: return skip('border')
    if b==5 and (x+249)**2+(z-332)**2<280: return skip('landmark')
    if b==5 and tag not in ('snag','willow') and u<.54: return skip('bog')
    if b==6 and tag!='snag' and u<.4: return skip('blowdown')
    if tag.startswith("birch") and any(t==tag and (x-xx)**2+(z-zz)**2<80 for xx,zz,t,_ in groups[(x//12,z//12)]):
        history[b]['replace/'+tag]+=1
        tag='birch'+str(int(tag[-1])%5+1)
    if tag.startswith('pine_large') and d<6 or tag.startswith('birch') and d<5 or tag in ('spruce_dense','spruce_broken','spruce_young','willow','snag') and d<3.9:
        history[b]['replace/'+tag]+=1
        tag='snag' if b==5 and d>3.1 else 'pine_medium_1' if b!=1 else 'spruce_old'
    sy=scale*(.86+.33*v)
    sx=sy*(.86+.22*u)
    if tag=='spruce_old': sx*=1.67
    if tag=='spruce_dense': sy*=2.49; sx*=2.33
    if tag=='spruce_broken': sy*=1.34; sx*=1.53
    if tag=='spruce_young': sy*=1.15; sx*=1.11
    if tag=='willow': sy*=1.31; sx*=1.17
    if tag.startswith('birch'): sy*=1.22; sx*=.96
    if tag.startswith('pine_large'): sx*=.77; sy*=.91
    if tag=='snag': sy*=.48+.38*v
    r=lib[tag]['radius']*sx
    if d<max(r+.97,.62*sx+.82): return skip('footprint')
    crown=max(lib[tag]['size'][0::2])*.5*sx
    if (bridge[j,k]<4+crown or bank[j,k]<.41*crown+.6): return skip('clearance')
    for cellx in range(x//12-1,x//12+2):
        for cellz in range(z//12-1,z//12+2):
            for xx,z0,t,cr in groups[(cellx,cellz)]:
                if (x-xx)**2+(z-z0)**2<max(2.4,.42*(cr+crown))**2: return skip('neighbour')
    groups[(x//12,z//12)].append((x,z,tag,crown))
    foot=max(r*1.12,.13)
    bury=.055+foot*(slope[j,k]+.07)
    if tag.startswith("pine") and "small" not in tag: bury=.075+slope[j,k]*.13
    accepted.append((uid,b,tag,x,z,round(float(bury),4)))
    stem[j,k]=1
    canopy[j,k]=min(2.1,.24*crown+.32)
    if tag.startswith('birch'): birches[j,k]=1
    if u<.12 and d>3 and r>.12: roots.append((x,z,uid))
    tint=.85+.27*v+.065*large[j,k]
    return (x,H[j,k]-bury,z,yaw,sx,sy,*tilt,tint,uid,r,b)

trees=defaultdict(list)
for i in order:
    x,z=int(xs[i]),int(zs[i])
    b=int(zz[i])
    u=R[i]
    p=ix(x,z)
    tag=choose(int(bio[p]),u[0],u[1],u[2],wet[p],large[p])
    item=plant(i,tag,x,z,b,math.radians(ys[i]),sc[i],u[3],u[4],angle[i],int(i+1))
    if item: trees[accepted[-1][2]].append(item)
for tag,lst in trees.items(): add(tag,*np.array(lst).T)
print("Trees",len(accepted),"omitted",len(rejected),flush=True)
# Landmark groups. A bounding disc covers the full rotated, inclined mesh, not just its root.
occupied=defaultdict(list)
def free(x,z,r):
    for cx in range(int(x//10)-1,int(x//10)+2):
        for cz in range(int(z//10)-1,int(z//10)+2):
            for xx,z0,q in occupied[(cx,cz)]:
                if (xx-x)**2+(z-z0)**2<(q+r+.38)**2: return False
    return True
def take(x,z,r):
    occupied[(int(x//10),int(z//10))].append((x,z,r))
for uid,b,t,x,z,d in accepted: take(x,z,.47)
land=[]
snag=(-249,332)
add("snag",snag[0],H[ix(*snag)]-.16,snag[1],1.2,2.08,1.37,.095,-.08,.72,20001,.32,5)
take(*snag,1.6)
stem[ix(*snag)]=1
land.append(["P5","snag",*snag])
stone=np.zeros_like(H)
def object_at(tag,x,z,size,yaw,uid,label=""):
    p=ix(x,z)
    dims=np.array(lib[tag]["size"])*size
    span=.5*np.linalg.norm(dims[::2])+.07
    if gap[p]<span+.82 or H[p]<6.21 or bank[p]<span+.6 or not free(x,z,span): return False
    tilt=.98 if tag in ('log','fallen','surface_root','stump','stump2') else .41
    if slope[p]>(.64 if tag in ("granite","erratic") else .34): return False
    if tag in ('fallen','log'):
        l=np.linspace(-.48,.48,13)*dims[0]
        u=x+np.cos(yaw)*l
        v=z-np.sin(yaw)*l
        hy=at(u,v)
        if np.ptp(hy-(H[p]+(u-x)*gx[p]+(v-z)*gz[p]))>dims[1]*.45: return False
    take(x,z,span)
    stone[p]=1
    bury={'log':.16,'fallen':.26,'stump':.09,'stump2':.12,'surface_root':.17,'roots':.19}.get(tag,.27)
    radius=(.405*dims[1] if tag=='log' else .23*dims[1] if tag=='fallen' else
            .30*min(dims[0],dims[2]) if tag.startswith('stump') else
            0 if tag=='surface_root' else .43*min(dims[0],dims[2]))
    if radius<.12: radius=0
    add(tag,x,H[p]-dims[1]*bury,z,yaw,size,size,gx[p]*tilt,gz[p]*tilt,.9+.14*patch[p],uid,radius)
    if label: land.append([label,tag,x,z])
    return True

for uid,(label,tag,size,x,z) in enumerate([('R04','erratic',2.24,-362,-182),('P4','stump',1.62,-267,-80),
        ('R09','fallen',1.5,-178,71),('R05','roots',.76,-57,-8),('R03','granite',1.89,-54,19)]):
    for _,dx,dz in sorted((i*i+j*j,i,j) for i in range(-14,15) for j in range(-14,15)):
        if object_at(tag,x+dx,z+dz,size,.48,20100+uid,label): break
props=rng(125)
for x,z,uid in roots:
    if props.random()<.54: object_at('surface_root',x+2,z,props.uniform(.69,1.1),props.uniform(0,6.28),30000+uid)
for i,(x,z) in enumerate(props.integers(-494,495,(16800,2))):
    x,z=int(x),int(z)
    p=ix(x,z)
    b=bio[p]
    q=props.random()
    yaw=props.uniform(0,2*np.pi)
    size=props.uniform(.66,1.32)
    if b==6:
        tag='fallen' if q<.36 else 'log' if q<.67 else 'roots' if q<.78 else 'stump2'
        yaw=.56+.07*patch[p]+props.normal(0,.15)+(np.pi if q<.45 else 0)
        if tag in ['fallen','log']: size*=1.43
    elif b==2 and q<.46 and patch[p]>-.14:
        tag='erratic' if q<.14 else 'granite'
        yaw=.46+props.normal(0,.13)
    elif b==5 and q<.36: tag='stump' if q<.24 else 'stump2'
    elif b==4 and q<.23: tag='roots' if q<.08 else 'granite'; size*=.73
    elif b and q<.105: tag=props.choice(['log','fallen','stump','granite','stump2'])
    else: continue
    object_at(tag,x,z,size,yaw,50000+i)

# Shade, wetness, rock exposure, edges and litter. Mask only changes control/color.
shade=sat(.56*box(canopy,4)*38+.36*box(canopy,8)*36+.28*density)
leaf=sat(box(birches,6)*72+.26*(bio==3))
near=sat(box(stem+stone,2)*16)
wet=sat(wet+shade*.23)
patches=np.full((1536,1536,4),255,'u1')
valid=(gap>0)&(H>6.04)&(original!=6)&(original!=4)
litter=sat(.14+.83*shade+.32*patch+.15*fine-.31*exposed)
marsh=(bio==5)|(wet>.72)
gravel=(bank<4+patch*1.6)&(slope<.55)
layer=np.select([gravel,marsh,leaf>.44,(bio==2)|(exposed>.39)],[14,11,12,13],default=10)
weight=np.where(gravel,.72+.18*fine,np.where(marsh,.65+.26*patch,np.where(layer==13,.51+.32*patch,litter)))
weight=sat(weight*sat((gap+.47*fine)*.32)+.085*fine)
under=np.where((wet>.49)|(shade>.68),1,original)
under=np.where((shade>.63)&(patch<.12)&(layer!=10),10,under)
target=patches[inner]
target[:,:,0]=np.where(valid,under,255)
target[:,:,1]=layer
target[:,:,2]=(255*weight).round()
target[:,:,3]=np.clip(200*(1-.115*shade-.095*wet-.12*near+.07*large+.038*patch),115,224)
patches.reshape(6,256,6,256,4).transpose(0,2,1,3,4).tofile(work/"patches")

# Discontinuous clumps, sharing local cover, slope and moisture. Separate random streams
# per kind keep all placements stable when another stratum is edited.
green=sat((.7+light*.44+patch*.65+fine*.22)*(1-.66*shade)*(1-.81*exposed))
edge=sat((7-gap)/6)
opening=sat(1-.85*shade)
bog=(bio==5)
reedbed=((H>=5.57)&(H<6.57)&(slope<.29)&(bank<4.2)) | (bog&(H<10.9)&(slope<.12))
rush=sat(patch*1.1+.31*large+.15+.09*fine)
shrubbery=sat(.15+patch+.16*fine+.3*light)*(density>0)*(zone!=0)
ferns=sat(.34+field(7,29)+.5*patch+.37*wet-.66*exposed)*sat(1-abs(shade-.52))
rocky=sat(.02+exposed*.7+gravel*.86+wet*.07+.13*fine)
shade_moss=sat(.08+.27*wet+.16*shade+.54*near+.32*patch-.6*exposed)
P4=sat((10-np.hypot(X+264,Z+82))*.3)
def scatter(tag,stream,prob,n,scale,stretch=1,tilt=.85):
    r=rng(300+stream)
    turn=rng(600+stream)
    for rep in range(n):
        pit=np.where(r.random(H.shape)<prob)
        j,k=pit
        x=k-500+r.uniform(-.48,.48,len(j))
        z=j-500+r.uniform(-.48,.48,len(j))
        size=r.uniform(*scale,len(x))
        hs=size*stretch*r.uniform(.8,1.2,len(x))
        w,y,d=lib[tag]["size"]
        span=.5*np.hypot(w,d)*size+np.minimum(.55,slope[pit])*tilt*hs*y
        h=at(x,z)
        keep=(gap[pit]>span+1.26)&(slope[pit]<.61)&(bridge[pit]>span+4.0)
        if tag=='reeds':
            keep&=(slope[pit]<.17)&(h>=5.57)&((h<=6.57)|bog[pit])
        elif tag in ('pebble','slate'): keep&=h>=5.87
        else: keep&=(h>=6.08)&(bank[pit]>span*.86)
        if tag in ('shrub','seedling','pinebush','brush','heath','reeds'): keep&=(stem[pit]+stone[pit]==0)
        ids=100000+rep*N*N+j*N+k # stable within a mesh variant
        yaw=turn.uniform(0,2*np.pi,len(x))
        tone=(.97-.14*shade[pit]+.11*large[pit]+.1*patch[pit])*r.uniform(.82,1.17,len(x))
        depth={'reeds':.11,'pebble':.27,'slate':.22,'moss':.16,'heath':.08,'twigs':.19}.get(tag,.07)
        h-=(depth*y*hs+np.minimum(.022,.016*size))
        # The tip of a tall plant remains upright on a hillside.
        dx=gx[pit]*tilt
        dz=gz[pit]*tilt
        add(tag,*[arr[keep] for arr in (x,h,z,yaw,size,hs,dx,dz,tone,ids)])
scatter('tuft',1,green*(.84+.53*edge)+.33*bog*opening,3,(1.07,2.14),.88)
scatter('grass',2,green*.51+.22*edge+.08*bog,1,(1.05,2.4),.84)
scatter('bent',3,(green+.24*(bio==2))*.41,1,(.78,1.76))
scatter('fern',4,ferns*.61,1,(.76,1.93))
scatter('bracken',5,ferns**2*.38,1,(.83,1.64))
scatter('shrub',6,.081*shrubbery+.37*P4,1,(.67,1.37),1,.21)
scatter('seedling',7,.067*shrubbery*(1-bog*.72),1,(.58,1.36),1,.20)
scatter('pinebush',8,.084*shrubbery*(1-bog*.62),1,(.75,1.74),1,.46)
scatter('brush',9,.113*shrubbery+.18*P4,1,(1.04,2.46),1,.47)
scatter('heath',10,.065*shrubbery+.037*bog,1,(.9,1.91))
scatter('twigs',11,.081*shade+.15*(bio==6)+.06*near,1,(.48,1.08))
scatter('moss',12,shade_moss*.17+near*.49,1,(5,11),.60)
scatter('pebble',13,rocky**2*.56,1,(.43,1.29))
# A second scale of smooth washed gravel where the bank levels out.
for i,tag in enumerate(["pebble","slate"]):
    r=rng(774+i)
    j,k=np.where((H>=5.89)&(H<6.95)&(bank<6.4)&(slope<.34)&(gap>1.92)&(fine>-.62))
    n=np.repeat(np.arange(len(j)),np.rint((1.22+fine[j,k])*(3+i*2)).astype('i'))
    x=k[n]-500+r.uniform(-.48,.48,len(n))
    z=j[n]-500+r.uniform(-.48,.48,len(n))
    h=at(x,z)
    scale=r.uniform(.41,1.42,len(n))*(.5+.54*sat((h-5.8)*1.5))
    add(tag,x,h-scale*(.041 if i==0 else .009),z,r.uniform(0,6.28,len(n)),scale,scale,
        gx[j[n],k[n]],gz[j[n],k[n]],r.uniform(.56,1.03,len(n)),6500000+np.arange(len(n)))
scatter('slate',14,rocky*.36+.11*edge,1,(.38,1.28))
scatter('reeds',15,reedbed*rush*.92,2,(.34,.63),1.58,.12)

# Background roots stop well before the last tile. No physics or understory.
r=rng(700)
x,z=r.uniform(-741,741,(2,46000))
a=np.maximum(abs(x),abs(z))
h=at(x,z)
ok=(a>501)&(h>6.4)&(r.random(len(x))<sat((735-a)/102)*(.69+.19*np.sin(x*.036)+.19*np.sin(z*.09)))
x,z,h=x[ok],z[ok],h[ok]
for i,t in enumerate(['spruce_old','pine_big_2','spruce_dense','pine_large_1']):
    n=np.arange(i,len(x),4)
    factor=r.uniform(.71,1.23,len(n))
    w,y=[(1.48,.91),(1,1),(2.01,2.64),(.75,.85)][i]
    add(t,x[n],h[n]-.25,z[n],r.uniform(0,6.28,len(n)),factor*w,factor*y,0,0,r.uniform(.79,1.03,len(n)),80000+n,0,-1)
print("Landmarks",land,"margin",len(x),flush=True)
# Read the exact quarter-metre road and trail coverage used by the road shader.
# Low blades can approach a verge. Never scatter into a rut or through the apron.
def read_rgba(name):
    with (work/name).open('rb') as f:
        w,h=struct.unpack('<II',f.read(8))
        return np.fromfile(f,'u1',w*h*4).reshape(h,w,4)
index=read_rgba('index')
corridors=read_rgba('corridors')
def edge_distance(x,z):
    x=np.rint((x+512)*4).astype('i')
    z=np.rint((z+512)*4).astype('i')
    col,row,u,v=index[z//64,x//64].astype('i').T
    def fetch(i,j): return corridors[(j-1)*68+2+z%64,(i-1)*68+2+x%64,:2].astype('f')/255
    road=fetch(col,row)
    trail=fetch(u,v)
    return np.minimum(np.where((col>0)&(road[:,1]>.5),abs(road[:,0]-.5)*8-road[:,1]*3,8.),
                      np.where(u>0,(.5-trail[:,0])*4,8.))
reserve=np.zeros_like(mask)
for site in sites:
    x,_,z=site['center']
    rx,rz=site['radii_m']
    if site['id']=='P0':
        # Bare wheel base, front staging area and room to walk around the caravan.
        reserve|=np.hypot(X+136,Z-135)<8.6
        continue
    reserve|=((X-x)/(rx+1))**2+((Z-z)/(rz+1))**2<1
reserve|=(bridge<4.64)|(np.hypot(X+141,Z-138)<4.2)
reserve|=(abs(X)>498)|(abs(Z)>498)|(H<6.12)|(slope>.69)
roadside=box(exclude,5)
meadow=sat(.29+.45*light+.32*patch+.27*fine+.42*roadside+.16*bog)
meadow*=sat(1.02-.88*shade-.54*exposed)
meadow*=sat((np.hypot(X+136,Z-135)+patch*4-7)/9)
lib['sward']=dict(size=[.96,.29,.96])
names.append('sward')
r=rng(895)
turn=rng(896)
for i in range(4):
    j,k=np.where((r.random(H.shape)<meadow*(.29+1.86*roadside+.24*edge))&(~reserve))
    x=k-500+r.uniform(-.5,.5,len(j))
    z=j-500+r.uniform(-.5,.5,len(j))
    p=(j,k)
    scale=r.uniform(.69,1.43,len(j))
    dist=edge_distance(x,z)
    sy=scale*(.39+.48*sat(dist*.65))*(.80+.42*wet[p])
    short=mask[p]|(gap[p]<1.6)
    sy[short]=np.minimum(r.uniform(.29,.57,short.sum()),sy[short])
    tone=(.71+.16*large[p]+.12*fine[p]-.17*shade[p])*r.uniform(.74,1.23,len(j))
    keep=(dist>scale*.50+.21)&(at(x,z)>6.08)
    values=(x,at(x,z)-.009,z,turn.uniform(0,6.28,len(x)),scale,sy,gx[p],gz[p],tone,100000+i*N*N+j*N+k)
    add("sward",*[arr[keep] for arr in values])

# Pack ready-to-upload row-major transforms + linear instance color. No glTF, scene
# traversal or procedural scattering at run time. Alpha stores a local stable instance ID.
from itertools import groupby
bands={20:[],32:[],128:[]}
bodies=[]
out=defaultdict(list)
for key,values in records: out[key].append(values)
stats={}
for key,lists in sorted(out.items()):
    kind=names.index(key)
    vals=np.concatenate(lists)
    x,y,z,yaw,s,h,dx,dz,tone,uid,r,b=vals.T
    assert len(set(uid))==len(x),(key,'duplicate ID')
    stats[key]=len(x)
    c=np.cos(yaw)
    sn=np.sin(yaw)
    # Construct orthonormal tangent, normal, bitangent from height derivatives.
    up=np.column_stack((-dx,np.ones_like(x),-dz))
    up/=np.linalg.norm(up,axis=1)[:,None]
    right=np.column_stack((c,c*dx-sn*dz,-sn))
    right/=np.linalg.norm(right,axis=1)[:,None]
    forward=np.cross(right,up)
    xf=np.stack((right*s[:,None],up*h[:,None],forward*s[:,None],vals[:,:3]),axis=2).reshape(-1,12)
    ids=np.arange(len(x))
    phy=r>0
    if phy.any():
        w,l,d=lib[key]['size']
        bodies.append(np.column_stack((xf[phy],r[phy],s[phy]*w,h[phy]*l,s[phy]*d,uid[phy],b[phy],np.full(phy.sum(),kind))))
    # Trees in 32 m cells have a shared per-cell far batch. Only margin cells are 128 m.
    if key in atlas:
        cell,height,width,tip=atlas[key]
        far=xf.copy()
        far[:,[0,2,4,6,8,10]]*=height*.5
        far[:,[1,5,9]]*=height
        packed=np.column_stack((far,np.full(len(x),cell),tone,np.full(len(x),2*width/height),np.full(len(x),tip/height)))
        for size,where in [(32,b>=0),(128,b<0)]:
            bands[size].append((len(names),packed[where],uid[where]))
    color=np.column_stack((tone,.97*tone+.03,.92*tone+.054,uid))
    bands[32 if key in atlas else 20].append((kind,np.column_stack((xf,color))[b>=0],uid[b>=0]))

table=[]
offset=0
with (work/"buffers").open("wb") as file:
    for size,parts in bands.items():
        data=np.vstack([q[1] for q in parts]).astype('<f4')
        kind=np.concatenate([np.full(len(q[1]),q[0],dtype=int) for q in parts])
        a=np.floor(data[:,3]/size).astype('i')
        b=np.floor(data[:,11]/size).astype('i')
        group=((a+64)*128+b+64)*128+kind
        # Shuffle order within a batch once. Balanced draws a prefix of each detail batch.
        order=np.argsort(group.astype('f8')+rng(size+1100).random(len(group)))
        data[order].tofile(file)
        cuts=np.r_[0,np.flatnonzero(np.diff(group[order]))+1,len(group)]
        for lo,hi in zip(cuts[:-1],cuts[1:]):
            j=order[lo]
            table.append([size,a[j],b[j],kind[j],offset+lo,hi-lo,round(float(np.mean(data[order[lo:hi],7])))])
        offset+=len(data)
np.array(table,'<i4').tofile(work/"groups")
bodies=np.vstack(bodies).astype('<f4')
bodies.tofile(work/"colliders")
(work/"variants.json").write_text(json.dumps(names))
summary=dict(seed=seed,planted=len(accepted),omitted=len(rejected),zones=dict(sorted(counts.items())),
             notes=dict(sorted(history.items())),instances=stats,landmarks=land,shapes=len(bodies),groups=len(table))
summary['hashes']={f:hashlib.sha256((work/f).read_bytes()).hexdigest() for f in ('buffers','groups','colliders','patches','variants.json')}
text=json.dumps(summary,indent=2,sort_keys=True,default=int)
if '--verify' in sys.argv:
    assert text==(report/"scatter.json").read_text(), 'different scatter'
    print('IDENTICAL LAYOUT',summary['hashes'])
else:
    (report/"scatter.json").write_text(text)
    with (report/"trees.csv").open("w") as log:
        log.write("id,zone,variant,x,z,depth_or_reason\n")
        for a,b,t,x,z,d in sorted(accepted): log.write(f"{a},{b},{t},{x},{z},{d}\n")
        for a,b,t,reason in sorted(rejected): log.write(f"{a},{b},{t},{xs[a-1]},{zs[a-1]},{reason}\n")
print("Stats",stats,"shapes",len(bodies),"groups",len(table),"records",offset)

if "--verify" in sys.argv:
    # Transform actual vertex positions of nearby crowns and test head clearance
    # above the road/trail atlas. Also test the complete low, woody P5 overhang.
    report_checks={}
    for tag in atlas:
        src=[]
        with (work/(tag+"_near")).open("rb") as f:
            for mat,n,triangles in lib[tag]['near']:
                p=np.fromfile(f,'f',n*3).reshape(-1,3)
                f.seek(n*20+triangles*12,1)
                src.append(p)
        verts=np.vstack(src)
        checks=hits=deck_hits=0
        lowest=999
        rows=bodies[bodies[:,-1]==names.index(tag)]
        for row in rows:
            transform=row[:12].reshape(3,4)
            x,y,z=transform[:,3]
            j,k=ix(x,z)
            r=np.linalg.norm(transform[:,0])*max(lib[tag]['size'][::2])
            if gap[j,k]>r+.9: continue
            p=verts@transform[:,:3].T+transform[:,3]
            keep=(np.abs(p[:,0])<=500)&(np.abs(p[:,2])<=500)
            p=p[keep]
            px,py,pz=p.T
            h=py-at(px,pz)
            q=h<3.6
            checks+=int(q.sum())
            if q.any():
                above=edge_distance(px[q],pz[q])<=0.
                if above.any():
                    lowest=min(lowest,float(h[q][above].min()))
                    hits+=int((h[q][above]<2.2).sum())
            if bridge[j,k]<r+5:
                for pts in plan['branches'].values():
                    dist=axis_distance(px,pz,pts[0],pts[-1])
                    deck_hits+=int((dist<3.01).sum())
        report_checks[tag]=dict(vertices_under_3_6m=checks,below_2_2m=hits,P5_overhang=deck_hits,
            min_road_clearance_below_3_6m=round(lowest,4) if lowest<999 else None)
        if hits or deck_hits: print(tag,report_checks[tag])
    (report/"clearance.json").write_text(json.dumps(report_checks,indent=2))
    print("Crown samples checked",sum(o["vertices_under_3_6m"] for o in report_checks.values()))
