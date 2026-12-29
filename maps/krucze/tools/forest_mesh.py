"""Source meshes -> normalized surfaces. Run only on an explicit offline rebuild in Blender."""
import bpy, hashlib, math
from mathutils import Matrix, Vector, Quaternion
from pathlib import Path
import numpy as np, json, struct, os, sys
if '--stage3' not in sys.argv: raise RuntimeError("expected --stage3")
os.chdir(Path(__file__).resolve().parents[3])
base=Path("maps/krucze")
work=base/".checks"
work.mkdir(exist_ok=True)
ref=next(p for p in (Path("krucze_ref_03"),Path("Krucze_Etap3/krucze_ref_03")) if p.exists())
lib=json.loads((ref/'zasoby.json').read_text(encoding="utf-8"))
models=[Path(m['path'][6:]) for m in lib['models']]
def gl(f):
 with open(f,'rb') as fp:
  if f.suffix=='.glb':
   fp.seek(12);size,tag=struct.unpack('<II',fp.read(8));return json.loads(fp.read(size))
 return json.loads(f.read_text(encoding="utf8"))

catalog={}
materials={}
used=set()


def compact(p,n,t,f):
    idx,inv=np.unique(f.reshape(-1),return_inverse=True)
    return p[idx],n[idx],t[idx],inv.reshape(-1,3).astype('i')


def components(f,size):
    # Connect UV islands along all 3 sides. Keep complete isolated blades and cards.
    labels=np.arange(size,dtype="i")
    a,b,c=f.T
    for _ in range(32):
        low=np.minimum(np.minimum(labels[a],labels[b]),labels[c])
        for i in (a,b,c): np.minimum.at(labels,i,low)
        labels=labels[labels]
        if (labels[a]==labels[b]).all() and (labels[a]==labels[c]).all(): break
    return labels


def extract(i):
    f=models[i]
    g=gl(f)
    if f.suffix=='.glb':
        with f.open("rb") as fp:
            fp.seek(12)
            fp.seek(struct.unpack('<I',fp.read(4))[0]+28)
            data=fp.read()
    else:
        data=(f.parent/g["buffers"][0]["uri"]).read_bytes()

    def acc(k):
        a=g["accessors"][k]
        v=g['bufferViews'][a['bufferView']]
        cols={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a["type"]]
        dt=np.dtype({5121:'u1',5123:'u2',5125:'u4',5126:'f4'}[a["componentType"]])
        return np.ndarray((a["count"],cols),dt,data,v.get("byteOffset",0)+a.get("byteOffset",0),
                          strides=(v.get('byteStride',cols*dt.itemsize),dt.itemsize))

    def image(k):
        im=g['images'][g['textures'][k['index']]['source']]
        if 'uri' in im:
            buf=(f.parent/im['uri'].replace('%20',' ')).read_bytes()
        else:
            view=g['bufferViews'][im['bufferView']]
            start=view.get('byteOffset',0)
            buf=data[start:start+view['byteLength']]
        token=hashlib.sha256(buf).hexdigest()[:16]+('.png' if buf[:4]==b'\x89PNG' else '.jpg')
        (work/token).write_bytes(buf)
        return token

    def visit(k,parent):
        obj=g['nodes'][k]
        if 'matrix' in obj: local=np.array(obj['matrix']).reshape(4,4).T
        else:
            q=obj.get('rotation',[0,0,0,1])
            local=np.array(Matrix.LocRotScale(Vector(obj.get('translation',[0]*3)),
                            Quaternion([q[-1]]+q[:3]),Vector(obj.get('scale',[1]*3))))
        xf=(parent@local).astype('f')
        if 'mesh' in obj:
            name=obj.get("name","")
            for pr in g['meshes'][obj['mesh']]['primitives']:
                j=pr['material']
                if i==11 and j not in (2,3): continue
                m=g['materials'][j]
                color=m.get("pbrMetallicRoughness",{}).get("baseColorTexture") or m["extensions"]["KHR_materials_pbrSpecularGlossiness"]["diffuseTexture"]
                key=f"m{i}_{j}"
                if key not in materials:
                    materials[key]=dict(name=m.get('name',''),image=image(color),source=i,
                                        normal=image(m["normalTexture"]) if "normalTexture" in m else '',
                                        cut=m.get('alphaMode','OPAQUE')!='OPAQUE',two=m.get("doubleSided",False))
                a=pr['attributes']
                p=acc(a['POSITION'])@xf[:3,:3].T+xf[:3,3]
                n=acc(a['NORMAL'])@np.linalg.inv(xf[:3,:3])
                n/=np.maximum(1e-8,np.linalg.norm(n,axis=1)[:,None])
                t=acc(a['TEXCOORD_'+str(color.get('texCoord',0))]).copy()
                uv=color.get('extensions',{}).get('KHR_texture_transform',{})
                if uv: t[:]=t*uv.get('scale',[1,1])+uv.get('offset',[0,0])
                faces=acc(pr['indices']).reshape(-1,3).astype('i')
                if np.linalg.det(xf[:3,:3])<0: faces=faces[:,::-1].copy()
                yield name,key,(p,n,t,faces)
        for c in obj.get("children",[]): yield from visit(c,xf)
    return list(s for k in g["scenes"][g.get('scene',0)]["nodes"] for s in visit(k,np.eye(4)))


