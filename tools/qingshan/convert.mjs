// Offline bridge from the supplied Three.js r170 authoring folder. No JS ships in the game.
import fs from 'node:fs';
import {exportFieldworker} from './fieldworker.mjs';
import {finishCivicEdges, finishDeckLights} from './civic_edges.mjs';
import {execFileSync} from 'node:child_process';
import path from 'node:path';
import {createRequire} from 'node:module';
import {fileURLToPath, pathToFileURL} from 'node:url';

if (process.argv.length !== 4) throw Error('Usage: node convert.mjs <场景源码> <temporary directory>');
const src = path.resolve(process.argv[2]), stage = path.resolve(process.argv[3]);
const game = fileURLToPath(new URL('../../game/', import.meta.url));
const asset = name => path.join(src, 'assets', name);
const read = name => fs.readFileSync(asset(name));
const json = name => JSON.parse(read(name));
const moduleAt = name => import(pathToFileURL(path.join(src, name)));
const requireSource = createRequire(path.join(src, 'package.json'));
const T = await import(pathToFileURL(requireSource.resolve('three').replace(/three\.cjs$/, 'three.module.js')));
const {GLTFExporter} = await import(pathToFileURL(requireSource.resolve('three/addons/exporters/GLTFExporter.js')));
const {mergeGeometries, mergeVertices, toCreasedNormals} = await import(pathToFileURL(requireSource.resolve('three/addons/utils/BufferGeometryUtils.js')));
const {Builder, atSite, tint} = await moduleAt('geometry.js');
const {Furnishings} = await moduleAt('instances.js');
const {terrain, paths} = await moduleAt('landscape.js');
const {closeVegetation} = await moduleAt('vegetation.js');
const {landmarks} = await moduleAt('structures.js');
const {detailLandmarks, streetFurniture, deckClearance} = await moduleAt('street.js');
const {WalkSurfaces} = await moduleAt('walk-surfaces.js');
const {buildHomesteads} = await moduleAt('homesteads.js');
const {dressLanes} = await moduleAt('yards.js');
const {walkingStops} = await moduleAt('walker.js');
const geo = json('geography.json');
fs.mkdirSync(stage, {recursive: true});
const textureDir = path.join(game, 'assets/textures/qingshan');
const modelDir = path.join(game, 'assets/models/qingshan');
for (const dir of [textureDir, modelDir]) fs.mkdirSync(dir, {recursive: true});
const copy = (name, target) => fs.copyFileSync(asset(name), path.join(target, name));
const textures = 'ranges valley view-above ortho cover4 groundAO forestFloor paddy garden footpath paving sky foliage boughs bark plaster brick stone stoneBlock earth roof clay thatch asphalt concrete timber libLeft libMiddle libRight visitorFront doors joinery'.split(' ');
for (const key of textures) copy(key + '.webp', textureDir);
for (const key of ['roof', 'stoneBlock', 'brick', 'plaster', 'timber', 'asphalt', 'footpath']) copy('normal-' + key + '.webp', textureDir);
copy('water.png', textureDir);
copy('map.jpg', textureDir);
const refs = json('references.json');
for (const id of Object.keys(refs)) copy('ref-' + id + '.webp', textureDir);

