#!/usr/bin/env python3
"""Internal authoring UI: edit real track specs, preview the actual atlas, validate and export.
Left click adds points; drag an existing point; right click deletes. Changes are undoable.
"""
import copy, json, tkinter as tk
from tkinter import ttk, filedialog, messagebox
from pathlib import Path
from PIL import Image, ImageTk, ImageDraw
from track_author import ROOT,build,reverse,stats,dump

class Studio:
 def __init__(self,root):
  self.root=root;root.title('Retro Redline | Track Studio');self.spec=json.loads((ROOT/'data/track_specs/redline_gp.json').read_text());self.history=[];self.redo=[];self.drag=None;self.reference=None;self.preview_photo=None;self.track=None;self.scale=.65
  toolbar=ttk.Frame(root);toolbar.pack(fill='x')
  for label,fn in [('Open',self.open),('Save spec',self.save_spec),('Build preview',self.generate),('Export track',self.export),('Reverse',self.reverse),('Undo',self.undo),('Redo',self.redo_action),('Reference',self.load_reference),('Clear reference',self.clear_reference)]:ttk.Button(toolbar,text=label,command=fn).pack(side='left')
  controls=ttk.Frame(root);controls.pack(fill='x')
  self.name=tk.StringVar();self.ident=tk.StringVar();self.width=tk.StringVar();self.surface=tk.StringVar();self.closed=tk.BooleanVar();self.status=tk.StringVar();self.tool=tk.StringVar(value="Route");self.paint=tk.StringVar(value="dirt");self.last_brush=None
  for label,var in [('ID',self.ident),('Name',self.name),('Width px',self.width)]:ttk.Label(controls,text=label).pack(side='left');ttk.Entry(controls,textvariable=var,width=17).pack(side='left')
  ttk.Combobox(controls,textvariable=self.surface,values=['asphalt','dirt','sand','grass'],state='readonly',width=9).pack(side='left');ttk.Checkbutton(controls,text='Closed',variable=self.closed).pack(side='left');ttk.Button(controls,text='Apply settings',command=self.apply).pack(side='left')
  brush=ttk.Frame(root);brush.pack(fill="x");ttk.Label(brush,text="Tool").pack(side="left");ttk.Combobox(brush,textvariable=self.tool,values=["Route","Surface brush","Barrier brush","Eraser"],state="readonly",width=15).pack(side="left");ttk.Combobox(brush,textvariable=self.paint,values=["asphalt","dirt","sand","grass"],state="readonly",width=12).pack(side="left")
  self.canvas=tk.Canvas(root,background='#20262b',width=1100,height=750);self.canvas.pack(fill='both',expand=True);ttk.Label(root,textvariable=self.status).pack(fill='x')
  self.canvas.bind('<Button-1>',self.press);self.canvas.bind('<B1-Motion>',self.motion);self.canvas.bind('<ButtonRelease-1>',self.release);self.canvas.bind('<Button-3>',self.delete);self.canvas.bind('<Configure>',lambda _:self.draw());self.sync();self.generate()
 def sync(self):
  self.name.set(self.spec['name']);self.ident.set(self.spec['id']);self.width.set(str(self.spec['road_width']));self.surface.set(self.spec['surface']);self.closed.set(self.spec['closed'])
 def remember(self):self.history.append(copy.deepcopy(self.spec));self.history=self.history[-50:];self.redo.clear()
 def undo(self):
  if self.history:self.redo.append(copy.deepcopy(self.spec));self.spec=self.history.pop();self.sync();self.generate()
 def redo_action(self):
  if self.redo:self.history.append(copy.deepcopy(self.spec));self.spec=self.redo.pop();self.sync();self.generate()
 def apply(self):
  try:
   w=float(self.width.get());self.remember();self.spec.update(id=self.ident.get(),name=self.name.get(),road_width=w,surface=self.surface.get(),closed=self.closed.get());self.spec.pop('road_texture',None);self.spec['modes']=['circuit','time_trial','drift','elimination'] if self.closed.get() else ['rally'];self.generate()
  except ValueError as e:self.status.set(str(e))
 def open(self):
  path=filedialog.askopenfilename(filetypes=[('JSON','*.json')]);
  if not path:return
  try:
   data=json.loads(Path(path).read_text());data=data.get('author_spec',data);build(data);self.remember();self.spec=data;self.sync();self.generate()
  except Exception as e:messagebox.showerror('Invalid spec',str(e))
 def save_spec(self):
  path=filedialog.asksaveasfilename(defaultextension='.json');
  if path:dump(Path(path),self.spec)
 def generate(self):
  try:self.track=build(self.spec);self.status.set(str(stats(self.track)))
  except (KeyError,ValueError,TypeError) as e:self.track=None;self.status.set('Draft: '+str(e))
  self.draw()
 def export(self):
  try:
   track = build(self.spec)
   if track['id'] != track['id'].lower():
    raise ValueError('Use a lowercase track ID for in-game import.')
   filename = filedialog.asksaveasfilename(initialfile=f"{track['id']}.json", defaultextension='.json', filetypes=[('Course JSON', '*.json')])
   if not filename:
    return
   dest = Path(filename).resolve()
   if (ROOT / 'data/tracks').resolve() in dest.parents:
    raise ValueError('Choose a folder outside the shipped track directory.')
   dump(dest, track)
   self.status.set('Exported ' + str(dest) + '. Use Import custom course in the game.')
  except Exception as e:messagebox.showerror('Track invalid',str(e))
 def reverse(self):
  try:r=reverse(build(self.spec));self.remember();self.spec=r['author_spec'];self.sync();self.generate()
  except Exception as e:messagebox.showerror('Cannot reverse',str(e))
 def load_reference(self):
  p=filedialog.askopenfilename(filetypes=[('Image','*.png *.jpg *.jpeg *.webp')]);
  if not p:return
  try:
   with Image.open(p) as im:
    if im.width*im.height>16_000_000:raise ValueError('Reference too large')
    self.reference=im.convert('RGBA')
   self.draw()
  except Exception as e:messagebox.showerror('Reference',str(e))
 def clear_reference(self):self.reference=None;self.draw()
 def draw(self):
  self.canvas.delete('all');w,h=self.spec['size'];self.scale=min(max(1,self.canvas.winfo_width())/(w*16),max(1,self.canvas.winfo_height())/(h*16),1.0)
  W,H=int(w*16*self.scale),int(h*16*self.scale)
  if W<1 or H<1:return
  if self.track:
   try:
    texdir=ROOT/'assets/Wheels_in_pixels/Tilesets';g=Image.open(texdir/(self.track['ground_texture']+'.png')).convert('RGBA');r=Image.open(texdir/(self.track['road_texture']+'.png')).convert('RGBA');full=Image.new('RGBA',(w*16,h*16));tile=g.crop((144,32,160,48))
    for y in range(h):
     for x in range(w):full.paste(tile,(x*16,y*16))
    for x,y,ax,ay in self.track['tiles']:
     im=r.crop((ax*16,ay*16,ax*16+16,ay*16+16));full.alpha_composite(im,(x*16,y*16))
    for zone in self.track.get('zones', []):
     import math
     x, y, width, height = zone['rect']
     with Image.open(texdir / (zone['texture'] + '.png')) as image:
      tile = image.convert('RGBA').crop((144, 32, 160, 48))
     for row in range(math.floor(y / 16), math.ceil((y + height) / 16)):
      for column in range(math.floor(x / 16), math.ceil((x + width) / 16)):
       full.alpha_composite(tile, (column * 16, row * 16))
    painted_tiles = {}
    paint_atlases = {'asphalt': 'race_track_2', 'dirt': 'dirt_1', 'sand': 'sand', 'grass': 'grass'}
    for x, y, surface in self.track.get('paint_cells', []):
     if surface not in painted_tiles:
      with Image.open(texdir / (paint_atlases[surface] + '.png')) as image:
       painted_tiles[surface] = image.convert('RGBA').crop((144, 32, 160, 48))
     full.alpha_composite(painted_tiles[surface], (x * 16, y * 16))
    if self.reference:
     ref=self.reference.resize(full.size,Image.Resampling.NEAREST);ref.putalpha(ref.getchannel('A').point(lambda a:int(a*.4)));full.alpha_composite(ref)
    self.preview_photo=ImageTk.PhotoImage(full.resize((W,H),Image.Resampling.NEAREST));self.canvas.create_image(0,0,anchor='nw',image=self.preview_photo)
   except OSError:self.status.set('Import assets for actual atlas preview; geometry still editable.')
   for gate in self.track['gates']:
    import math
    x,y=gate['p'];a=gate['heading'];d=gate['width']/2;self.canvas.create_line((x-math.sin(a)*d)*self.scale,(y+math.cos(a)*d)*self.scale,(x+math.sin(a)*d)*self.scale,(y-math.cos(a)*d)*self.scale,fill='#ffda67',width=2)
   for slot in self.track['grid']:
    x,y=[a*self.scale for a in slot['p']];self.canvas.create_rectangle(x-3,y-3,x+3,y+3,outline='#7dffab')
   for x,y,surface in self.track.get('paint_cells',[]):
    self.canvas.create_rectangle(x*16*self.scale,y*16*self.scale,(x+1)*16*self.scale,(y+1)*16*self.scale,outline={'asphalt':'#777777','dirt':'#c47e54','sand':'#e1b252','grass':'#43ad65'}[surface])
   for prop in self.track['props']:
    x,y=[a*self.scale for a in prop['p']];self.canvas.create_oval(x-2,y-2,x+2,y+2,fill='#28212a')
  pts=self.spec['points'];line=pts+[pts[0]] if self.spec['closed'] else pts
  if len(line)>1:self.canvas.create_line(*[a*self.scale for p in line for a in p],fill='#5ce9ff',width=2)
  for i,p in enumerate(pts):
   x,y=[a*self.scale for a in p];self.canvas.create_oval(x-5,y-5,x+5,y+5,fill='#ff9659' if i==0 else '#5ce9ff');self.canvas.create_text(x+8,y-8,text=str(i),fill='white')
 def nearest(self,x,y):
  return next((i for i,p in enumerate(self.spec['points']) if (p[0]*self.scale-x)**2+(p[1]*self.scale-y)**2<100),None)
 def press(self,e):
  self.remember();self.last_brush=None
  if self.tool.get()!="Route":self.brush(e);return
  self.drag=self.nearest(e.x,e.y)
  if self.drag is None:self.spec['points'].append([round(e.x/self.scale),round(e.y/self.scale)]);self.drag=len(self.spec['points'])-1
 def motion(self,e):
  if self.tool.get()!="Route":self.brush(e);return
  if self.drag is not None:self.spec['points'][self.drag]=[round(e.x/self.scale),round(e.y/self.scale)];self.track=None;self.draw()
 def release(self,e):self.drag=None;self.last_brush=None;self.generate()
 def brush(self,e):
  import math
  x,y=int(e.x/self.scale//16),int(e.y/self.scale//16);w,h=self.spec["size"]
  if not(0<=x<w and 0<=y<h):return
  current=(x,y);prev=self.last_brush or current;dx=x-prev[0];dy=y-prev[1];n=max(1,abs(dx),abs(dy));angle=math.atan2(dy,dx) if dx or dy else 0.0
  paints={(p[0],p[1]):p[2] for p in self.spec.get("paint_cells",[])};barriers={(int(p[0]//16),int(p[1]//16)):p for p in self.spec.get("barriers",[])}
  for i in range(n+1):
   q=(round(prev[0]+dx*i/n),round(prev[1]+dy*i/n))
   if self.tool.get()=="Surface brush":paints[q]=self.paint.get()
   elif self.tool.get()=="Barrier brush":barriers[q]=[q[0]*16+8,q[1]*16+8,angle]
   else:paints.pop(q,None);barriers.pop(q,None)
  self.spec["paint_cells"]=[[a,b,s] for (a,b),s in sorted(paints.items())];self.spec["barriers"]=list(barriers.values());self.last_brush=current
  self.canvas.create_rectangle(x*16*self.scale,y*16*self.scale,(x+1)*16*self.scale,(y+1)*16*self.scale,outline="#ffcc55",width=2)
 def delete(self,e):
  i=self.nearest(e.x,e.y)
  if i is not None and len(self.spec['points'])>2:self.remember();self.spec['points'].pop(i);self.generate()
if __name__=='__main__':
 root=tk.Tk();Studio(root);root.mainloop()
