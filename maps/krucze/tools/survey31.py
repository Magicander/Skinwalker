"""Shared offline sampler in world metres. Read-only snapshot of the installed stage 3."""
from pathlib import Path
import numpy as np, struct, os, sys, json, zipfile, hashlib, csv
base=Path("maps/krucze")
out=base/"etap31"
work=base/".build31"
report=base/"raport/etap31"
ref=next(p for p in (Path("krucze_ref_031"),Path("Krucze_Etap31/krucze_ref_031")) if p.exists())
def read(path):return json.loads(Path(path).read_text(encoding="utf-8-sig"))
cat=read(ref/"KATALOG.json")

import math
load=read
sites=read(base/"roads/sites.json")['sites']
oldref=next(p for p in (Path("krucze_ref_03"),Path("Krucze_Etap3/krucze_ref_03")) if p.exists())
plan=read(oldref/"kladka.json")
p2=read(ref/"P2_plan.json")
p5=read(ref/"P5_profil.json")
N=1001
seed=313317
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
zone=np.fromfile(oldref/'strefy.u8','u1').reshape(N,N)
density=np.fromfile(oldref/'gestosc.u8','u1').reshape(N,N).astype('f')/255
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
mask|=axis_distance(X,Z,(-139,138),(-43,7))<.84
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

# Additional envelope of the actual pier, including its bend.
mask|=(X>=-43)&(X<=-10)&(Z>3)&(Z<13)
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

variants=read(work/'orig_variants')
source=np.fromfile(work/'orig_instances','<f').reshape(-1,16)
groups=np.fromfile(work/'orig_groups','<i').reshape(-1,7)
bodies=np.fromfile(work/'orig_physics','<f').reshape(-1,19)