// The temporary binary stores Godot-layout vertex arrays and instance buffers for the native scene baker.
const bin = fs.openSync(path.join(stage, 'surfaces.bin'), 'w');
let offset = 0;
const write = data => {
  const bytes = Buffer.from(data.buffer, data.byteOffset, data.byteLength);
  const location = [offset, bytes.length];
  fs.writeSync(bin, bytes);
  offset += bytes.length;
  return location;
};
const meshes = [], batches = [], groups = [];
const slateLight = new T.Color("#a3aba8");
const buffers = Object.fromEntries(['nearDem','farDem','nearwoods','farwoods'].map(k => [k, read(k + '.bin').toString('base64')]));
const land = new T.Scene();
const height = terrain(land, buffers, geo, {ranges:new T.Texture()}, null, null, {});
fs.copyFileSync(asset('nearDem.bin'), path.join(stage, 'height.bin'));
const materials = new Proxy({}, {get(target, key) {
  if (!target[key]) {
    const mat = new T.MeshStandardMaterial({name: key, side: T.DoubleSide, vertexColors: true});
    target[key] = mat;
  }
  return target[key];
}});
function surface(geometry, material, indexMesh = true) {
  const g = indexMesh && !geometry.index ? mergeVertices(geometry, 0.0001) : geometry;
  const pos = g.getAttribute('position'), uv = g.getAttribute('uv'), col = g.getAttribute('color');
  const srcIndices = g.index?.array || Array.from({length: pos.count}, (_, i) => i);
  const indices = Int32Array.from(srcIndices);
  for (let i = 0; i < indices.length; i += 3) [indices[i+1], indices[i+2]] = [indices[i+2], indices[i+1]];
  const row = {mat: material, p: write(pos.array), n: write(g.getAttribute('normal').array), i: write(indices)};
  if (uv && material !== 'terrain') {
    const coords = Float32Array.from(uv.array);
    for (let i = 1; i < coords.length; i += 2) coords[i] = 1 - coords[i];
    row.uv = write(coords);
  }
  if (uv && g.index && ['roof','clay','stoneBlock','brick','plaster','timber'].includes(material)) {
    g.computeTangents();
    const tangent = Float32Array.from(g.attributes.tangent.array);
    // Flipping V reverses the tangent frame's handedness.
    for (let i=3;i<tangent.length;i+=4) tangent[i] = -tangent[i];
    row.tangent = write(tangent);
  }
  if (col) {
    const colors = new Uint8ClampedArray(pos.count * 4);
    const c = new T.Color();
    for (let i = 0; i < pos.count; i++) {
      c.fromBufferAttribute(col, i);
      if (material === 'roof') c.lerp(slateLight, .11);
      c.convertLinearToSRGB();
      colors.set([c.r*255, c.g*255, c.b*255, 255].map(Math.round), i*4);
    }
    row.col = write(colors);
  }
  return row;
}
for (const [i, node] of land.children.entries()) {
  meshes.push({name: 'Tile_' + i, layer: 'Terrain', surfaces: [surface(node.geometry, 'terrain', false)]});
}

const nav = new WalkSurfaces(geo, height);
const civic = new T.Scene(), civicBuilder = new Builder(materials), extraTrees = [], pots = [];
const details = new Furnishings(civic, materials);
paths(civicBuilder, geo, height);
landmarks(civicBuilder, geo, height, extraTrees);
detailLandmarks(civicBuilder, geo, height, nav, details, pots);
civicBuilder.finish(civic);
for (const [i, [name, level, outline]] of geo.lakes.entries()) {
  const shape = new T.Shape(outline.map(([x,z]) => new T.Vector2(x,-z)));
  const g = new T.ShapeGeometry(shape);
  g.rotateX(-Math.PI/2);
  g.translate(0, level + 0.05, 0);
  const mesh = new T.Mesh(g, name === '龙坞水库' ? materials.lake : materials.stream);
  mesh.name = name === '龙坞水库' ? 'Reservoir_Longwu' : 'Pond_' + i;
  civic.add(mesh);
}

