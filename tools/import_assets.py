#!/usr/bin/env python3
"""Inspect original ZIP, generate deterministic runtime catalog, thumbnails, and atlas mappings.
Requires Pillow. Never modifies original images; extracts only expected PNG files.
"""
import argparse, hashlib, io, json, math, zipfile
from pathlib import Path, PurePosixPath
from collections import Counter
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
PACK = 'Wheels_in_pixels'
FAMILIES = {
 'super': 'Formula_Grand_Prix Italian_Supercar_87 Stuttgart_91 Hyper_Electric_Future Retro_Wedge_70s Open_Wheel_Roadster',
 'rally': 'Group_B_Legend Hachiroku_Drifter Compact_Rally_Hatch Tiny_British_Hot_Hatch Midnight_Godzilla',
 'muscle': 'High_Wing_Muscle Pony_Fastback_70s Classic_Mako_Vette Classic_Bug',
 'offroad': 'Modern_Monster_Pickup Heavy_Tactical_SUV Military_Luxury_4x4 Polygon_Truck',
 'bike': 'Bologna_Superbike Dirt_Mud_Bike Iron_Chopper Classic_Italian_Scooter',
 'novelty': 'Grand_Royalty_Limo Vintage_Fins_Limousine TukTuk_Utility_3W'}
# mass kg, maximum m/s, engine acceleration m/s², brake m/s², dry mu, front mass fraction, drive front fraction,
# max steering degrees, downforce coefficient, price, provisional rating. Authored game balance, not manufacturer specifications.
SPECS = {
 'Formula_Grand_Prix':(720,69,15,15,1.42,.45,0,26,.0018,85000,910),
 'Italian_Supercar_87':(1280,58,10,11,1.19,.44,0,31,.0005,51000,770),
 'Stuttgart_91':(1370,54,9.5,10.5,1.17,.42,0,32,.0003,42000,730),
 'Hyper_Electric_Future':(2050,72,14,13,1.28,.49,.50,29,.0008,99000,950),
 'Retro_Wedge_70s':(1250,47,7.2,8.8,1.02,.43,0,33,.0001,26000,620),
 'Open_Wheel_Roadster':(820,48,9,10,1.21,.49,0,35,.0003,29000,680),
 'Group_B_Legend':(1050,49,10,10,1.12,.53,.50,34,.0002,34000,720),
 'Hachiroku_Drifter':(980,39,6.3,8.1,1.00,.53,0,39,0,12000,515),
 'Compact_Rally_Hatch':(930,31,5,7.2,.96,.60,.70,37,0,6500,405),
 'Tiny_British_Hot_Hatch':(760,29,4.7,7,.99,.63,1,40,0,5700,390),
 'Midnight_Godzilla':(1530,57,10,11,1.17,.55,.40,32,.0003,55000,800),
 'High_Wing_Muscle':(1620,51,8.4,8.4,.98,.56,0,31,.0002,31000,650),
 'Pony_Fastback_70s':(1480,43,7.4,8,.96,.57,0,33,0,21000,570),
 'Classic_Mako_Vette':(1520,49,8,8.7,1.02,.51,0,33,0,29000,635),
 'Classic_Bug':(810,27,4.2,6.7,.91,.40,0,38,0,4500,355),
 'Modern_Monster_Pickup':(2450,36,6,7.8,.98,.54,.50,33,0,26000,540),
 'Heavy_Tactical_SUV':(2900,32,4.8,6.8,.93,.57,.50,30,0,22000,475),
 'Military_Luxury_4x4':(2200,35,5.6,7.6,.98,.56,.50,34,0,24000,520),
 'Polygon_Truck':(1900,38,6.1,7.8,.97,.55,.50,32,0,25000,550),
 'Bologna_Superbike':(225,59,12,11,1.14,.49,0,28,.0001,25000,780),
 'Dirt_Mud_Bike':(135,35,7.5,8,1.04,.47,0,39,0,9000,490),
 'Iron_Chopper':(330,35,5.4,7,.90,.44,0,26,0,10000,455),
 'Classic_Italian_Scooter':(125,23,3.5,6,.91,.51,0,40,0,3200,310),
 'Grand_Royalty_Limo':(2750,31,4,6.6,.88,.52,0,25,0,18000,440),
 'Vintage_Fins_Limousine':(2300,35,5,6.8,.89,.54,0,28,0,19000,485),
 'TukTuk_Utility_3W':(460,19,3.1,5.8,.83,.44,0,42,0,2800,260),
}
FAMILY = {v:k for k, ids in FAMILIES.items() for v in ids.split()}
# Screen radians: +X right, +Y down. Decreasing heading as frame index increases.
# Default sheets inspected at cardinal views; compact starts right. All editable in overrides.
ZERO_DEG = {'Compact_Rally_Hatch':0}
# N,E,S,W,NE,SE,SW,NW bit masks. Measured on race_track_1 16px cells, including corner variants.
ROAD_MASKS = [
 [4,6,14,12,143,46,78,31,38,111,110,76],
 [5,7,15,13,39,127,239,77,55,95,None,207],
 [1,3,11,9,23,191,223,141,63,255,175,205],
 [0,2,10,8,79,27,139,47,19,155,159,137]]

