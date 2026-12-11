#!/usr/bin/env python3
"""Deterministic authoring: editable centerline -> 16px surface mask, terrain atlas, grid, gates and barriers."""
import argparse, json, math, hashlib, random, re
from collections import deque
from pathlib import Path
from import_assets import ROOT, dump, ROAD_MASKS
TILE=16
MASK_TO_ATLAS={m:[x,y] for y,row in enumerate(ROAD_MASKS) for x,m in enumerate(row) if m is not None}
DIRS=[(0,-1),(1,0),(0,1),(-1,0)]; DIAGS=[(1,-1),(1,1),(-1,1),(-1,-1)]
SURFACES=('asphalt','dirt','sand','grass','snow','ice')
ATLASES=('race_track_1','race_track_2','race_track_3','grass','grass2','grass3','dirt_1','dirt_2','sand','sand_clean','snow','ice','snow_road','winter_road')
ROAD_TEXTURES={'asphalt':'race_track_1','dirt':'race_track_3','sand':'sand_clean','grass':'grass','snow':'snow_road','ice':'ice'}
GROUND_TEXTURES={'asphalt':'race_track_2','dirt':'dirt_1','sand':'sand','grass':'grass','snow':'snow','ice':'ice'}

def mask_at(cells,x,y):
 e=[(x+dx,y+dy) in cells for dx,dy in DIRS]; m=sum(1<<i for i,b in enumerate(e) if b)
 for i,(dx,dy) in enumerate(DIAGS):
  if e[i] and e[(i+1)%4] and (x+dx,y+dy) in cells:m|=1<<(4+i)
 return m

def length(a,b):return math.dist(a,b)
def segments(points,closed):return list(zip(points,points[1:]+(points[:1] if closed else [])))
def distance(p,a,b):
 dx=b[0]-a[0];dy=b[1]-a[1];t=max(0,min(1,((p[0]-a[0])*dx+(p[1]-a[1])*dy)/(dx*dx+dy*dy)))
 return math.hypot(p[0]-a[0]-dx*t,p[1]-a[1]-dy*t)
def at_distance(segs,s):
 for a,b in segs:
  l=length(a,b)
  if s<=l:
   t=max(0,min(1,s/l));return [a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t],math.atan2(b[1]-a[1],b[0]-a[0])
  s-=l
 a,b=segs[-1];return list(b),math.atan2(b[1]-a[1],b[0]-a[0])
# Pit lane, after real circuit practice: a lane beside the start/finish straight, behind a
# pit wall, with an entry ramp before the boxes and an exit ramp that blends back onto the
# track. It has a fast lane (track side) and a working lane (garage side) holding the service
# boxes. Built symmetric along the straight, so forward and reverse layouts share it.
PIT_LANE_WIDTH=56; PIT_GAP=32; PIT_RAMP=96; PIT_MARGIN=150
def unit(v):
 l=math.hypot(v[0],v[1]);return (v[0]/l,v[1]/l)
