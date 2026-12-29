"""Offline P2/P5 builder. All stations in metres, Y up. Face order is Godot clockwise."""
from survey31 import *
from collections import defaultdict
if "--stage31" not in sys.argv: raise RuntimeError("expected --stage31")
rng=np.random.default_rng(23531)
rand=rng.uniform
up=np.array([0.,1.,0.])
def unit(d):return d/max(1e-8,np.linalg.norm(d))
def cross(a,b):return np.array([a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]])
def ground(p):return float(at(p[0],p[2]))
def vertex(x,z,y):return np.array([x,y,z])
def lateral(d):return np.array([-d[2],0,d[0]])
# UV in a single plank strip. Weathered Planks has nine vertical courses.
def face(q,normal,mat,uv=None,dye=.84,w=0.,obstacle=False):
    q=np.array(q)
    n=unit(cross(q[1]-q[0],q[2]-q[0]))
    order=[0,2,1,0,3,2]
    if n@normal<0:
        n=-n;order=[0,1,2,0,2,3]
    if uv is None:
        a,b=np.linalg.norm(q[1]-q[0])*.65,np.linalg.norm(q[2]-q[1])*.65
        uv=np.array([[0,0],[0,a],[b,a],[b,0]])+rand(0,1,2)
    if mat==0:
        coords=np.array([[0,0],[1,0],[1,1],[0,1]])
    else:coords=np.array(uv)
    wet=np.broadcast_to(w,4)
    for k in order:
        meshes[(module,mat)].append((*q[k],*n,*uv[k],*coords[k],dye,wet[k],peat,coords[k,0]%2))
        if obstacle: obstacles.append(q[k])
def beam(a,b,width,height,collide=False):
    d=unit(b-a)
    u=unit(lateral(d))*width*.5
    v=unit(cross(u,d))*height*.5
    shade=rand(.64,.82)
    ring=[u+v,-u+v,-u-v,u-v]
    for i,r in enumerate(ring):
        s=ring[(i+1)%4]
        face([a+r,b+r,b+s,a+s],r+s,1,dye=shade,obstacle=collide)
    for axis,pt in [(-d,a),(d,b)]:
        face([pt+r for r in ring],axis,1,dye=shade,obstacle=collide)
def pole(top,r=.093,collide=False,bolt=False):
    depth=ground(top)-.32 if not bolt else top[1]-.016
    bottom=top.copy();bottom[1]=depth
    if not bolt:
        supports.append([module,*top,depth,ground(top)])
        if top[1]<depth+.05:return
    steps=6 if bolt else 10
    ang=rand(0,.63)+np.arange(steps)*math.tau/steps
    ring=np.column_stack([np.cos(ang),np.zeros(steps),np.sin(ang)])*r
    v0,u0=rand(0,1,2)
    v=(top[1]-depth)*.6
    dye=rand(.65,.83)
    for i,t in enumerate(ring):
        s=ring[(i+1)%steps]
        a=u0+.61*i*r;b=a+.61*r
        face([bottom+t,top+t,top+s,bottom+s],s+t,2 if bolt else 1,
            np.array([[a,v0+v],[a,v0],[b,v0],[b,v0+v]]),dye,[.9,.05,.05,.9],collide)
    for i in range(1,steps-1,2):
        pts=[top+ring[j%steps] for j in [0,i,i+1,i+2]]
        face(pts,up,2 if bolt else 1,np.array(pts)[:,::2]*.81,dye,obstacle=collide)

