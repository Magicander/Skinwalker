// Offline only. meshoptimizer 0.22.0 and three 0.175.0 examples/jsm/libs/basis in .build37
const fs=require("fs"),z=require("zlib"),w=__dirname+"/../.build37/";
const decoder=require(w+"meshopt_decoder.js"),Basis=require(w+"basis_transcoder.js");
const file=fs.readFileSync("assets/krucze/trees/norway-spruce-v1-lod0.glb");
const end=20+file.readUInt32LE(12),doc=JSON.parse(file.subarray(20,end)),data=file.subarray(end+8)
const slice=v=>data.subarray(v.byteOffset||0,(v.byteOffset||0)+v.byteLength)
function u32(n){let a=Buffer.alloc(4);a.writeUInt32BE(n);return a}
function chunk(t,b){let d=Buffer.concat([Buffer.from(t),b]);return Buffer.concat([u32(b.length),d,u32(z.crc32(d))])}
async function run(){
 await decoder.ready
 let basis=await Basis({wasmBinary:fs.readFileSync(w+'basis_transcoder.wasm')});basis.initializeBasis()
 for(const [i,image] of doc.images.entries()){
  let k=new basis.KTX2File(new Uint8Array(slice(doc.bufferViews[image.bufferView])))
  if(!k.startTranscoding())throw Error(image.name)
  let x=k.getWidth(),y=k.getHeight(),pixels=Buffer.alloc(x*y*4)
  if(!k.transcodeImage(pixels,0,0,0,13,0,-1,-1))throw Error("RGBA")
  let rows=Buffer.alloc(y*(x*4+1))
  for(let j=0;j<y;j++)pixels.copy(rows,1+j*(x*4+1),j*x*4,(j+1)*x*4)
  let uri=i+'.png'
  fs.writeFileSync(w+uri,Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'),chunk('IHDR',Buffer.concat([u32(x),u32(y),Buffer.from([8,6,0,0,0])])),chunk('IDAT',z.deflateSync(rows)),chunk('IEND',Buffer.alloc(0))]))
  console.log(image.name,x,y,k.getHasAlpha())
  doc.images[i]={uri};k.close();k.delete()
 }
 for(let t of doc.textures)t.source=t.extensions.KHR_texture_basisu.source
 let parts=[],offset=0
 for(let v of doc.bufferViews){
  let e=v.extensions?.EXT_meshopt_compression
  if(!e)continue
  let buf=Buffer.alloc(e.count*e.byteStride)
  decoder.decodeGltfBuffer(buf,e.count,e.byteStride,slice(e),e.mode,e.filter)
  v.byteOffset=offset;parts.push(buf);offset+=buf.length
 }
 fs.writeFileSync(w+'tevy.bin',Buffer.concat(parts));doc.buffers=[{uri:"tevy.bin"}]
 fs.writeFileSync(w+'tevy.gltf',JSON.stringify(doc))
}
run()