def pit_lane_geometry(spec,points,width):
 if not spec['closed'] or not spec.get('pit_lane',True):return None
 if not spec.get('pits'):
  # Closed asphalt circuits without authored pits get one on whichever side of the start
  # straight has room: the outside of the circuit first.
  if spec.get('surface','asphalt')!='asphalt' or spec.get('structures'):return None
  p0,nxt=points[0],points[1];d=unit((nxt[0]-p0[0],nxt[1]-p0[1]));n=(-d[1],d[0])
  cx=sum(p[0] for p in points)/len(points);cy=sum(p[1] for p in points)/len(points)
  outside=1 if (p0[0]-cx)*n[0]+(p0[1]-cy)*n[1]>0 else -1
  for sign in (outside,-outside):
   off=width/2+PIT_GAP+PIT_LANE_WIDTH*0.75
   mid=(p0[0]+n[0]*off*sign,p0[1]+n[1]*off*sign)
   trial=dict(spec,pits=[{'rect':[round(mid[0]-60),round(mid[1]-12),120,24]}])
   lane=pit_lane_geometry(trial,points,width)
   if lane and pit_lane_fits(lane,spec,points,width):
    lane['synth_pits']=trial['pits'];return lane
  return None
 p0,prev,nxt=points[0],points[-1],points[1]
 d=unit((nxt[0]-p0[0],nxt[1]-p0[1]));back=unit((p0[0]-prev[0],p0[1]-prev[1]))
 if d[0]*back[0]+d[1]*back[1]<0.999:return None
 # Canonical direction so the reverse course builds the same lane.
 a,b=(prev,nxt) if (prev[0],prev[1])<(nxt[0],nxt[1]) else (nxt,prev)
 d=unit((b[0]-a[0],b[1]-a[1]));total=length(a,b)
 r=spec['pits'][0]['rect'];pc=(r[0]+r[2]/2,r[1]+r[3]/2)
 n=(-d[1],d[0])
 if (pc[0]-a[0])*n[0]+(pc[1]-a[1])*n[1]<0:n=(-n[0],-n[1])
 lw=PIT_LANE_WIDTH;c=width/2+PIT_GAP+lw/2
 def at(u,off):return [round(a[0]+d[0]*u+n[0]*off,2),round(a[1]+d[1]*u+n[1]*off,2)]
 us,ue=PIT_MARGIN,total-PIT_MARGIN
 ua,ub=us+PIT_RAMP,ue-PIT_RAMP
 if ub-ua<lw*3:return None
 # Service boxes: the authored pit area's span along the straight, in the working lane.
 along=lambda p:(p[0]-a[0])*d[0]+(p[1]-a[1])*d[1]
 span=sorted(along(q) for q in [(r[0],r[1]),(r[0]+r[2],r[1]+r[3])])
 span=[max(ua+32,span[0]),min(ub-32,span[1])]
 if span[1]-span[0]<40:mid=(ua+ub)/2;span=[mid-60,mid+60]
 box_off=c+lw/4
 corners=[at(span[0],box_off-lw/4+2),at(span[1],box_off+lw/4-2)]
 xs=sorted(q[0] for q in corners);ys=sorted(q[1] for q in corners)
 rect=[round(xs[0]),round(ys[0]),max(8,round(xs[1]-xs[0])),max(8,round(ys[1]-ys[0]))]
 return {'start':at(us,width/2-lw/2),'entry':at(ua,c),'exit':at(ub,c),'end':at(ue,width/2-lw/2),
         'width':lw,'offset':c,'side':[round(n[0],6),round(n[1],6)],'heading':math.atan2(d[1],d[0]),
         'wall':[at(ua-4,width/2+PIT_GAP/2),at(ub+4,width/2+PIT_GAP/2)],'boxes':[round(span[0]-ua,2),round(span[1]-ua,2)],'rect':rect}