def plank(pos,start,end,half,platform):
    global boards
    boards+=1
    gap=rand(.003,.0056)
    w=half+rand(-.004,.037 if peat else .018)
    q=np.array([pos(s,t*w) for s,t in [(start+gap,-1),(start+gap,1),(end-gap,1),(end-gap,-1)]])
    edge=(q[0]+q[1]-q[2]-q[3])*.5
    side=(q[0]-q[1]-q[2]+q[3])*.5
    bevel=rand(.003,.006)
    inner=q+np.array([-unit(edge)-unit(side),-unit(edge)+unit(side),unit(edge)+unit(side),unit(edge)-unit(side)])*bevel
    bottom=q-up*rand(.046,.056)
    rim=q-up*bevel
    gap_u=rand(.042,.049)
    # measured strip centres, excluding outer half-planks
    u=rng.choice([.112,.224,.335,.449,.56,.67,.784,.897])
    v=rand(0,1);length=2*w*rand(.40,.50)*rng.choice([-1,1])
    uv=np.array([[u-gap_u,v],[u-gap_u,v+length],[u+gap_u,v+length],[u+gap_u,v]])
    tone=rand(.85,.98)
    damp=float(sat((.52+peat*.25-(q[0,1]-ground(q[0])))*.84))
    face(inner,up,0,uv,tone,damp)
    face(bottom,-up,0,uv,.68,.81)
    center=q.mean(0)
    for j in range(4):
        k=(j+1)%4
        outward=unit(q[j]+q[k]-2*center)
        for upper,lower,a in [(inner,rim,1),(rim,bottom,0)]:
            face([upper[j],upper[k],lower[k],lower[j]],outward+up*a,0,
                 [uv[j],uv[k],uv[k]+[.014,.003],uv[j]+[.014,.003]],tone*.92,damp+.1)
    if rng.random() < (.53 if peat else .72):
        for sign in (-1,1):
            t=sign*(w-rand(.095,.16))
            pole(pos((start+end)/2,t)+up*.004,rand(.009,.015),bolt=True)

def build(label,pos,start,end,half,platform=False):
    global module
    # Coincident sections for visual surface and continuous collider. No coplanar overlaps at the hub.
    n=round((end-start)/.198)
    lengths=rand(.162,.233,n)
    cuts=np.r_[start,start+(end-start)*np.cumsum(lengths)/lengths.sum()]
    def chunk(s):return label+"_%02d"%int((s-start)/6)
    for l,r in zip(cuts[:-1],cuts[1:]):
        module=chunk(l)
        plank(pos,l,r,half,platform)
        a,b,c,d=[pos(s,t*half) for s,t in [(l,-1),(l,1),(r,1),(r,-1)]]
        for x,y,z in [(a,c,b),(a,d,c)]:
            assert cross(y-x,z-x)[1]<0
            skin.extend([x,y,z])
    # Posts are paired below the runners. Outer rail stanchions extend beyond the walking skin.
    stations=np.linspace(start+.19,end-.19,round((end-start)/2.25)+1)
    offsets=[-half+.16,half-.16] if not platform else np.linspace(-half+.18,half-.18,4 if peat else 5)
    for j,s in enumerate(stations):
        module=chunk(s)
        a,b=[pos(s,t)-up*.229 for t in (offsets[0]-.08,offsets[-1]+.08)]
        beam(a,b,.137,.139)
        for t in offsets:
            p=pos(s,t)
            pole(p-up*.27,rand(.085,.108))
        if not platform:
            # One short outer handrail at P2. Fragmentary rails along the marsh.
            for sign in [-1,1]:
                if not peat:
                    wanted=sign==-1 and j in [2,3,4]
                else:wanted=(j+int(sign*3))%13 in [5,6,7,8] and j>0 and j<len(stations)-1
                if not wanted:continue
                t=sign*(half+.052)
                p=pos(s,t)
                tip=p+up*rand(.88,1.02)
                pole(tip,.071,True)
                beam(pos(s,t-sign*.21)-up*.198,p-up*.198,.128,.145)
                if j+1<len(stations) and (not peat and j in (2,3) or peat and (j+int(sign*3))%13!=8 and j<len(stations)-2):
                    b=pos(stations[j+1],t)
                    beam(p+up*.815,b+up*.815,.087,.10,True)
                    if j%3!=0:beam(p+up*.41,b+up*.41,.057,.085,True)
    # Feet of beams never float, even on the first two steeply banked metres.
    for t in offsets:
        path=np.linspace(start,end,math.ceil((end-start)/.48)+1)
        for a,b in zip(path[:-1],path[1:]):
            module=chunk(a)
            beam(pos(a,t)-up*.111,pos(b,t)-up*.111,.124,.144)

