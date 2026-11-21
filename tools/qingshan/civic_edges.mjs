// Keep the survey's six textured faces, including the UV scale and orientation on each
// side. Only complete rectangular solids receive a millimetre- or centimetre-scale fillet.
const edgeRadius = new Map([
  ['plaster', .075], ['earth', .055], ['stone', .065], ['stoneBlock', .055],
  ['timber', .028], ['paving', .035], ['concrete', .045], ['metal', .012], ['lampGlow', .018]
]);
const faceCorners = [0, 1, 2, 5];

function mapTimberGrain(geometry) {
  const {position, uv} = geometry.attributes;
  for (let i = 0; i+5 < position.count; i += 6) {
    // Preserve intentionally tiled or atlas-mapped wood. The default square UVs on
    // long beams otherwise stretch a full set of planks across a single handrail.
    if (uv.getX(i) !== 0 || uv.getY(i) !== 0 || uv.getX(i+1) !== 1 || uv.getY(i+1) !== 0
      || uv.getX(i+2) !== 1 || uv.getY(i+2) !== 1 || uv.getX(i+5) !== 0 || uv.getY(i+5) !== 1) continue;
    const length = j => Math.hypot(position.getX(i+j)-position.getX(i),
      position.getY(i+j)-position.getY(i), position.getZ(i+j)-position.getZ(i));
    const width = length(1), height = length(5);
    const across = (position.getX(i)*.19 + position.getZ(i)*.23) % 1;
    const along = (position.getY(i)*.11) % 1;
    for (let j = i; j < i+6; j++) {
      const x = uv.getX(j)*width, y = uv.getY(j)*height;
      uv.setXY(j, across + (width > height ? y : x) / .96, along + (width > height ? x : y) / 2.3);
    }
  }
}

function isSurveyBlock(positions, start) {
  if (start + 36 > positions.count) return false;
  const same = (a, b) => {
    const i = start + a, j = start + b;
    return positions.getX(i) === positions.getX(j) && positions.getY(i) === positions.getY(j)
      && positions.getZ(i) === positions.getZ(j);
  };
  // The source block builder emits front, back, left, right, top, bottom in this order.
  const corners = [[0,1,2,5], [6,7,8,11], [7,0,5,8], [1,6,11,2], [5,2,11,8], [7,6,1,0]];
  return corners.every(([a,b,c,d], face) => {
    const i = face * 6;
    return same(i,a) && same(i+1,b) && same(i+2,c) && same(i+3,a) && same(i+4,c) && same(i+5,d);
  });
}

export function finishDeckLights(T, mergeGeometries, scene, materials) {
  const lights = scene.getObjectByName('reservoir deck|lampGlow');
  if (!lights) return;
  const positions = lights.geometry.attributes.position;
  const lenses = [], fittings = [];
  for (let i = 0; i < positions.count; i += 36) {
    if (!isSurveyBlock(positions,i)) return;
    const base = new T.Vector3().fromBufferAttribute(positions,i);
    const center = new T.Vector3().fromBufferAttribute(positions,i+11).lerp(base,.5);
    const width = base.distanceTo(new T.Vector3().fromBufferAttribute(positions,i+1));
    const height = positions.getY(i+5)-base.y;
    const turn = profile => {
      const points = profile.map(([r,y]) => new T.Vector2(r*width,y*height));
      const mesh = new T.LatheGeometry(points,20).translate(center.x,center.y,center.z);
      const white = new Float32Array(mesh.attributes.position.count*3).fill(1);
      mesh.setAttribute('color',new T.BufferAttribute(white,3));
      return mesh;
    };
    lenses.push(turn([[.40,-.32],[.45,-.26],[.48,-.12],[.48,.19],[.45,.29],[.40,.33]]));
    fittings.push(turn([[0,-.50],[.43,-.50],[.52,-.44],[.52,-.35],[.47,-.29],[.41,-.28]]));
    fittings.push(turn([[.42,.28],[.51,.30],[.53,.35],[.49,.41],[.33,.47],[0,.50]]));
  }
  lights.geometry = mergeGeometries(lenses);
  lights.material = materials.opalLamp;
  lights.name = 'reservoir deck|opalLamp';
  const metal = new T.Mesh(mergeGeometries(fittings),materials.lampBronze);
  metal.name = 'reservoir deck|lampBronze';
  scene.add(metal);
}