def pit_lane_fits(lane,spec,points,width):
 """The lane must stay on the map and clear of every other stretch of the course."""
 w,h=spec['size'];lw=lane['width']
 parts=[(lane['start'],lane['entry']),(lane['entry'],lane['exit']),(lane['exit'],lane['end'])]
 for q in [lane['entry'],lane['exit']]:
  for k in (-1,1):
   e=(q[0]+lane['side'][0]*k*(lw/2+24),q[1]+lane['side'][1]*k*(lw/2+24))
   if not (TILE<=e[0]<=w*TILE-TILE and TILE<=e[1]<=h*TILE-TILE):return False
 segs=segments(points,True)
 straight={0,len(segs)-1}
 for i,(a,b) in enumerate(segs):
  if i in straight:continue
  for p,q in parts[1:2]:
   steps=max(2,int(length(p,q)//16))
   for k in range(steps+1):
    t=k/steps;pt=(p[0]+(q[0]-p[0])*t,p[1]+(q[1]-p[1])*t)
    if distance(pt,a,b)<width/2+lw/2+40:return False
 return True

def build(spec):
 points=spec['points'];closed=bool(spec['closed']);width=float(spec['road_width']);w,h=spec['size'];seed=spec.get('seed',1)
 if not re.fullmatch(r'[A-Za-z0-9_-]{1,80}',spec['id']):raise ValueError('Invalid track ID')
 if not (8<=w<=256 and 8<=h<=256 and 48<=width<=240 and 2<=len(points)<=256 and (not closed or len(points)>=3)):raise ValueError('Invalid authoring dimensions')
 if any(len(p)!=2 or not all(math.isfinite(c) for c in p) or not(width/2+TILE<=p[0]<=w*TILE-width/2-TILE and width/2+TILE<=p[1]<=h*TILE-width/2-TILE) for p in points):raise ValueError('Centerline outside safe track bounds')
 segs=segments(points,closed)
 if any(length(a,b)<1 for a,b in segs):raise ValueError('Zero-length route segment')
 total=sum(length(a,b) for a,b in segs)
 road={(x,y) for y in range(h) for x in range(w) if min(distance(((x+.5)*TILE,(y+.5)*TILE),a,b) for a,b in segs)<=width/2}
 if not road:raise ValueError('Empty road')
 # Separate background and road. Surfaces match collision/handling, not the visual palette.
 surface=spec.get('surface','asphalt');ground=spec.get('ground','grass'); valid=set(SURFACES)
 if surface not in valid or ground not in valid:raise ValueError('Unknown surface')
 texture=spec.get('road_texture',ROAD_TEXTURES[surface]); ground_tex=spec.get('ground_texture',GROUND_TEXTURES[ground]); allowed=set(ATLASES)
 if texture not in allowed or ground_tex not in allowed:raise ValueError('Unknown atlas')
 gates=[]; gate_count=max(4,min(24,int(total/140))) if closed else max(2,min(24,int(total/140)+1))
 gate_settings = spec.get('manual_gates', [])
 manual_gates = bool(gate_settings)
 if not gate_settings:
  gate_settings = [{'fraction': i/(gate_count if closed else gate_count-1), 'width': width*.84} for i in range(gate_count)]
 if not isinstance(gate_settings, list) or not (4 if closed else 2) <= len(gate_settings) <= 24:
  raise ValueError('Invalid gate count')
 previous = -1.0
 for i, gate in enumerate(gate_settings):
  fraction, gate_width = gate['fraction'], gate['width']
  if not 0 <= fraction <= 1 or not 16 <= gate_width <= width:
   raise ValueError('Invalid gate position or width')
  s = total*fraction if manual_gates else total*i/(gate_count if closed else gate_count-1)
  if s < previous + 1.0:
   raise ValueError('Gate distances must increase along the route')
  p, heading = at_distance(segs, s)
  gates.append({'id':i,'p':p,'heading':heading,'width':gate_width,'distance':s})
  previous = s
 if gates[0]['distance'] != 0 or (closed and previous >= total-0.05) or (not closed and abs(previous-total) > 0.05):
  raise ValueError('Invalid start or finish gate')
 # Open course needs staging behind start along first segment, which remains road via explicit extension.
 grid=[];count=int(spec.get('grid_count',8));spacing=38;lane=20
 if not 1<=count<=16:raise ValueError('Grid count outside bounds')
 for i in range(count):
  back=32+(i//2)*spacing
  if closed:p,angle=at_distance(segs,total-back)
  else:
   p0,angle=at_distance(segs,0);p=[p0[0]-math.cos(angle)*back,p0[1]-math.sin(angle)*back]
  offset=(-1 if i%2==0 else 1)*lane
  p=[p[0]-math.sin(angle)*offset,p[1]+math.cos(angle)*offset];grid.append({'p':p,'heading':angle})
  if not closed:
   for yy in range(math.floor((p[1]-30)/TILE),math.ceil((p[1]+30)/TILE)):
    for xx in range(math.floor((p[0]-30)/TILE),math.ceil((p[0]+30)/TILE)):
     if 0<=xx<w and 0<=yy<h:road.add((xx,yy))
 # Include continuous open-course staging and a runoff beyond finish.
 if not closed:
  a=points[0];ang=gates[0]['heading'];b=[a[0]-math.cos(ang)*(50+count//2*spacing),a[1]-math.sin(ang)*(50+count//2*spacing)]
  end=points[-1];ea=gates[-1]['heading'];b2=[end[0]+math.cos(ea)*64,end[1]+math.sin(ea)*64]
  for y in range(h):
   for x in range(w):
    p=((x+.5)*TILE,(y+.5)*TILE)
    if min(distance(p,a,b),distance(p,end,b2))<=width/2:road.add((x,y))
 for key, slot in spec.get('manual_grid', {}).items():
  index = int(key)
  if not 0 <= index < count or not isinstance(slot, dict) or len(slot.get('p', [])) != 2 or not all(math.isfinite(v) for v in slot['p']) or not math.isfinite(slot.get('heading', math.nan)):
   raise ValueError('Invalid manual grid slot')
  grid[index] = slot
 pit_lane=pit_lane_geometry(spec,points,width)
 if pit_lane:
  lane_segs=[(pit_lane['start'],pit_lane['entry']),(pit_lane['entry'],pit_lane['exit']),(pit_lane['exit'],pit_lane['end'])]
  for y in range(h):
   for x in range(w):
    if min(distance(((x+.5)*TILE,(y+.5)*TILE),p,q) for p,q in lane_segs)<=pit_lane['width']/2:road.add((x,y))
 road_edits = spec.get('road_edits', [])
 if not isinstance(road_edits, list) or len(road_edits) > w*h:
  raise ValueError('Too many road edits')
 for edit in road_edits:
  if not isinstance(edit, list) or len(edit) != 3:
   raise ValueError('Invalid road brush entry')
  x, y, painted = edit
  if type(x) not in (int,float) or type(y) not in (int,float) or type(painted) is not bool or not (0 <= x < w and 0 <= y < h) or x != int(x) or y != int(y):
   raise ValueError('Invalid road brush cell')
  x, y = int(x), int(y)
  if painted:
   road.add((x, y))
  else:
   road.discard((x, y))
 tiles=[[x,y,*MASK_TO_ATLAS[mask_at(road,x,y)]] for x,y in sorted(road,key=lambda c:(c[1],c[0]))]
 # Edge barrier suggestions only; no blockage on road. Actual collision must be checked in engine.
 props=[];rng=random.Random(seed)
 if 'tires' in spec:
  for position in spec['tires']:
   props.append({'p':position,'kind':'tire'})
 else:
  for x,y in sorted(road):
   if (x,y-1) not in road and rng.random()<.18 and y>1:
    tire=[(x+.5)*TILE,(y-.5)*TILE]
    # The pit wall stands in the gap between the track and the pit lane; keep it clear.
    if pit_lane and (distance(tire,*pit_lane['wall'])<PIT_GAP or min(distance(tire,p,q) for p,q in lane_segs)<pit_lane['width']/2+40):continue
    props.append({'p':tire,'kind':'tire'})
 # Optional manual barrier brush and surface paint overrides from the studio.
 for b in spec.get('barriers',[]):
  if len(b) not in (3,4) or not all(math.isfinite(a) for a in b[:3]):raise ValueError('Invalid barrier')
  prop = {'kind':'barrier','p':b[:2],'heading':b[2]}
  if len(b) == 4:prop['variant'] = b[3]
  props.append(prop)
 paints=spec.get('paint_cells',[])
 if len(paints)>w*h or any(len(p)!=3 or not(0<=p[0]<w and 0<=p[1]<h) or p[2] not in valid for p in paints):raise ValueError('Invalid paint cell')
 track={'schema':1,'id':spec['id'],'name':spec['name'],'size':[w,h],'closed':closed,'width':width,'surface':surface,'ground':ground,'road_texture':texture,'ground_texture':ground_tex,'points':points,'length_px':total,'gates':gates,'grid':grid,'tiles':tiles,'props':props,'modes':spec.get('modes',['circuit','time_trial','drift','elimination'] if closed else ['rally','drag']),'author_spec':spec,'paint_cells':paints}
 pits=spec.get('pits') or (pit_lane.pop('synth_pits',None) if pit_lane else None)
 if pits:
  track['pits']=[dict(pit) for pit in pits]
  if pit_lane:
   # Service happens in the pit boxes, not on the racing surface.
   track['pits'][0]['rect']=pit_lane.pop('rect');track['pit_lane']=pit_lane
 if spec.get('zones'):track['zones']=spec['zones']
 if spec.get('hazards'):track['hazards']=spec['hazards']
 if spec.get('defaults'):track['defaults']=spec['defaults']
 if spec.get('structures'):track['structures']=spec['structures']
 validate(track);track['revision']=hashlib.sha256(json.dumps(track,sort_keys=True,separators=(',',':')).encode()).hexdigest()[:16];return track

def closest_middle(a,b,c,d):
 """Midpoint of the closest approach between two segments (the crossing point when they intersect)."""
 if intersects(a,b,c,d):
  den=(a[0]-b[0])*(c[1]-d[1])-(a[1]-b[1])*(c[0]-d[0])
  t=((a[0]-c[0])*(c[1]-d[1])-(a[1]-c[1])*(c[0]-d[0]))/den
  return [a[0]+t*(b[0]-a[0]),a[1]+t*(b[1]-a[1])]
 def project(p,u,v):
  dx,dy=v[0]-u[0],v[1]-u[1];t=max(0,min(1,((p[0]-u[0])*dx+(p[1]-u[1])*dy)/(dx*dx+dy*dy or 1)));return [u[0]+t*dx,u[1]+t*dy]
 options=[(p,project(p,u,v)) for p,u,v in ((a,c,d),(b,c,d),(c,a,b),(d,a,b))]
 p,q=min(options,key=lambda pair:length(pair[0],pair[1]))
 return [(p[0]+q[0])/2,(p[1]+q[1])/2]

def crossing_covered(t,a,b,c,d):
 """Allow a crossing only under a bridge carrying one section along its axis over the other."""
 m=closest_middle(a,b,c,d)
 for st in t.get('structures',[]):
  if st.get('kind')!='bridge':continue
  h=st['heading'];L=st.get('length',320);W=st.get('width',112);R=max(32,min(st.get('ramp',96),L*.4))
  dx,dy=m[0]-st['p'][0],m[1]-st['p'][1];lx=dx*math.cos(h)+dy*math.sin(h);ly=-dx*math.sin(h)+dy*math.cos(h)
  if abs(lx)>L/2-R or abs(ly)>W/2:continue
  def align(u,v):
   n=length(u,v) or 1;return abs(((v[0]-u[0])*math.cos(h)+(v[1]-u[1])*math.sin(h))/n)
  f,g=align(a,b),align(c,d)
  if (f>.94 and g<.5) or (g>.94 and f<.5):return True
 return False

def validate_structures(t):
 w,h=t['size'];items=t.get('structures',[])
 if not isinstance(items,list) or len(items)>24:raise ValueError('Too many structures')
 for st in items:
  if st.get('kind') not in ('bridge','ramp') or len(st.get('p',[]))!=2 or not(0<=st['p'][0]<w*TILE and 0<=st['p'][1]<h*TILE) or not -math.pi-.01<=st.get('heading',9)<=math.pi+.01:raise ValueError('Invalid structure')
  if st['kind']=='bridge' and not(160<=st.get('length',320)<=960 and 48<=st.get('width',112)<=200 and 32<=st.get('ramp',96)<=384):raise ValueError('Invalid bridge dimensions')
  if st['kind']=='ramp' and not(16<=st.get('length',40)<=96 and 24<=st.get('width',72)<=200 and .3<=st.get('lift',1)<=1.6):raise ValueError('Invalid ramp dimensions')

def intersects(a,b,c,d):
 def cross(p,q,r):return (q[0]-p[0])*(r[1]-p[1])-(q[1]-p[1])*(r[0]-p[0])
 return cross(a,b,c)*cross(a,b,d)<0 and cross(c,d,a)*cross(c,d,b)<0

def validate(t):
 w,h=t['size'];cells={(r[0],r[1]) for r in t['tiles']}
 if not cells or len(cells)!=len(t['tiles']) or any(not(0<=x<w and 0<=y<h) for x,y in cells):raise ValueError('Invalid cells')
 for x,y,ax,ay in t['tiles']:
  if [ax,ay]!=MASK_TO_ATLAS[mask_at(cells,x,y)]:raise ValueError('Invalid road atlas mapping')
 for paint in t.get('paint_cells',[]):
  if len(paint)!=3 or not(0<=paint[0]<w and 0<=paint[1]<h) or paint[2] not in SURFACES:raise ValueError('Invalid painted surface')
 for pit in t.get('pits',[]):
  a=pit['rect']
  if len(a)!=4 or min(a[2:])<=0 or not(0<=a[0]<a[0]+a[2]<=w*TILE and 0<=a[1]<a[1]+a[3]<=h*TILE):raise ValueError('Invalid pit bounds')
  if 'heading' in pit and not -math.pi <= pit['heading'] <= math.pi:raise ValueError('Invalid pit direction')
 for hazard in t.get('hazards', []):
  rect = hazard.get('rect', [])
  if hazard.get('kind') not in ('oil','puddle') or len(rect) != 4 or min(rect[2:]) <= 0 or not (0 <= rect[0] < rect[0]+rect[2] <= w*TILE and 0 <= rect[1] < rect[1]+rect[3] <= h*TILE):
   raise ValueError('Invalid hazard area')
  if any(rect[0] <= g['p'][0] < rect[0]+rect[2] and rect[1] <= g['p'][1] < rect[1]+rect[3] for g in t['grid']):
   raise ValueError('Hazard overlaps a starting slot')
 defaults = t.get('defaults', {})
 if defaults and (defaults.get('mode') not in t['modes'] or defaults.get('mood') not in ('day','sunset','night') or not 1 <= defaults.get('laps',0) <= 99 or not 0 <= defaults.get('wetness',-1) <= 1):
  raise ValueError('Invalid course defaults')
 if defaults.get('weather_mode', 'fixed') not in ('fixed', 'clear', 'rain', 'random'):
  raise ValueError('Invalid course weather mode')
 for zone in t.get('zones', []):
  rect = zone.get('rect', [])
  if len(rect) != 4 or min(rect[2:]) <= 0 or not (0 <= rect[0] < rect[0]+rect[2] <= w*TILE and 0 <= rect[1] < rect[1]+rect[3] <= h*TILE):
   raise ValueError('Invalid surface zone bounds')
  if zone.get('surface') not in SURFACES or zone.get('texture') not in ATLASES:
   raise ValueError('Invalid surface zone assets')
  if zone.get('shape','rect') not in ('rect','patch') or not isinstance(zone.get('road_only',False),bool):
   raise ValueError('Invalid surface zone shape')
 for p in t.get('props',[]):
  if p['kind'] not in ('tire','barrier') or not(0<=p['p'][0]<w*TILE and 0<=p['p'][1]<h*TILE):raise ValueError('Invalid prop')
  if p['kind'] == 'barrier' and p.get('variant','red') not in ('red','yellow','white','black','green'):raise ValueError('Invalid barrier variant')
 visited={next(iter(cells))};q=deque(visited)
 while q:
  x,y=q.popleft()
  for dx,dy in DIRS:
   n=(x+dx,y+dy)
   if n in cells and n not in visited:visited.add(n);q.append(n)
 if visited!=cells:raise ValueError('Disconnected road')
 def onroad(p):return (int(p[0]//TILE),int(p[1]//TILE)) in cells
 if any(not onroad(g['p']) for g in t['gates']+t['grid']):raise ValueError('Grid or gate off road')
 for i,g in enumerate(t['grid']):
  if any(length(g['p'],h2['p'])<28 for h2 in t['grid'][:i]):raise ValueError('Overlapping grid')
 for g in t['gates']:
  for sign in (-1,1):
   p=g['p'];a=g['heading'];d=g['width']*.5*sign
   if not onroad([p[0]-math.sin(a)*d,p[1]+math.cos(a)*d]):raise ValueError('Gate endpoint off road')
 validate_structures(t)
 if 'drag' in t['modes'] and (t['closed'] or len(t['points'])!=2):raise ValueError('Drag requires straight open course')
 if t['closed'] and any(m in t['modes'] for m in ('drag','rally')):raise ValueError('Open-mode mismatch')
 if not t['closed'] and any(m in t['modes'] for m in ('circuit','elimination')):raise ValueError('Closed-mode mismatch')
 # Near crossings and shortcuts need manual review; flag non-adjacent segments with close approaches.
 segs=segments(t['points'],t['closed'])
 for a, b in segs:
  samples = max(1, math.ceil(length(a, b)/(TILE*0.5)))
  for index in range(samples+1):
   fraction = index/samples
   if not onroad((a[0]+(b[0]-a[0])*fraction, a[1]+(b[1]-a[1])*fraction)):
    raise ValueError('Centerline leaves the paved route')
 # Keep a central driving lane and staging slots clear of hand-placed barriers.
 for prop in t.get('props', []):
  if prop['kind'] != 'barrier':
   continue
  position = prop['p']
  if min(distance(position, a, b) for a, b in segs) < 24:
   raise ValueError('Barrier blocks the driving line')
  if any(length(position, slot['p']) < 32 for slot in t['grid']):
   raise ValueError('Barrier blocks a starting slot')
 for i,(a,b) in enumerate(segs):
  for j,(c,d) in enumerate(segs):
   if j<=i+1 or (t['closed'] and i==0 and j==len(segs)-1):continue
   if (intersects(a,b,c,d) or min(distance(a,c,d),distance(b,c,d),distance(c,a,b),distance(d,a,b))<t['width']*.65) and not crossing_covered(t,a,b,c,d):raise ValueError('Potential route overlap/shortcut')
 return True

def reverse(t):
 s=dict(t['author_spec']);p=s['points'];s['points']=[p[0]]+list(reversed(p[1:])) if s['closed'] else list(reversed(p));s['id']+='_reverse';s['name']+=' Reverse'
 if s.get('manual_gates'):
  s['manual_gates'] = sorted(({'fraction': 0 if s['closed'] and g['fraction'] == 0 else 1-g['fraction'], 'width': g['width']} for g in s['manual_gates']), key=lambda gate: gate['fraction'])
 s.pop('manual_grid', None)
 if s.get('structures'):
  # Bridges are symmetric; a jump ramp must face the new direction of travel.
  s['structures'] = [dict(st,heading=math.remainder(st['heading']+math.pi,math.tau)) if st['kind']=='ramp' else st for st in s['structures']]
 if s.get('pits'):
  s['pits'] = [dict(pit,heading=math.remainder(pit['heading']+math.pi,math.tau)) if 'heading' in pit else pit for pit in s['pits']]
 return build(s)

def stats(t):return {'length_m':round(t['length_px']/5,1),'road_cells':len(t['tiles']),'gates':len(t['gates']),'grid_slots':len(t['grid']),'corners':len(t['points'])-(0 if t['closed'] else 2),'surface':t['surface']}

def main():
 p=argparse.ArgumentParser();p.add_argument('spec',type=Path);p.add_argument('output',type=Path);p.add_argument('--reverse',action='store_true');a=p.parse_args();t=build(json.loads(a.spec.read_text()));t=reverse(t) if a.reverse else t;dump(a.output,t);print(json.dumps(stats(t),indent=2))
if __name__=='__main__':main()