def export(name):
    parts=[]
    with (work/(name+'.bin')).open("wb") as file:
        for (tag,mat),vertices in sorted(meshes.items()):
            arr=np.array(vertices,dtype='<f')
            assert np.isfinite(arr).all()
            parts.append([tag,mat,len(arr)])
            arr.tofile(file)
        for points in [skin,obstacles]: np.array(points,dtype='<f').tofile(file)
    meta=dict(parts=parts,walk=len(skin),barrier=len(obstacles),posts=len(supports),boards=boards)
    (work/(name+'.json')).write_text(json.dumps(meta))
    with (report/(name+'_piles.csv')).open('w',newline='') as fp:
        table=csv.writer(fp);table.writerow(['module','x','y','z','foot','bed']);table.writerows(supports)
    print(name,len(meshes),'surfaces',boards,'boards',len(supports),'posts',len(skin)//3,'walk triangles')

all_profiles={}
def measure(label,pos,start,end,w):
    axis=[];minimum=999.;maxgrade=0.
    for s in np.linspace(start,end,math.ceil((end-start)/.20)+1):
        p=pos(s,0)
        if axis:maxgrade=max(maxgrade,abs(p[1]-axis[-1][1])/(s-prev))
        prev=s
        pts=[pos(s,t) for t in np.linspace(-w,w,13)]
        delta=min(q[1]-ground(q) for q in pts)
        minimum=min(minimum,delta)
        axis.append([*p,delta,ground(p),*pts[0],*pts[-1]])
    all_profiles[label]=axis
    print(label,'minimum free',minimum,'max slope',maxgrade,'thresholds',axis[0][:5],axis[-1][:5])
    assert minimum>=.003,(label,minimum)
for name in ['P2','P5']:
    boards=0;meshes=defaultdict(list);skin=[];obstacles=[];supports=[]
    peat=float(name=='P5')
    if not peat:
        a=np.array(p2['axis']);length=a[-1,0]-p2['head_size_xz'][0]*.5
        def pier(s,t):
            angle=min(0,(s-5.)/5.5)
            # Analytical tangent of the 5.5 m arc, interpolated heights and XZ surveyed stations.
            x,y,z=[np.interp(s,a[:,0],col) for col in a.T[1:]]
            slope=-.19*t*max(0.,1.-s/2.95)
            return vertex(x-math.sin(angle)*t,z+math.cos(angle)*t,y+slope+.030*max(0.,1.-s/9.))
        c=np.array(p2['head_center'])
        def platform(s,t):return c+vertex(s,t,0.)
        measure('P2',pier,0,length,.9)
        measure('head',platform,-1.8,1.8,2.7)
        build('P2',pier,0,length,.9)
        build('Head',platform,-1.8,1.8,2.7,True)
        for x in [-1.57,1.57]:
            for z in [-2.49,2.49]:
                pole(platform(x,z)+up*rand(.52,.81),.119,True)
        beam(platform(-1.48,2.53)+up*.061,platform(1.48,2.53)+up*.061,.122,.125,True)
    else:
        center=vertex(-250.,320.,p5['hub_y'])
        def hub(s,t):return center+vertex(s,t,0.)
        measure('hub',hub,-1.8,1.8,1.8)
        build('Hub',hub,-1.8,1.8,1.8,True)
        for tag,rows in p5['branches'].items():
            ds=np.array([r['distance_m'] for r in rows]);end=ds[-1]
            d=vertex(rows[-1]['x']+250,rows[-1]['z']-320,0.)/end
            perp=lateral(d);k=abs(d).argmax()
            start=1.8/abs(d[k])
            samples=np.linspace(start,end,math.ceil((end-start)*10)+1)
            h=np.interp(samples,ds,[r['deck_y'] for r in rows])
            def xz(s,t):
                jog=-t*perp[k]/d[k]*np.maximum(0.,1.-(s-start)/2.45)
                return center+(s+jog)[...,None]*d+np.asarray(t)[...,None]*perp
            pts=xz(samples[:,None],np.linspace(-.75,.75,17))
            terrain=at(pts[:,:,0],pts[:,:,2]).max(axis=1)
            h=np.maximum(h,terrain+.026+.205*sat((end-samples)/4))
            h[0]=p5['hub_y']
            m=.0898*(samples[1]-samples[0])
            for i in range(1,len(h)):h[i]=max(h[i],h[i-1]-m)
            for i in range(len(h)-1,0,-1):h[i-1]=max(h[i-1],h[i]-m)
            smooth=np.convolve(np.pad(h,5,mode="edge"),np.ones(11)/11,'valid')
            h[1:-1]=np.maximum(h[1:-1],smooth[1:-1])
            assert abs(h[0]-p5['hub_y'])<.002
            def arm(s,t):
                p=xz(np.float64(s),t)
                p[1]=np.interp(s,samples,h)
                return p
            measure(tag,arm,start,end,.7)
            build(tag,arm,start,end,.7)
    export(name)
(report/'sections.json').write_text(json.dumps(all_profiles,indent=1))