// Detailed residential facades in nearby cells; distant cells keep the same footprint,
// roof triangles, facade openings and colours, without the recessed reveals and soffits.
const houses = new T.Scene();
buildHomesteads(houses, geo, height, materials, details, nav, pots);
const districts = new Map();
function district(key) {
  if (!districts.has(key)) districts.set(key, {near: [], far: [], bounds: new T.Box3()});
  return districts.get(key);
}
for (const node of houses.children) {
  const [name, mat] = node.name.split('|');
  const d = district(name.split(' ')[1]);
  const g = node.geometry;
  g.computeBoundingBox();
  d.bounds.union(g.boundingBox);
  const full = surface(g, mat);
  d.near.push(full);
  if (mat === 'roof' || mat === 'clay') d.far.push(full);
  if (mat === 'doors' || mat === 'joinery') {
    const flat = g.clone();
    const p = flat.attributes.position, n = flat.attributes.normal;
    for (let i = 0; i < p.count; i++) p.setXYZ(i, p.getX(i)+n.getX(i)*0.28, p.getY(i), p.getZ(i)+n.getZ(i)*0.28);
    d.far.push(surface(flat, mat));
  }
}
houses.clear();
const shells = new Builder(materials);
const fascia = new Builder(materials);
const limewash = ['#eee9dc', '#e5e2d6', '#dcd7c8', '#eae3d0', '#e5e1d7', '#dcdcd3', '#ece6da'].map(tint);
// Along a straight wall the eave follows the lowest of the roof planes. Split
// only where that plane changes, including shortened ridges on hipped roofs.
function eaveProfile(roof, a, b) {
  const [u0,v0,u1,v1,hip,pitch] = roof;
  const hipSlope = hip ? (v1-v0)/(2*hip) : 0;
  const planes = ([u,v]) => hip
    ? [v-v0, v1-v, (u-u0)*hipSlope, (u1-u)*hipSlope] : [v-v0, v1-v];
  const start = planes(a), end = planes(b);
  const at = t => start.map((v,i) => v + (end[i]-v)*t);
  const cuts = [0,1];
  for (let i = 1; i < start.length; i++) {
    for (let j = 0; j < i; j++) {
      const left = start[i]-start[j], right = end[i]-end[j];
      if (left*right >= 0) continue;
      const t = left/(left-right), heights = at(t);
      if (heights[i] <= Math.min(...heights)+.0001) cuts.push(t);
    }
  }
  return cuts.sort((s,t) => s-t).filter((t,i,sorted) => !i || t-sorted[i-1] > .0001)
    .map(t => [t, Math.max(0,Math.min(...at(t)))*pitch]);
}
for (const h of geo.homes) {
  const [x,z] = h.p;
  shells.district = Math.floor(x/150) + ',' + Math.floor(z/150);
  fascia.district = shells.district;
  const floor = height(x,z)+0.12, F = atSite(x,z,h.a,floor);
  const mat = h.style % 13 === 2 ? 'brick' : h.style % 11 === 3 ? 'earth' : 'plaster';
  const colour = mat === 'brick' ? tint('#d9cbb8') : limewash[h.style % limewash.length];
  const outline = h.outline;
  const area = outline.reduce((sum,[u,v],i) => {
    const [s,t] = outline[(i+1)%outline.length];
    return sum + u*t - v*s;
  }, 0);
  const loop = area <= 0 ? outline : [...outline].reverse();
  for (let i = 0; i < loop.length; i++) {
    const a = loop[i], b = loop[(i+1)%loop.length];
    const baseA = F(a[0],0,a[1]), baseB = F(b[0],0,b[1]);
    baseA[1] = Math.min(floor-.11, height(baseA[0],baseA[2])-.32);
    baseB[1] = Math.min(floor-.11, height(baseB[0],baseB[2])-.32);
    const w = Math.hypot(b[0]-a[0],b[1]-a[1]);
    const wallPoint = (t,y) => F(a[0]+(b[0]-a[0])*t,y,a[1]+(b[1]-a[1])*t);
    shells.quad('stoneBlock', [baseA,baseB,wallPoint(1,.50),wallPoint(0,.50)], tint('#b4b3a8'),
      [[0,(baseA[1]-floor)/2],[w/2,(baseB[1]-floor)/2],[w/2,.25],[0,.25]]);
    const top = eaveProfile(h.r,a,b);
    for (let j = 1; j < top.length; j++) {
      const [s,hs] = top[j-1], [t,ht] = top[j];
      const y0 = h.e+hs+.25, y1 = h.e+ht+.25;
      shells.quad(mat,[wallPoint(s,.50),wallPoint(t,.50),wallPoint(t,y1),wallPoint(s,y0)],colour,
        [[s*w/4,.125],[t*w/4,.125],[t*w/4,y1/4],[s*w/4,y0/4]]);
    }
  }
  // Roll the exposed tile edges along the measured roof polygon. Shared edges are
  // internal triangulation seams and must not leave a stripe across a roof.
  const edges = new Map();
  for (const tri of h.f) {
    for (let i = 0; i < 3; i++) {
      const a = tri[i], b = tri[(i+1)%3], inside = tri[(i+2)%3];
      const key = [a.join(','), b.join(',')].sort().join('|');
      if (edges.has(key)) edges.delete(key);
      else edges.set(key, [a,b,inside]);
    }
  }
  const clay = h.style % 15 === 1;
  const edgeColor = tint(clay ? '#a67660' : '#818986');
  for (const [a,b,inside] of edges.values()) {
    const dx = b[0]-a[0], dz = b[2]-a[2], length = Math.hypot(dx,dz);
    if (length < .12) continue;
    const sign = dz*(inside[0]-a[0])-dx*(inside[2]-a[2]) > 0 ? -1 : 1;
    const u = sign*dz/length, v = -sign*dx/length;
    const profile = (p,offset,drop) => F(p[0]+u*offset, h.e+p[1]+.29-drop, p[2]+v*offset);
    let topA = profile(a,-.025,-.010), topB = profile(b,-.025,-.010);
    for (const [offset,drop] of [[.034,.006],[.052,.050],[.030,.125]]) {
      const endA = profile(a,offset,drop), endB = profile(b,offset,drop);
      const corners = sign > 0 ? [topA, topB, endB, endA] : [topB, topA, endA, endB];
      fascia.quad('tileEdge', corners, edgeColor);
      topA = endA;
      topB = endB;
    }
  }
}
shells.finish(houses);
for (const node of houses.children) {
  const [cell, mat] = node.name.split('|');
  district(cell).far.push(surface(node.geometry, mat));
}
houses.clear();
fascia.finish(houses);
for (const node of houses.children) {
  const [cell, mat] = node.name.split('|');
  const edge = surface(node.geometry, mat);
  district(cell).near.push(edge);
  district(cell).far.push(edge);
}
for (const [cell, d] of districts) {
  const center = d.bounds.getCenter(new T.Vector3()).toArray();
  for (const lod of ['near','far']) meshes.push({name:'Homes_'+cell.replace(',', '_')+'_'+lod, layer:'Homes', surfaces:d[lod], center, lod});
}
const yards = new Builder(materials);
dressLanes(yards, geo, height, nav, details, pots);
yards.finish(civic);
streetFurniture(civic, geo, height, nav, details, pots);

