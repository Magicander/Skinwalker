"""Import only new, catalogued assets. Run in Blender, without loading scenes into the project."""
import bpy, math, zlib
from mathutils import Matrix, Vector, Quaternion
if "--stage31" not in __import__("sys").argv: raise RuntimeError("expected --stage31")
__import__("os").chdir(__import__("pathlib").Path(__file__).resolve().parents[3])
from pathlib import Path
import numpy as np, struct, os, sys, json, zipfile, hashlib, csv
base=Path("maps/krucze")
out=base/"etap31"
work=base/".build31"
report=base/"raport/etap31"
ref=next(p for p in (Path("krucze_ref_031"),Path("Krucze_Etap31/krucze_ref_031")) if p.exists())
def read(path):return json.loads(Path(path).read_text(encoding="utf-8-sig"))
cat=read(ref/"KATALOG.json")

models=[Path(m['path'][6:]) for m in cat['models'][:15]]
for item in cat["archives"][1:10]:
    src=Path(item['path'][6:])
    dest=work/'assets'/src.stem
    with zipfile.ZipFile(src) as z:
        for member in z.infolist():
            p=Path(member.filename)
            if p.drive or p.root or ".." in p.parts or ":" in str(p) or (member.external_attr>>28)==10: raise ValueError(p)
            if p.suffix.lower() not in (['.png','.jpg','.bin','.gltf'] if src.stem.endswith('gltf') else ['.png','.jpg']):continue
            f=dest/p
            if not f.resolve().is_relative_to(dest.resolve()): raise ValueError(f)
            if not f.exists() or zlib.crc32(f.read_bytes())!=member.CRC:
                f.parent.mkdir(parents=True,exist_ok=True)
                f.write_bytes(z.read(member))
            if p.suffix=='.gltf': models.append(f)
assert len(models)==17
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
            name=obj.get('name','') or g['meshes'][obj['mesh']].get('name','')
            for pr in g['meshes'][obj['mesh']]['primitives']:
                j=pr['material']
                
                m=g['materials'][j]
                color=m.get("pbrMetallicRoughness",{}).get("baseColorTexture") or m.get("extensions",{}).get("KHR_materials_pbrSpecularGlossiness",{}).get("diffuseTexture",{})
                key=f"m{i}_{j}"
                if key not in materials:
                    materials[key]=dict(name=m.get('name',''),image=image(color) if color else "",factor=m.get("pbrMetallicRoughness",{}).get("baseColorFactor",[1]*4),source=i,
                                        normal=image(m["normalTexture"]) if "normalTexture" in m else '',
                                        cut=m.get('alphaMode','OPAQUE')!='OPAQUE',two=m.get("doubleSided",False))
                a=pr['attributes']
                p=acc(a['POSITION'])@xf[:3,:3].T+xf[:3,3]
                n=acc(a['NORMAL'])@np.linalg.inv(xf[:3,:3])
                n/=np.maximum(1e-8,np.linalg.norm(n,axis=1)[:,None])
                t=acc(a['TEXCOORD_'+str(color.get('texCoord',0))]).copy() if "TEXCOORD_0" in a else p[:,[0,1]].copy()
                uv=color.get('extensions',{}).get('KHR_texture_transform',{})
                if uv: t[:]=t*uv.get('scale',[1,1])+uv.get('offset',[0,0])
                faces=acc(pr['indices']).reshape(-1,3).astype('i') if 'indices' in pr else np.arange(len(p),dtype='i').reshape(-1,3)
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


entries={}
authors=[]
for i,path in enumerate(models):
    entries[i]=extract(i)
    g=gl(path)
    authors.append([path.name,g.get("asset",{}),g.get("extras",{})])
    with (report/"sources.tsv").open('w' if i==0 else 'a',encoding='utf8') as fp:
        for k,(name,key,(p,n,t,f)) in enumerate(entries[i]):
            print(i,k,name,key,len(f),np.round(p.min(0),3),np.round(np.ptp(p,0),3),sep='\t',file=fp)
(report/'metadata.json').write_text(json.dumps(authors,ensure_ascii=False,indent=2),encoding='utf8')
(work/'materials.json').write_text(json.dumps(materials),encoding='utf8')

