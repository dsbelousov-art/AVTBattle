// Wrap existing PNG pixel data as lossless animation, without resampling or quantization.
const fs = require('node:fs');
const {crc32} = require('node:zlib');
const [dir,out] = process.argv.slice(2);
function ints(...values) {
  const b = Buffer.alloc(values.length*4);
  values.forEach((v,i)=>b.writeUInt32BE(v,i*4));
  return b;
}
function chunk(type, data) {
  const raw=Buffer.concat([Buffer.from(type),data]);
  return Buffer.concat([ints(data.length),raw,ints(crc32(raw))]);
}
function animate(name,frames) {
  const result=[];
  let seq=0, header;
  for (const [file,delay] of frames) {
    const png=fs.readFileSync(dir+'/'+file+'.png');
    const parts=[];
    for (let k=8;k<png.length;) {
      const len=png.readUInt32BE(k);
      const type=png.toString('ascii',k+4,k+8);
      const data=png.subarray(k+8,k+8+len);
      if (type==='IHDR') {
        if (!header) {
          header=data;
          result.push(png.subarray(0,8),chunk(type,data),chunk('acTL',ints(frames.length,0)));
        }
        if (!header.equals(data)) throw Error('Inconsistent PNG frame '+file);
      }
      if(type==='IDAT') parts.push(data);
      k+=len+12;
    }
    const timing=Buffer.alloc(6);
    timing.writeUInt16BE(delay,0);
    timing.writeUInt16BE(1000,2);
    result.push(chunk('fcTL',Buffer.concat([ints(seq++),header.subarray(0,8),ints(0,0),timing])));
    result.push(seq===1? chunk('IDAT',Buffer.concat(parts)) : chunk('fdAT',Buffer.concat([ints(seq++),...parts])));
  }
  result.push(chunk('IEND',Buffer.alloc(0)));
  fs.writeFileSync(out+'/'+name+'.apng',Buffer.concat(result));
}
const solo=[];
for(const [act,ms] of [['idle',133],['walk',50],['walk',50],['attack01',83],['aoe',83],['hurt',100],['enrage',83],['summon',100],['death',125]]) {
  for(let i=0;i<(act==='walk'?16:act==='hurt'?6:9);i++) solo.push([act+i,act==='death'&&i===8?750:ms]);
}
animate('voevoda',solo);
if (fs.existsSync(dir+'/battle/99.png')) animate('voevoda_battle',Array.from({length:100},(_,i)=>['battle/'+i,50]));
if (fs.existsSync(dir+'/zoom/99.png')) animate('voevoda_close',Array.from({length:100},(_,i)=>['zoom/'+i,50]));
