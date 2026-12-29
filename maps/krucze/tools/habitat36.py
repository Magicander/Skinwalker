from survey34 import *
from collections import Counter, defaultdict
cache=base/'.build36'
polygon=[[-121.89,133.62],[-120.58,138.41],[-121.42,143.43],[-122.81,146.51],[-127.39,150.27],[-133.81,154.19],[-140.69,157.86],[-144.17,157.84],[-145.03,155.7],[-144.03,152.57],[-140.78,144.7],[-141.42,141.81],[-144.44,137.62],[-144.97,134.62],[-142.56,129.08],[-138.19,126.41],[-133.56,125.14],[-128.19,126.68],[-124.42,129.49]]
def p0(x,z):
    if not (-160<x<-106 and 110<z<173):return 20.
    inside=False;best=1e5
    for (a,b),(c,d) in zip(polygon,polygon[1:]+polygon[:1]):
        if (b>z)!=(d>z) and x<(c-a)*(z-b)/(d-b)+a: inside=not inside
        u,v=c-a,d-b
        t=max(0,min(1,((x-a)*u+(z-b)*v)/(u*u+v*v)))
        best=min(best,(x-a-t*u)**2+(z-b-t*v)**2)
    return math.sqrt(best)*(-1 if inside else 1)
assert all(p0(*q)<0 for q in [[-124.56,134.27],[-122.56,140.43],[-124.53,145.27],[-127.58,144.19],[-132.36,141.54],[-134.78,143.19],[-132.58,151.86],[-135.92,151.86],[-137.19,154.24],[-141.86,154.68],[-140.97,146.89],[-135,134],[-142.35,133.65],[-141.8,137.65],[-135,149]])
solids={'roots','log','stump','stump2','fallen','erratic','granite'}
def woody(tag):
    return tag.startswith(('bush','rush')) or tag in {'seedling','shrub','pinebush','brush','brush35','sap35','reeds'}
# Each bin includes any triangle starting below its top, including sloping branches.
profiles={}
def profile(tag):
    if tag not in profiles:
        tri=np.fromfile(cache/(tag+'.tri'),'<f').reshape(-1,3,3)
        idx=np.clip(np.floor(tri[:,:,1].min(1)*5).astype(int),0,199)
        radius=np.hypot(tri[:,:,0],tri[:,:,2]).max(1)
        bins=np.zeros(200)
        np.maximum.at(bins,idx,radius)
        profiles[tag]=np.maximum.accumulate(bins)
    return profiles[tag]
def spread(tag,sx,sy,lean,grade,depth,clear):
    q=profile(tag)
    # Bound vertical drop and horizontal displacement of the tilted mesh.
    height=(clear+depth+q[-1]*sx*(grade+lean)+.09)/(.995-grade*lean)
    return q[min(199,int(height*5/sy))]*sx+height*lean+.07
routes=read(next(p for p in (Path('krucze_ref_02/trasy.json'),Path('Krucze_Etap2/krucze_ref_02/trasy.json')) if p.exists()))['routes']
# A local atlas of segment IDs. Exact signed edge distance at the root and radial probes.
segments=defaultdict(list)
for r in routes:
    line=np.array(r['axis'])-500
    for a,b in zip(line,line[1:]):
        d=b-a
        if d@d<1e-8:continue
        for i in range(math.floor((a[0]-16)/8),math.floor((a[0]+16)/8)+1):
            for j in range(math.floor((a[1]-16)/8),math.floor((a[1]+16)/8)+1):
                segments[i,j].append((*a,*d,1/(d@d),r['width_m']/2))
segments={k:np.array(v).T for k,v in segments.items()}
def edge(x,z):
    a=segments.get((x//8,z//8))
    if a is None:return 20.
    u,v,dx,dz,inv,w=a
    t=np.clip(((x-u)*dx+(z-v)*dz)*inv,0,1)
    return float((np.hypot(x-u-t*dx,z-v-t*dz)-w).min())

# Supersampled route neighbourhood for filtering inherited batches.
corridor=np.full(H.shape,30.,dtype='f')
for route in routes:
    for x,z in np.array(route['axis'])-500:
        i,j=round(z)+500,round(x)+500
        sl=np.s_[max(0,i-14):i+15,max(0,j-14):j+15]
        corridor[sl]=np.minimum(corridor[sl],np.hypot(X[sl]-x,Z[sl]-z)-route['width_m']/2)