def build(name,i,indices,units=1.,cap=0,mid=0,far=None,parts=None):
    raw=parts or [entries[i][j] for j in indices]
    tree=i in (6,10)
    p=np.vstack([s[0] for _,_,s in raw])
    low=p.min(0); high=p.max(0)
    root=(low+high)*.5
    root[1]=low[1]
    radius=0
    if tree:
        section=p[(p[:,1]>low[1]+.65)&(p[:,1]<low[1]+1.55)]
        root[::2]=np.median(section[:,::2],axis=0)
        radius=float(np.percentile(np.linalg.norm((section-root)[:,::2],axis=1),46))*units
    elif i in [0,2,7,8,11,16]:
        foot=p[p[:,1]<low[1]+(high[1]-low[1])*.075]
        root[::2]=np.median(foot[:,::2],axis=0)
    entry=catalog[name]=dict(source=i,tree=tree,radius=radius,size=((high-low)*units).tolist())
    for tier in ['near','mid']:
        if tier=='mid' and not mid and not far: continue
        take=[entries[i][j] for j in far] if tier=='mid' and far else raw
        limit=cap if tier=='near' else mid
        verts=[]
        entry[tier]=[]
        with (work/(name+'_'+tier)).open('wb') as fp:
            for _,key,s in take:
                if limit and len(s[-1])>limit:
                    if materials[key]['cut'] and i in (10,16): s=select(s,limit,1.19)
                    else:s=simplify(s,limit)
                v,n,t,f=s
                v=(v-root)*units
                assert len(f)>0 and all(np.isfinite(a).all() for a in (v,n,t))
                for arr in (v,n,t): arr.astype('<f').tofile(fp)
                f[:,[0,2,1]].astype('<i').tofile(fp)
                entry[tier].append([key,len(v),len(f)])
                used.add(key)
                verts.append(v)
        q=np.vstack(verts)
        entry[tier+'_extent']=np.max(abs(q),axis=0).tolist()
        entry[tier+'_bounds']=[q.min(0).tolist(),q.max(0).tolist()]
    print(name,np.round(entry['size'],2),round(radius,3))
for j in range(15):
    prefix="Bush_"+['big','medium','small'][j//5]+'_%03d_LOD'%(j%5+1)
    def tier(k):return [n for n,(tag,_,_) in enumerate(entries[0]) if tag.startswith(prefix+str(k)+'_')]
    assert tier(0) and tier(1) and tier(2)
    build('bush%02d'%j,0,tier(0),far=tier(1))
for k in range(9):build('shade%d'%k,1,[k],.01)
# Nine disconnected shrubs laid out as specimens in a single mesh. Split at empty X intervals.
tag,key,(p,n,t,f)=entries[2][0]
u=np.sort(p[:,0]); cuts=u[1:][np.diff(u)>.036]
label=np.searchsorted(cuts,p[:,0],side='right')
assert (np.ptp(label[f],axis=1)==0).all()
for j in np.unique(label):
    src=compact(p,n,t,f[label[f[:,0]]==j])
    build("sun%d"%j,2,[],cap=2400,mid=540,parts=[(tag,key,src)])
for i,stem,cap in [(3,'stone',0),(7,'broad',0),(9,'fungus',480),(14,'stick',350),(15,'chip',410),(16,'weed',500)]:
    for k in range(len(entries[i])):build(stem+str(k),i,[k],cap=cap)
for k in range(5):build('rush'+str(k),11,[2*k,2*k+1])
for i,name,scale,cap,mid in [(4,'tor',.00040,1600,350),(5,'cone',.133,390,0),
 (6,'split',1.,0,920),(8,'polypody',.43,760,265),(10,'oak',1.,0,1800),
 (12,'shingle',.042,164,0),(13,'billet',1.,1440,0)]:
    build(name,i,range(len(entries[i])),scale,cap,mid)
(work/'library.json').write_text(json.dumps(dict(meshes=catalog,materials={k:v for k,v in materials.items() if k in used}),indent=1))
print('meshes',len(catalog))