export function finishCivicEdges(T, toCreasedNormals, geometry, material) {
  if (!edgeRadius.has(material) || geometry.index) return geometry;
  const attributes = geometry.attributes;
  const positions = attributes.position;
  if (material === 'timber') mapTimberGrain(geometry);
  // A hexagonal handrail or a round column should carry one continuous highlight.
  // Right angles on unmodified profiles, and cap normals, remain separate.
  toCreasedNormals(geometry, 68 * Math.PI / 180);
  const output = {position: [], normal: [], uv: [], color: []};
  const point = i => new T.Vector3().fromBufferAttribute(positions, i);
  const copyVertex = i => {
    for (const key of Object.keys(output)) {
      const {array, itemSize} = attributes[key];
      for (let k = 0; k < itemSize; k++) output[key].push(array[i * itemSize + k]);
    }
  };

  function roundedFace(start, radius) {
    const [a, b, , d] = faceCorners.map(k => point(start + k));
    const u = b.sub(a), v = d.sub(a);
    const width = u.length(), height = v.length();
    u.divideScalar(width);
    v.divideScalar(height);
    const normal = new T.Vector3().crossVectors(u, v).normalize();
    const uv = faceCorners.map(k => new T.Vector2().fromBufferAttribute(attributes.uv, start + k));
    const color = new T.Vector3().fromBufferAttribute(attributes.color, start);
    const grid = [];
    for (const y of [0, radius, height-radius, height]) {
      for (const x of [0, radius, width-radius, width]) {
        const coreX = T.MathUtils.clamp(x, radius, width-radius);
        const coreY = T.MathUtils.clamp(y, radius, height-radius);
        const n = normal.clone().multiplyScalar(radius)
          .addScaledVector(u, x-coreX).addScaledVector(v, y-coreY).normalize();
        const p = a.clone().addScaledVector(u, coreX).addScaledVector(v, coreY)
          .addScaledVector(normal, -radius).addScaledVector(n, radius);
        const s = x / width, t = y / height;
        const coord = uv[0].clone().lerp(uv[1], s).lerp(uv[3].clone().lerp(uv[2], s), t);
        grid.push({p, n, coord});
      }
    }
    for (let row = 0; row < 3; row++) {
      for (let col = 0; col < 3; col++) {
        const k = row * 4 + col;
        for (const index of [k, k+1, k+5, k, k+5, k+4]) {
          const {p, n, coord} = grid[index];
          output.position.push(p.x,p.y,p.z);
          output.normal.push(n.x,n.y,n.z);
          output.uv.push(coord.x,coord.y);
          output.color.push(color.x,color.y,color.z);
        }
      }
    }
  }

  let rounded = false;
  for (let i = 0; i < positions.count;) {
    if (isSurveyBlock(positions, i)) {
      const a = point(i);
      const shortest = Math.min(...[1, 5, 7].map(k => a.distanceTo(point(i+k))));
      if (shortest >= .052) {
        const radius = Math.min(edgeRadius.get(material), shortest * .25);
        for (let face = 0; face < 6; face++) roundedFace(i + 6*face, radius);
        i += 36;
        rounded = true;
        continue;
      }
    }
    for (let j = 0; j < 3; j++) copyVertex(i++);
  }
  if (!rounded) return geometry;
  const result = new T.BufferGeometry();
  for (const [key, values] of Object.entries(output)) {
    result.setAttribute(key, new T.Float32BufferAttribute(values, attributes[key].itemSize));
  }
  return result;
}