// Store props once per form/material, then tile the instance transforms for frustum and distance culling.
for (const [form, geometry] of Object.entries(details.forms)) {
  const keys = new Set([...details.groups.values()].filter(g => g.form === form).map(g => g.mat));
  for (const mat of keys) groups.push({id: form+'_'+mat, surfaces:[surface(geometry, mat, false)]});
}
function putTransform(rows, m, j, color) {
  rows.push(m[j],m[j+4],m[j+8],m[j+12],m[j+1],m[j+5],m[j+9],m[j+13],m[j+2],m[j+6],m[j+10],m[j+14],color.r,color.g,color.b,1);
}
const propCells = new Map();
for (const g of details.groups.values()) {
  // Sub-metre trim and street furniture can share one draw call per form in a cell.
  const range = g.range <= 165 ? 155 : 370, group = g.form+'_'+g.mat;
  const key = [g.cell,group,range].join('|');
  if (!propCells.has(key)) propCells.set(key, {group,layer:'Furnishings',range,rows:[]});
  const rows=propCells.get(key).rows, color=new T.Color();
  for (let i=0; i<g.colors.length; i++) putTransform(rows,g.matrix,16*i,color.set(g.colors[i]).convertLinearToSRGB());
}
for (const entry of propCells.values()) batches.push({...entry,rows:write(Float32Array.from(entry.rows))});
details.groups.clear();