def simplify(surface,limit):
    p,n,t,f=surface
    if len(f)<=limit: return surface
    mesh=bpy.data.meshes.new("work")
    mesh.from_pydata(p.tolist(),[],f.tolist())
    uv=mesh.uv_layers.new()
    uv.data.foreach_set("uv",np.ascontiguousarray(t[f.ravel()]).ravel())
    obj=bpy.data.objects.new("reduce",mesh)
    bpy.context.collection.objects.link(obj)
    dec=obj.modifiers.new("angle","DECIMATE")
    dec.ratio=limit/len(f)
    dec.use_collapse_triangulate=True
    result=obj.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
    v=np.empty((len(result.vertices),3),'f')
    result.vertices.foreach_get("co",v.ravel())
    normal=np.empty_like(v)
    result.vertices.foreach_get("normal",normal.ravel())
    ids=np.empty(len(result.loops),'i')
    result.loops.foreach_get("vertex_index",ids)
    tex=np.empty((len(ids),2),'f')
    result.uv_layers[0].data.foreach_get("uv",tex.ravel())
    vt=np.empty((len(v),2),'f')
    vt[ids]=tex # glTF vertices already split along UV seams
    bpy.data.objects.remove(obj,do_unlink=True)
    bpy.data.meshes.remove(mesh)
    return compact(v,normal,vt,ids.reshape(-1,3))


def select(surface,limit,grow=1):
    p,n,t,f=surface
    if len(f)<=limit: return surface
    group=components(f,len(p))
    rng=np.random.default_rng(3317)
    keep=rng.random(len(p))[group[f[:,0]]] < limit/len(f)
    if not keep.any(): return surface
    p,n,t,f=compact(p,n,t,f[keep])
    group=components(f,len(p))
    count=np.bincount(group,minlength=len(p)).clip(1)
    centers=np.column_stack([np.bincount(group,weights=x,minlength=len(p))/count for x in p.T])[group]
    return (p+(p-centers)*(grow-1)).astype('f'),n,t,f


def save(name,surfs,tree=False,mid=False):
    pos=np.vstack([s[0] for _,s in surfs])
    dims=np.ptp(pos,axis=0)
    root=(pos.min(axis=0)+pos.max(axis=0))/2
    root[1]=pos[:,1].min()
    radius=0
    if tree:
        if name.startswith('birch'): root[1]=max(-.03,root[1])
        stem=surfs[0][1][0]
        if name.startswith('spruce'): root[1]=stem[:,1].min()
        if name.startswith('pine_') and 'small' not in name:
            root[1]+=.52
            foot=stem[(stem[:,1]>root[1]+.3)&(stem[:,1]<root[1]+1)]
        else:
            if name.startswith('birch'): stem=pos
            foot=stem[stem[:,1]<root[1]+min(.28,dims[1]*.035)]
        root[::2]=(foot.min(axis=0)+foot.max(axis=0))[::2]/2
        # Radius at the body, excluding the flared bottom and thin twigs.
        section=stem[(stem[:,1]>root[1]+.28)&(stem[:,1]<root[1]+1.55)]
        r=np.linalg.norm((section-root)[:,::2],axis=1)
        radius=float(np.percentile(r,40)) if len(r) else .06
        radius={'birch4':.29,'birch5':.37,'pine_small_1':.065,'willow':.09}.get(name,radius)
        if name.startswith("pine_big"): radius=.24
        if name.startswith("pine_large"): radius=.39
        if name=="pine_medium_1": radius=.115
        dims[1]=pos[:,1].max()-root[1]
    entry=catalog.setdefault(name,dict(size=dims.tolist(),radius=radius,tree=tree))
    if tree and not mid:
        entry['foot']=np.round(np.ptp(foot,axis=0),3).tolist()
    label="mid" if mid else "near"
    entry[label]=[]
    with (work/(name+"_"+label)).open("wb") as stream:
        for key,(p,n,t,f) in surfs:
            used.add(key)
            assert len(f) and np.isfinite(p).all() and np.isfinite(t).all()
            (p-root).astype('<f4').tofile(stream)
            n.astype('<f4').tofile(stream)
            t.astype('<f4').tofile(stream)
            f[:,[0,2,1]].astype('<i4').tofile(stream)
            entry[label].append([key,len(p),len(f)])
    print(name,label,sum(r[2] for r in entry[label]),np.round(dims,2),round(radius,3),flush=True)


