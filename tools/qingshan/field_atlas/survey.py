"""Rebuild the reviewed chart and hydrology plate without exporting any aerial imagery.
Run with NumPy, SciPy, rasterio and Pillow: python survey.py geo-data.js WSF-tile.tif WORKDIR
Then pass WORKDIR/chart.json and the source geo-data.js to placements.py. WORKDIR/hydrology.png
is the 500 × 250 RGB control image used by plates.cjs (catchment, forest, open water).
"""
import argparse
import base64
import json
import math
from pathlib import Path

import numpy as np
import rasterio
from PIL import Image
from scipy.ndimage import gaussian_filter

ROOT = Path(__file__).resolve().parents[3]
SAMPLES = [(1380,1930),(2230,1655),(750,1080),(1500,1850),(1900,1930),(2070,1740),
           (2400,1500),(1040,1500),(1570,1650),(1340,2000),(2190,1660),(2490,1300),
           (880,1330),(2000,1810),(3100,1290),(1520,1910)]


def unpack_layer(encoded, shape):
    data=iter(base64.b64decode(encoded))
    def numbers():
        shift=value=0
        for byte in data:
            value |= (byte & 127) << shift
            if byte & 128:
                shift += 7
            else:
                yield value
                shift=value=0
        if shift:
            raise ValueError('Incomplete variable-length integer in survey grid')
    stream=iter(numbers())
    result=[]
    for value in stream:
        result.extend([value]*next(stream))
    return np.array(result,dtype=np.uint8).reshape(shape)


def cells_at_ten_metres(values):
    return np.asarray(Image.fromarray(values).resize((500,250),Image.Resampling.NEAREST))


def historic_footprint(tile, frame):
    # Inverse of the local metric projection of the source survey.
    lon0,lat0=frame['lon0'],frame['lat0']
    a=math.radians(lat0)
    east=111412.84*math.cos(a)-93.5*math.cos(3*a)
    north=111132.92-559.82*math.cos(2*a)+1.175*math.cos(4*a)
    y,x=np.indices((250,500))
    lon=lon0+((x+.5)*10-2500)/east
    lat=lat0+(1250-(y+.5)*10)/north
    with rasterio.open(tile) as ds:
        rows,cols=rasterio.transform.rowcol(ds.transform,lon.ravel(),lat.ravel())
        row,col=rows.min(),cols.min()
        contiguous=ds.read(1,window=((row,rows.max()+1),(col,cols.max()+1)))
        years=contiguous[rows-row,cols-col].reshape((250,500))
    return (years>=1985)&(years<=2014)


def reviewed_groups(geo, historical):
    c=geo['io']['cell']
    shape=(2500//c,5000//c)
    years=geo['io']['rle']
    early,middle,recent,late=(cells_at_ten_metres(unpack_layer(years[i],shape))==7 for i in (0,3,-2,-1))
    candidates=[[],[],[]]
    for house in geo['houses']:
        xx,yy=min(499,int(house[0]/10)),min(249,int(house[1]/10))
        if not (recent[yy,xx] and late[yy,xx]):
            continue
        cohort=0 if historical[yy,xx] and early[yy,xx] else 1 if early[yy,xx] and middle[yy,xx] else 2
        candidates[cohort].append([round(float(v),2) for v in house[:6]])
    # Space printed house symbols apart in the same sequence as the reviewed proof.
    used=[]
    groups=[[],[],[]]
    for i,pool in enumerate(candidates):
        np.random.default_rng(135+i).shuffle(pool)
        for point in pool:
            if all(math.dist(point[:2],prior[:2])>=53 for prior in used):
                used.append(point)
                groups[i].append(point)
    counts={'WSF2014':int(historical.sum()),'IO2017':int(early.sum()),'IO2025':int(late.sum())}
    return groups,{'region':'5 × 2.5 km','sources':counts,'candidates':list(map(len,candidates)),'used':list(map(len,groups))}


def site_locations(geo):
    sites=geo['sites']
    result={target:sites[source] for target,source in [('market','market'),('library','library'),
            ('nature','school'),('lake','dam'),('visitor','visitor'),('hall','hall')]}
    # Only this old factory/school lacks a verified geodetic control point.
    scene={s['id']:s['origin'] for s in json.loads((ROOT/'game/data/old_sites.json').read_text())['sites']}
    references=['market','library','nature']
    transform=np.linalg.solve([[scene[i][0],scene[i][2],1] for i in references],[result[i] for i in references])
    result['school']=(np.array([scene['school'][0],scene['school'][2],1])@transform).round(1).tolist()
    return result


def on_road(point, roads):
    closest=None
    for road in roads:
        if road['r']>5:
            continue
        for a,b in zip(road['p'],road['p'][1:]):
            direction=[b[k]-a[k] for k in range(2)]
            denominator=sum(v*v for v in direction)
            fraction=max(0,min(1,sum((point[k]-a[k])*direction[k] for k in range(2))/(denominator or 1)))
            at=[a[k]+direction[k]*fraction for k in range(2)]
            distance=math.dist(point,at)
            if closest is None or distance<closest[0]:
                closest=(distance,at)
    return [round(v,2) for v in closest[1]]


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('geo',type=Path)
    p.add_argument('wsf',type=Path)
    p.add_argument('output',type=Path)
    args=p.parse_args()
    geo=json.loads(args.geo.read_text().split('window.QingshanGeo = ',1)[1].split(';',1)[0])
    args.output.mkdir(parents=True,exist_ok=True)
    historical=historic_footprint(args.wsf,geo['frame'])
    groups,stats=reviewed_groups(geo,historical)
    land=cells_at_ten_metres(unpack_layer(geo['cover'],(500,1000)))
    catch=unpack_layer(geo['catchment']['rle'],(250,500))
    mask=np.stack((gaussian_filter(catch.astype(float),3.6)*255,
                   gaussian_filter((land==0).astype(float),2.2)*255,(land==3)*255),axis=-1)
    Image.fromarray(mask.astype('uint8')).save(args.output/'hydrology.png')
    chart={'groups':groups,'sites':site_locations(geo),
           'waters':[w for w in geo['waters'] if min(p[1] for p in w['p'])>=0],
           'routes':geo['routes'],'names':geo['labels'],'walkers':[on_road(p,geo['roads']) for p in SAMPLES],'stats':stats}
    (args.output/'chart.json').write_text(json.dumps(chart,ensure_ascii=False))


if __name__=='__main__':
    main()
