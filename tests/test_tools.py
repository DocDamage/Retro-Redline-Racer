import copy, hashlib, json, math, os, sys, tempfile, unittest, zipfile
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
from import_assets import ROOT,inspect_pack,ROAD_MASKS
from import_extra_vehicles import TOP_DOWN,build_vehicle
from track_author import build,reverse,validate,mask_at,MASK_TO_ATLAS,intersects
from build_tracks import SPECS
from PIL import Image

class TrackTests(unittest.TestCase):
 def test_all_47_masks(self):
  actual=set()
  directions=[(0,-1),(1,0),(0,1),(-1,0),(1,-1),(1,1),(-1,1),(-1,-1)]
  for m in range(256):
   actual.add(mask_at({(0,0)}|{p for i,p in enumerate(directions) if m&(1<<i)},0,0))
  self.assertEqual(actual,set(MASK_TO_ATLAS));self.assertEqual(len(actual),47)
 def test_stock_geometry(self):
  for spec in SPECS:
   with self.subTest(spec=spec['id']):
    t=build(spec);self.assertTrue(validate(t));self.assertEqual(t,build(spec))
    self.assertEqual(t['revision'], json.loads((ROOT/'data/tracks'/f"{t['id']}.json").read_text())['revision'])
    if spec['closed'] or spec.get('reverse_open',False):
     r=reverse(t);self.assertTrue(validate(r));self.assertNotEqual(r['revision'],t['revision']);self.assertAlmostEqual(r['length_px'],t['length_px']);self.assertEqual(r['points'][0],t['points'][0 if spec['closed'] else -1])
     self.assertEqual(r['revision'], json.loads((ROOT/'data/tracks'/f"{r['id']}.json").read_text())['revision'])
 def test_road_brush_roundtrip(self):
  track = build(dict(SPECS[0], road_edits=[[57, 10, True]]))
  self.assertTrue(any(row[:2] == [57, 10] for row in track['tiles']))
  self.assertEqual(track, build(track['author_spec']))
  with self.assertRaisesRegex(ValueError, 'Centerline'):
   build(dict(SPECS[0], road_edits=[[43, 15, False]]))
 def test_generated_files(self):
  registry=json.loads((ROOT/'data/track_registry.json').read_text());self.assertEqual(len(registry['tracks']),len(SPECS)+sum(s['closed'] or s.get('reverse_open',False) for s in SPECS)+1)
  self.assertEqual(len({s['id'] for s in SPECS} - {'braking_school', 'club_handling'}), 25)
  for r in registry['tracks']:
   t=json.loads((ROOT/'data/tracks'/f"{r['id']}.json").read_text());self.assertTrue(validate(t));self.assertEqual(r['revision'],t['revision'])
 def test_invalid_grid(self):
  t=build(SPECS[0]);t['grid'][1]=copy.deepcopy(t['grid'][0]);self.assertRaises(ValueError,validate,t)
 def test_course_weather_defaults(self):
  defaults = {'mode':'circuit', 'mood':'night', 'wetness':0.35, 'laps':3, 'weather_mode':'rain'}
  track = build(dict(SPECS[0], defaults=defaults))
  self.assertEqual(track['defaults'], defaults)
  self.assertEqual(reverse(track)['defaults'], defaults)
  with self.assertRaisesRegex(ValueError, 'Invalid course weather mode'):
   build(dict(SPECS[0], defaults=dict(defaults, weather_mode='snow')))
 def test_barriers_keep_driving_line_and_grid_clear(self):
  track = build(SPECS[0])
  with self.assertRaisesRegex(ValueError, 'driving line'):
   build(dict(SPECS[0], barriers=[[620, 240, 0]]))
  slot_x, slot_y = track['grid'][0]['p']
  with self.assertRaisesRegex(ValueError, 'starting slot'):
   build(dict(SPECS[0], barriers=[[slot_x, slot_y - 10, 0]]))
  self.assertTrue(validate(build(dict(SPECS[0], barriers=[[1050, 185, 0]]))))
 def test_invalid_mask(self):
  t=build(SPECS[0]);t['tiles'][0][2:]=[10,1];self.assertRaises(ValueError,validate,t)
 def test_bad_spec(self):
  for key,value in [('id','../bad'),('road_width',0),('points',[[200,200],[200,200]])]:
   s=dict(SPECS[0]);s[key]=value;self.assertRaises(ValueError,build,s)
 def test_intersections(self):self.assertTrue(intersects([0,0],[10,10],[0,10],[10,0]));self.assertFalse(intersects([0,0],[10,0],[0,10],[10,10]))
 def test_drag_distance(self):self.assertAlmostEqual(build(next(spec for spec in SPECS if spec['id']=='quarter_mile'))['length_px']/5,402.336,places=3)
 def test_geometry_reference(self):
  t=build(SPECS[0]);self.assertEqual(len(t['grid']),8);self.assertTrue(all(g['width']>0 for g in t['gates']))

