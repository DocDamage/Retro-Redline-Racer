from track_author import build,ROOT,dump
import hashlib,json
s=dict(id='vehicle_lab',name='Vehicle Laboratory',size=[160,82],closed=True,road_width=144,points=[[900,240],[2120,240],[2290,410],[2290,900],[2120,1070],[420,1070],[220,870],[220,440],[420,240]],surface='asphalt',ground='grass',modes=['circuit'])
t=build(s);t['props']=[]
# Rectangular dedicated test pads: actual atlas tile fill, explicit physics zones.
t['zones']=[{'name':'Skidpad','rect':[420,400,400,400],'surface':'asphalt','texture':'race_track_2'}, {'name':'Slalom','rect':[850,400,800,192],'surface':'asphalt','texture':'race_track_2'}, {'name':'Dirt','rect':[850,650,240,260],'surface':'dirt','texture':'dirt_1'}, {'name':'Sand','rect':[1100,650,240,260],'surface':'sand','texture':'sand'}, {'name':'Grass','rect':[1350,650,240,260],'surface':'grass','texture':'grass3'}]
t['stations']=[{'name':'Acceleration straight','p':[420,240],'heading':0.0},{'name':'Braking straight','p':[1700,240],'heading':0.0},{'name':'Skidpad','p':[620,580],'heading':0.0},{'name':'Slalom','p':[900,500],'heading':0.0},{'name':'Dirt','p':[900,750],'heading':0.0},{'name':'Sand','p':[1150,750],'heading':0.0},{'name':'Grass','p':[1400,750],'heading':0.0}]
for x in range(960,1570,96):t['props'].append({'kind':'tire','p':[x,475 if x%192==0 else 525]})
t.pop('revision',None);t['revision']=hashlib.sha256(json.dumps(t,sort_keys=True,separators=(',',':')).encode()).hexdigest()[:16]
dump(ROOT/'data'/'tracks'/'vehicle_lab.json',t)