const treeFile = read('trees.bin');
// The source's CPU cover sampler reads two 720 × 588 canvas images during authoring.
function coverPixels(file) {
  return execFileSync('python3',['-c',
    'from PIL import Image; import sys; sys.stdout.buffer.write(Image.open(sys.argv[1]).convert("RGBA").resize((720,588),Image.Resampling.BILINEAR).tobytes())',
    asset(file)],{maxBuffer:4*1024*1024});
}
const coverData = {cover:{image:coverPixels('cover.webp')}, paveMask:{image:coverPixels('paveMask.png')}, bark:new T.Texture(), boughs:new T.Texture()};
globalThis.document = {createElement() {
  let pixels;
  return {getContext:()=>({drawImage(image) { pixels=image; },getImageData:()=>({data:pixels})})};
}};
const vegetation = new T.Scene();
const plantPools = closeVegetation(vegetation,geo,{trees:treeFile.toString('base64')},height,coverData,extraTrees,pots,nav,{});
delete globalThis.document;
for (let i=0;i<4;i++) groups.push({id:'tree_'+i,surfaces:[
  surface(vegetation.children[2*i].geometry,'bark'),surface(vegetation.children[2*i+1].geometry,'boughs')]});
for (const [i,mat] of [[8,'boughs'],[9,'boughs'],[10,'blades'],[11,'blades']])
  groups.push({id:'plant_'+i,surfaces:[surface(vegetation.children[i].geometry,mat)]});
// Sample the actual close-vegetation placements along the nine visits and the village lanes.
const anchors=Object.values(walkingStops(geo,nav)).map(stop=>stop.p);
const trailCells=new Set();
for (const [,kind,line] of geo.roads) {
  if (kind==='track' || kind==='path') continue;
  for (const [x,z] of line) {
    if (Math.abs(x)>1550 || Math.abs(z)>650) continue;
    const key=Math.floor(x/110)+','+Math.floor(z/110);
    if (!trailCells.has(key)) {trailCells.add(key);anchors.push([x,z]);}
  }
}
const plantCells=new Map(), visitedPlants=new Set(), nearTrees=new Set();
const plantKey=(x,z)=>Math.round(x*10)+','+Math.round(z*10);
for (const [x,z] of anchors) {
  plantPools.update(new T.Vector3(x,height(x,z)+1.7,z),true);
  for (const idx of [0,2,4,6,8,9,10,11]) {
    const pool=vegetation.children[idx], m=pool.instanceMatrix.array;
    const group=idx<8?'tree_'+idx/2:'plant_'+idx;
    for (let i=0;i<pool.count;i++) {
      const j=i*16, px=m[j+12], pz=m[j+14];
      const at=plantKey(px,pz), unique=group+'/'+at;
      if (visitedPlants.has(unique)) continue;
      visitedPlants.add(unique);
      if (idx<8) nearTrees.add(at);
      const key=[group,Math.floor(px/56),Math.floor(pz/56)].join('|');
      if (!plantCells.has(key)) plantCells.set(key,{group,layer:'Understory',range:idx<8?94:70,rows:[]});
      const color=new T.Color(1,1,1);
      if (pool.instanceColor) pool.getColorAt(i,color);
      putTransform(plantCells.get(key).rows,m,j,color.convertLinearToSRGB());
    }
  }
}
for (const entry of plantCells.values()) batches.push({...entry,rows:write(Float32Array.from(entry.rows))});
const treeCells = new Map(), clear = deckClearance(geo);
function plant(x,y,z,h,w,s,shade) {
  if (h>2 && clear(x,z)) return;
  const key = Math.floor(x/190)+','+Math.floor(z/190);
  if (!treeCells.has(key)) treeCells.set(key,[]);
  // Custom data: species atlas cell, source shade, wind phase and availability of close geometry.
  treeCells.get(key).push(w,0,0,x, 0,h,0,y, 0,0,w,z, (s%4)/3, shade, Math.abs(Math.sin(x*7.39+z*3.71)), nearTrees.has(plantKey(x,z)) ? 1 : 0);
}
for (let i=0; i<treeFile.length; i+=12) {
  const x=geo.near[0]+treeFile.readUInt16LE(i)/10, z=geo.near[1]+treeFile.readUInt16LE(i+2)/10;
  const s=treeFile.readUInt16LE(i+8), dense=s>=4;
  plant(x,height(x,z)-0.16,z,treeFile.readUInt16LE(i+4)/10*(dense?1.28:1.04),treeFile.readUInt16LE(i+6)/10*(dense?1.56:1.06),s,treeFile.readUInt16LE(i+10)/255);
}
for (const t of extraTrees) plant(...t);
for (const p of pots) plant(p.x,p.y+0.12,p.z,0.68+(p.kind%3)*0.16,0.68,2,0.92);
for (const rows of treeCells.values()) batches.push({group:'canopy', layer:'Groves', range:2450, rows:write(Float32Array.from(rows))});