class AssetTests(unittest.TestCase):
 def setUp(self):
  self.zip=os.getenv('RR_ASSET_ZIP')
  if not self.zip:self.skipTest('Set RR_ASSET_ZIP to the authorized Wheels in Pixels ZIP.')
 def test_asset_catalog(self):
  with tempfile.TemporaryDirectory() as d:
   p=Path(d);catalog=inspect_pack(self.zip,p,True);self.assertEqual(catalog['counts'],{'vehicles':26,'liveries':195,'textures':224});self.assertEqual(len(catalog['vehicles']['Hyper_Electric_Future']['liveries']),1)
   self.assertEqual(catalog['vehicles']['Compact_Rally_Hatch']['liveries']['default']['zero_deg'],0)
   hist={}
   for v in catalog['vehicles'].values():
    for l in v['liveries'].values():
     k=tuple(l['frame_size']);hist[k]=hist.get(k,0)+1;self.assertEqual(len(l['alpha_bounds']),16)
     dest=p/l['path'].removeprefix('res://');self.assertTrue(dest.is_file())
    self.assertTrue((p/v['thumbnail'].removeprefix('res://')).exists())
   self.assertEqual(hist,{(46,54):173,(46,55):14,(32,32):8})
   for path,t in catalog['textures'].items():self.assertEqual(hashlib.sha256((p/t['path'].removeprefix('res://')).read_bytes()).hexdigest(),t['sha256'])
   # Confirm 47 non-empty road tiles and the known empty tile for 10 supplied atlases.
   for n in ['race_track_1','race_track_2','race_track_3','grass','grass2','grass3','dirt_1','dirt_2','sand','sand_clean']:
    im=Image.open(p/'assets/Wheels_in_pixels/Tilesets'/f'{n}.png').convert('RGBA')
    for x,y in MASK_TO_ATLAS.values():self.assertIsNotNone(im.crop((16*x,16*y,16*x+16,16*y+16)).getchannel('A').getbbox(),(n,x,y))
 def test_safe_zip(self):
  with tempfile.TemporaryDirectory() as d:
   p=Path(d)/'unsafe.zip'
   with zipfile.ZipFile(p,'w') as z:z.writestr('Wheels_in_pixels/../escape.png',b'bad')
   self.assertRaises(ValueError,inspect_pack,p,Path(d),True)

class ExpandedAssetTests(unittest.TestCase):
 def test_review_override_updates_manifest_and_thumbnail(self):
  with tempfile.TemporaryDirectory() as folder:
   root = Path(folder)
   catalog = {"vehicles": {}, "textures": {}}
   art = Image.new("RGBA", (12, 28), "#ca351f")
   art.putpixel((5, 0), (255, 255, 255, 255))
   override = {"zero_deg": 11.25, "step_sign": -1, "size_px": [20, 9],
               "anchors": {"front_axle": [7, 1], "rear_axle": [-8, 0]}}
   build_vehicle(catalog, root, art, "TopDown_001", TOP_DOWN, "Car (1).png", "rally", override)
   vehicle = catalog["vehicles"]["TopDown_001"]
   livery = vehicle["liveries"]["default"]
   self.assertEqual(livery["right_frame"], 1)
   self.assertEqual(vehicle["size_px"], [20, 9])
   self.assertEqual(vehicle["anchors"]["front_axle"], [7, 1])
   self.assertEqual(vehicle["stats"]["wheelbase"], 3.0)
   with Image.open(root / livery["path"].removeprefix("res://")) as atlas:
    with Image.open(root / vehicle["thumbnail"].removeprefix("res://")) as thumbnail:
     width, height = livery["frame_size"]
     self.assertEqual(atlas.crop((width,0,width*2,height)).tobytes(),thumbnail.tobytes())

if __name__=='__main__':unittest.main(verbosity=2)