def fracture(s,trunk):
    # A lightning-broken leader. Retain the lower branch whorls, taper only
    # the last split section, leave an irregular rim instead of a pointed tip.
    p,n,t,f=s
    p=p.copy()
    if trunk:
        x,y,z=p.T
        split=8.4+.49*np.sin(x*52+z*28)+.23*np.sin(138*z)
        mask=y>8
        top=np.clip((y[mask]-8.)*.61,0,1)
        y[mask]=np.minimum(y[mask],split[mask]+.14*top)
        x[mask]+=top*.09
        z[mask]-=top*.11
    else:
        f=f[p[f,1].max(axis=1)<7.8]
    p[:,1]*=1.38
    return compact(p,n,t,f)


def trees():
    birch=extract(0)
    pine=extract(11)
    for mid in (False,True):
        for j in range(1,6):
            prefix="Birch"+("_"+str(j) if j>1 else "")+("_LOD2" if mid else "")+"_Birch_"
            save('birch'+str(j),[(k,s) for name,k,s in birch if name.startswith(prefix)],True,mid)
        for tag in ['big_1','big_2','big_3','large_1','large_2','medium_1','small_1']:
            prefix="Pine_"+tag+"_LOD"+("2" if mid else "0")+"_"
            save('pine_'+tag,[(k,s) for name,k,s in pine if name.startswith(prefix)],True,mid)
    save('seedling',[(k,s) for name,k,s in pine if name.startswith("Pine_sapling_1_LOD0")])
    for i,tag in [(24,"broken"),(26,"old"),(28,"young"),(30,"dense")]:
        parts=extract(i)
        for mid in (False,True):
            out=[]
            for _,k,s in parts:
                m=materials[k]['name']
                if "bark" in m:
                    out.append((k,simplify(s,450 if mid else 2200)))
                if m=="Picea_branch":
                    out.append((k,simplify(s,650 if mid else 3650)))
                if m=="Picea_abies_brch_dead" and not mid:
                    out.append((k,simplify(s,1050)))
                if m in ("Picea_fol_1","Picea_fol_2_short","Picea_fol_2"):
                    target={"Picea_fol_1":4800,"Picea_fol_2_short":6500,"Picea_fol_2":1700}[m]
                    if i==26 and m=="Picea_fol_2_short": target=4250
                    if mid: target=int(target*.26)
                    ratio=(len(s[3])/target)**.42
                    out.append((k,select(s,target,min(3.65,ratio))))
            save("spruce_"+tag,out,True,mid)
            if i==24:
                # A dead Picea, retain trunk & its connected scaffold and cut surface.
                bare=[(k,simplify(fracture(s,k=="m24_0"),450 if mid else 2600)) for _,k,s in parts
                      if "fol" not in materials[k]["name"] and k!="m24_2"]
                save("snag",bare,True,mid)
    small=extract(9)
    for mid in (False,True):
        leaves=select(small[1][2],120000,2.1)
        out=[("m9_2",simplify(small[2][2],550 if mid else 2200)),
             ("m9_0",simplify(small[0][2],950 if mid else 4300)),
             ("m9_1",simplify(leaves,3700 if mid else 15500))]
        save("willow",out,True,mid)


def floor_assets():
    for i,choices in {
        6:[("grass",0,160),("bent",4,90)],7:[("roots",0,3700)],8:[("heath",0,1300)],
        12:[("pinebush",0,500)],16:[("tuft",0,100)],17:[("reeds",0,180)],18:[("moss",0,30)],
        19:[("fern",2,245),("bracken",0,550)],20:[("shrub",3,920)],21:[("brush",1,720)],
        33:[("log",0,1800)],36:[("pebble",0,70)],37:[("slate",0,150)],
        38:[("erratic",0,1250)],39:[("granite",0,1350)],40:[("fallen",0,2850)],
        41:[("surface_root",1,900)],42:[("stump",0,1750)],43:[("stump2",0,1900)],
        44:[("twigs",2,320)]
    }.items():
        parts=extract(i)
        for name,j,target in choices:
            _,k,s=parts[j]
            save(name,[(k,simplify(s,target))])


trees()
floor_assets()
(work/"library.json").write_text(json.dumps(dict(meshes=catalog,materials={k:materials[k] for k in sorted(used)}),indent=2))
