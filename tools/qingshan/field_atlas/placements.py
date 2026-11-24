"""Translate the reviewed settlement chart and the original OSM lanes into the runtime manifest.
Usage: python placements.py CHART.json geo-data.js
"""
import argparse
import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
NOTES = {
    'market': ('塔边旧菜场', '塔边菜市场', -52, 10, 78),
    'school': ('塔边小学旧厂院', '青山学堂', 8, 47, 84),
    'hall': ('村委旁旧文化礼堂', '新文化礼堂', -48, -20, 82),
    'library': ('东坞旧礼堂', '融设计图书馆', 12, 56, 76),
    'visitor': ('村口竹料场', '青山访客中心', -17, -42, 74),
    'nature': ('东坞小学', '青山自然学校', 68, -19, 75),
    'lake': ('龙坞旧库岸', '龙坞水库', -49, -29, 67),
}


def walking_lane(point, roads):
    # Start at the reviewed figure position. Follow the actual bends on the longer
    # side of its nearest road segment; no straight-line shortcuts between roads.
    best = None
    for road in roads:
        if road['r'] > 5:
            continue
        vertices = road['p']
        total = 0
        for i,(a,b) in enumerate(zip(vertices, vertices[1:])):
            length = math.dist(a,b)
            if length == 0:
                continue
            tangent = [(b[j]-a[j])/length for j in range(2)]
            distance = min(length,max(0,sum((point[j]-a[j])*tangent[j] for j in range(2))))
            near = [a[j]+distance*tangent[j] for j in range(2)]
            error = math.dist(near,point)
            if best is None or error < best[0]:
                best = (error,road,i,total+distance)
            total += length
    error,road,index,along = best
    if error > .015:
        raise ValueError(f'Walker is off its audited lane by {error:.3f} m: {point}')
    full = road['p']
    total = sum(map(math.dist,full,full[1:]))
    vertices = full[index+1:] if along <= total/2 else full[index::-1]
    route = [point]
    remaining = 112
    for vertex in vertices:
        previous = route[-1]
        leg = math.dist(previous,vertex)
        if leg < .05:
            continue
        if leg >= remaining:
            route.append([round(previous[i]+(vertex[i]-previous[i])*remaining/leg,2) for i in range(2)])
            break
        remaining -= leg
        route.append(vertex)
    assert len(route) >= 2
    return route,road['id']


def volume(chart, roads):
    sites = {k: dict(point=chart['sites'][k], offset=[dx,dy], width=width, old_name=old,
                     new_name=new, provisional=(k == 'school'))
             for k,(old,new,dx,dy,width) in NOTES.items()}
    houses = []
    for early,group in [(True,chart['groups'][0][::2]),(False,chart['groups'][2])]:
        for x,y,*_ in group:
            seed = math.floor(x*31+y*17+.5)
            kind = 2 if seed%5==0 else int(seed%3==0)
            houses.append({'point':[x,y], 'early':early, 'late_kind':kind, 'width':11+seed%5,
                           'late_width':11+seed%5+2*(kind==2), 'flip':bool(seed%2)})
    houses.sort(key=lambda h:h['point'][1])
    walkers = []
    for i,point in enumerate(chart['walkers']):
        path,road = walking_lane(point,roads)
        height = round(12+(i%3)*2.05,2)
        walkers.append({'point':point,'path':path,'road_id':road,'kind':i%6,'flip':i%3==0,
                        'width':height+7,'height':height})
    return {'sheet':[1586,992], 'plate':[54,154,1478,704], 'extent':[5000,2500],
            'center_wgs84':[119.8388,30.4816], 'reference_clarity':[20,65,80],
            'clear_mix':[0,round((.73-.012)/.988,8),1], 'sites':sites, 'houses':houses, 'walkers':walkers,
            'routes':[{'name':r['n'],'length_m':r['m'],'points':r['p']} for r in chart['routes']],
            'waters':[{'name':w['n'],'osm_id':w['id'],'points':w['p']} for w in chart['waters']],
            'localities':[{'name':n['n'],'type':n['k'],'point':[n['x'],n['y']]} for n in chart['names']],
            'survey':chart['stats'],
            'sources':[
                {'use':'早期聚落范围','credit':'DLR / WSF Evolution','licence':'CC BY 4.0',
                 'url':'https://catalogue.geoservice.dlr.de/web/datasets/wsf_evo'},
                {'use':'林地、水面和建成区候选点','credit':'ESA WorldCover 2020/2021, contains modified Copernicus Sentinel data',
                 'licence':'CC BY 4.0','url':'https://esa-worldcover.org/en/data-access'},
                {'use':'多期建成区核对','credit':'Impact Observatory, Microsoft, Esri · 10m Annual Land Use Land Cover',
                 'licence':'CC BY 4.0','url':'https://planetarycomputer.microsoft.com/dataset/group/io-land-cover'},
                {'use':'村道、行人路径、水库及溪流','credit':'© OpenStreetMap contributors','licence':'ODbL 1.0',
                 'url':'https://www.openstreetmap.org/copyright'},
                {'use':'游线、水墨山谷位置参考','credit':'USGS SRTM / Mapzen Terrain Tiles; 项目青山村旅游导览图',
                 'url':'https://registry.opendata.aws/terrain-tiles/'},
                {'use':'早晚期影像目视校对','credit':'Esri World Imagery Wayback',
                 'url':'https://livingatlas.arcgis.com/wayback/'}]}



if __name__ == '__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('chart',type=Path)
    parser.add_argument('geo',type=Path)
    args=parser.parse_args()
    chart=json.loads(args.chart.read_text())
    geo=json.loads(args.geo.read_text().split('window.QingshanGeo = ',1)[1].split(';',1)[0])
    data=volume(chart,geo['roads'])
    out=ROOT/'game/data/field_atlas.json'
    # Keep each site, track or surveyed parcel on its own line for review.
    encode=lambda x: json.dumps(x,ensure_ascii=False,separators=(',', ': '))
    entries=[]
    for key,value in data.items():
        if key=='sites':
            inner=',\n'.join('    '+encode(i)+': '+encode(v) for i,v in value.items())
            text='{\n'+inner+'\n  }'
        elif isinstance(value,list) and value and isinstance(value[0],dict):
            text='[\n'+',\n'.join('    '+encode(v) for v in value)+'\n  ]'
        else:
            text=encode(value)
        entries.append('  '+encode(key)+': '+text)
    out.write_text('{\n'+',\n'.join(entries)+'\n}\n')