const treeQuad = new T.PlaneGeometry(1,1);
treeQuad.translate(0,0.5,0);
groups.push({id:'canopy',surfaces:[surface(treeQuad,'canopy_billboard',false)]});
fs.closeSync(bin);
fs.writeFileSync(path.join(stage,'manifest.json'), JSON.stringify({meshes,groups,batches,nearN:geo.nearN}));

// Preserve the original collision footprints, elevated courtyards and the graded lake boardwalk.
const unique = index => [...new Set([...index.cells.values()].flat())];
const walls = unique(nav.walls).map(o => o.p ? o.p : [o.x,o.z,o.r]);
const pads = [];
for (const d of unique(nav.decks)) {
  if (typeof d.level === 'number') { pads.push([d.p,d.level,d.blend]); continue; }
  const [a,b,c,e] = d.p, interp = (p,q,t) => p.map((v,i)=>v+(q[i]-v)*t);
  for (let i=0; i<64; i++) {
    const p=[interp(a,b,i/64),interp(a,b,(i+1)/64),interp(e,c,(i+1)/64),interp(e,c,i/64)];
    const mid=interp(p[0],p[2],0.5);
    pads.push([p,d.level(...mid),0.05]);
  }
}
const stringify = v => JSON.stringify(v, (_k,n)=>typeof n === 'number' ? Math.round(n*10000)/10000 : n);
const saveData = (name, data) => fs.writeFileSync(path.join(game,'data',name), stringify(data)+'\n');
saveData('qingshan_walk.json',{bounds:geo.near, walls, pads, lakes:geo.lakes.map(l=>l[2]), roads:geo.roads.map(([w,,p])=>[w,p])});
const sites = [
  ['overview','山谷鸟瞰',[-238,122],608,17,-0.72,10,['A01_01','R06_08','R09_03']],
  ['fields','田埂与村舍',[-411,391],214,12,1.72,4,['A01_09','A01_07','A01_01']],
  ['school','青山学堂',null,87,23,-0.47,2.6,['R04_02','R04_05','R04_01']],
  ['market','塔边菜市场',null,53,29,0.76,2.5,['R09_06','R09_02']],
  ['library','融设计图书馆',null,51,14,-1.98,3.9,['R01_05','R01_01']],
  ['visitor','青山访客中心',null,55,13,0.92,3.5,['R05_01','R05_03']],
  ['nature','青山自然学校',null,55,16,-0.30,2.7,['R03_02','R03_06']],
  ['hall','新文化礼堂',null,45,24,-0.82,4.6,['R06_01','R06_08']],
  ['lake','龙坞水库',[1446,-422],150,15,-1.48,3.2,['N02_08','N01_01','R10_05']],
];
const stops = walkingStops(geo,nav);
const visits = sites.map(([id,name,p,range,pitch,yaw,up,photos])=>{
  const [x,z]=p || geo.spots[id].p, stop=stops[id], eye=nav.safe(...stop.p);
  const groundLevel = id === 'lake' ? geo.lakes.find(l=>l[0]==='龙坞水库')[1] : height(x,z);
  return {id,name, orbit:[x,groundLevel+up,z,range,pitch,yaw], walk:[...eye,...stop.look,stop.pitch], photos};
});
saveData('qingshan_sites.json',{sites:visits, references:refs});