def dump(path, data):
 path.parent.mkdir(parents=True, exist_ok=True)
 path.write_text(json.dumps(data, indent=2, sort_keys=True)+'\n',encoding='utf-8')

def direction_index(heading, zero_deg, step_sign):
 relative = (heading - zero_deg + 180.0) % 360.0 - 180.0
 position = relative / (step_sign * 22.5)
 # Godot rounds exact half-frame headings away from zero.
 return (math.floor(position + 0.5) if position >= 0 else math.ceil(position - 0.5)) % 16

def inspect_pack(zip_path, root=ROOT, extract=True):
 catalog={'schema':1,'pixels_per_meter':5.0,'vehicles':{},'textures':{},'road_masks':{},'tile_size':16}
 out=root/'assets'/PACK
 overrides_path=root/'data'/'asset_overrides.json'
 overrides=json.loads(overrides_path.read_text()) if overrides_path.exists() else {}
 with zipfile.ZipFile(zip_path) as z:
  if z.testzip() is not None: raise ValueError('ZIP CRC failure')
  entries=[i for i in z.infolist() if not i.is_dir()]
  if len(entries)>2000 or sum(i.file_size for i in entries)>100_000_000: raise ValueError('Archive limit exceeded')
  seen=set()
  for entry in sorted(entries,key=lambda e:e.filename):
   name=entry.filename; p=PurePosixPath(name)
   if p.is_absolute() or '..' in p.parts or '\\' in name or p.parts[0]!=PACK or name in seen: raise ValueError(f'Unsafe or duplicate path: {name}')
   seen.add(name)
   if p.suffix.lower()!='.png': continue
   raw=z.read(entry); im=Image.open(io.BytesIO(raw)).convert('RGBA'); w,h=im.size
   if w*h>2_000_000: raise ValueError(f'Oversize texture {name}')
   rel='/'.join(p.parts[1:]); path='res://assets/'+name
   catalog['textures'][rel]={'path':path,'size':[w,h],'sha256':hashlib.sha256(raw).hexdigest()}
   if extract:
    dst=out.joinpath(*p.parts[1:]); dst.parent.mkdir(parents=True,exist_ok=True)
    if dst.exists() and dst.read_bytes()!=raw: raise ValueError(f'Refusing to overwrite changed asset: {dst}')
    dst.write_bytes(raw)
   if p.parts[1] not in ('Cars','Bikes'): continue
   vid=p.parts[2]
   if vid not in SPECS: raise ValueError(f'Unknown vehicle {vid}')
   if (w,h) not in ((736,54),(736,55),(512,32)): raise ValueError(f'Unexpected sheet {name}: {w}x{h}')
   fw=w//16; zero=float(overrides.get(vid,{}).get('zero_deg',ZERO_DEG.get(vid,90)))
   step=int(overrides.get(vid,{}).get('step_sign',-1)); assert step in (-1,1)
   bbs=[]
   for i in range(16):
    bb=im.crop((i*fw,0,(i+1)*fw,h)).getchannel('A').getbbox()
    if not bb: raise ValueError(f'Blank frame {name}:{i}')
    bbs.append(list(bb))
   # Find horizontal cardinal, get approximate silhouette from that pose. Shadow/perspective may inflate bbox.
   right_idx=direction_index(0,zero,step); bb=bbs[right_idx]
   length=max(8,bb[2]-bb[0]); width=max(4,bb[3]-bb[1]); mass,top,acc,brake,mu,front,drive,steer,down,price,rating=SPECS[vid]
   v=catalog['vehicles'].setdefault(vid,{'id':vid,'family':FAMILY[vid],'liveries':{},'stats':{'mass':mass,'top':top,'accel':acc,'brake':brake,'mu':mu,'front_weight':front,'front_drive':drive,'steer_deg':steer,'downforce':down,'price':price,'rating':rating,'electric':vid=='Hyper_Electric_Future','bike':FAMILY[vid]=='bike','loose_grip':1.25 if FAMILY[vid] in ('rally','offroad') or vid=='Dirt_Mud_Bike' else 1.0}})
   key='default' if p.stem==vid else p.stem.removeprefix(vid+'_')
   v['liveries'][key]={'path':path,'frame_size':[fw,h],'zero_deg':zero,'step_sign':step,'alpha_bounds':bbs,'right_frame':right_idx}
   if key=='default':
    v['size_px']=overrides.get(vid,{}).get('size_px',[round(length*.90,2),round(width*.75,2)])
    v['stats']['wheelbase']=round(max(1.0,length/5*.64),3)
    v['anchors']={'front_axle':[length*.32,0],'rear_axle':[-length*.32,0],'exhaust':[-length*.48,0],'headlights':[length*.45,0]}
    v['anchors'].update(overrides.get(vid,{}).get('anchors',{}))
    if overrides.get(vid,{}).get('anchors'):
     v['stats']['wheelbase']=round(max(1.0,(v['anchors']['front_axle'][0]-v['anchors']['rear_axle'][0])/5.0),3)
    if extract:
     thumb=root/'assets'/'generated'/(vid+'.png'); thumb.parent.mkdir(parents=True,exist_ok=True)
     im.crop((right_idx*fw,0,(right_idx+1)*fw,h)).save(thumb)
     v['thumbnail']='res://assets/generated/'+thumb.name
  catalog['readme']=z.read(PACK+'/README_Grid_Sizes.txt').decode('utf-8-sig').strip()
 if set(catalog['vehicles'])!=set(SPECS): raise ValueError('Roster differs from expected pack; update definitions explicitly')
 for v in catalog['vehicles'].values():
  if 'default' not in v['liveries']: raise ValueError('Missing default livery '+v['id'])
  # The body geometry is authored, not inferred independently per paint scheme.
 for y,row in enumerate(ROAD_MASKS):
  for x,mask in enumerate(row):
   if mask is not None: catalog['road_masks'][str(mask)]=[x,y]
 assert len(catalog['road_masks'])==47
 catalog['counts']={'vehicles':len(catalog['vehicles']),'liveries':sum(len(v['liveries']) for v in catalog['vehicles'].values()),'textures':len(catalog['textures'])}
 return catalog

def main():
 p=argparse.ArgumentParser();p.add_argument('zip',type=Path);p.add_argument('--root',type=Path,default=ROOT);p.add_argument('--audit-only',action='store_true');a=p.parse_args()
 c=inspect_pack(a.zip,a.root,not a.audit_only); dump(a.root/'data'/'asset_catalog.json',c); print(json.dumps(c['counts'],indent=2))
if __name__=='__main__':main()