// Fictional household entries deliberately occupy existing buildings at the edge of the fields.
const marks=['[gd_scene format=3]','','[node name="HouseMarkers" type="Node3D"]'];
const fmt=v=>Number(v.toFixed(3));
for (const [i,idx] of [261,262,265,266,269,270,271,268].entries()) {
  const h=geo.homes[idx], [x,z]=h.p, top=h.e+Math.max(...h.f.flat().map(p=>p[1]))+0.42;
  const [a,b,c,d]=h.r, F=atSite(x,z,h.a,height(x,z)+0.12), pos=F((a+c)/2,0,(b+d)/2);
  marks.push('', '[node name="h0'+(i+1)+'" type="Marker3D" parent="."]',
    'position = Vector3('+pos.map(fmt).join(', ')+')','rotation = Vector3(0, '+fmt(-h.a)+', 0)',
    'metadata/house_size = Vector3('+[c-a,top,d-b].map(fmt).join(', ')+')');
}
fs.writeFileSync(path.join(game,'scenes/world/house_markers.tscn'),marks.join('\n')+'\n');

// GLB is the editable civic/roads interchange. The import hook binds the shared Godot materials.
finishDeckLights(T,mergeGeometries,civic,materials);
for (const node of civic.children) {
  if (node.isLineSegments) { node.material.name='wire'; continue; }
  const [district,mat]=node.name.split('|');
  if (/^(landmark |公共建筑细部 |reservoir deck|水库上岸木栈道)/.test(district)) {
    node.geometry = finishCivicEdges(T, toCreasedNormals, node.geometry, mat);
  }
  const g=node.geometry;
  const uv=g.getAttribute('uv');
  if (uv) for (let i=0;i<uv.count;i++) uv.setY(i,1-uv.getY(i));
  if (!g.index) node.geometry=mergeVertices(g,0.0001);
  const tidy=district.replace('landmark ', 'Landmark_').replace('公共建筑细部 ', 'Details_')
    .replace('village roads','Roads').replace('reservoir deck','LakeDeck').replace('水库上岸木栈道','Gangway')
    .replace('院落 ','Yard_').replace(/,/g,'_');
  node.name=mat ? tidy+'_'+mat : tidy;
}
globalThis.FileReader = class {
  async readAsArrayBuffer(blob) { this.result=await blob.arrayBuffer(); this.onloadend?.(); }
};
const glb = await new GLTFExporter().parseAsync(civic,{binary:true,onlyVisible:false});
fs.writeFileSync(path.join(modelDir,'scene.glb'), Buffer.from(glb));
const {walkerBody} = await moduleAt('walk-body.js');
await exportFieldworker(T,GLTFExporter,walkerBody,modelDir,textureDir);
console.log('Baked source geometry:',geo.homes.length,'homes,',geo.roads.length,'roads,',geo.lakes.length,'water bodies,',geo.treeN,'tree records.',(glb.byteLength/1048576).toFixed(1),'MiB civic GLB.');
