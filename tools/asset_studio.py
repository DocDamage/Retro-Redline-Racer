#!/usr/bin/env python3
"""Review actual cardinal sprite poses and edit geometry/orientation overrides. Run after import_assets.py."""
import argparse
import json,math,tkinter as tk
from pathlib import Path
from tkinter import ttk,messagebox
from PIL import Image,ImageTk,ImageDraw
from import_assets import ROOT,direction_index,dump

HEADINGS = [(0, "Right"), (90, "Down"), (180, "Left"), (-90, "Up")]
ANCHOR_COLORS = {
    "front_axle": "#62eeff",
    "rear_axle": "#ffaa66",
    "exhaust": "#ff6868",
    "headlights": "#ffffff",
}


def draw_pose(sheet, texture, livery, geometry, center, heading, zoom):
    frame_width, frame_height = livery["frame_size"]
    index = direction_index(heading, livery["zero_deg"], livery["step_sign"])
    frame = texture.crop((index * frame_width, 0, (index + 1) * frame_width, frame_height))
    frame = frame.resize((frame_width * zoom, frame_height * zoom), Image.Resampling.NEAREST)
    x, y = center
    sheet.alpha_composite(frame, (round(x - frame.width / 2), round(y - frame.height / 2)))
    angle = math.radians(heading)
    cosine, sine = math.cos(angle), math.sin(angle)

    def place(dx, dy):
        return x + zoom * (dx * cosine - dy * sine), y + zoom * (dx * sine + dy * cosine)

    length, width = geometry["size_px"]
    corners = [(length / 2, width / 2), (length / 2, -width / 2),
               (-length / 2, -width / 2), (-length / 2, width / 2)]
    draw = ImageDraw.Draw(sheet)
    draw.line([place(*corner) for corner in corners + corners[:1]], fill="#ffda72", width=1)
    for name, color in ANCHOR_COLORS.items():
        ax, ay = place(*geometry["anchors"][name])
        draw.ellipse((ax - 2, ay - 2, ax + 2, ay + 2), fill=color)
    draw.line((x - 3, y, x + 3, y), fill="#9be38c")
    draw.line((x, y - 3, x, y + 3), fill="#9be38c")
    return index


def export_contact_sheets(destination: Path):
    catalog = json.loads((ROOT / "data/asset_catalog.json").read_text(encoding="utf-8"))
    vehicles = sorted(catalog["vehicles"].items())
    destination.mkdir(parents=True, exist_ok=True)
    rows_per_page = 6
    headings_width = 140
    row_height = 146
    for start in range(0, len(vehicles), rows_per_page):
        rows = vehicles[start:start + rows_per_page]
        sheet = Image.new("RGBA", (780, 80 + row_height * len(rows)), "#202934")
        draw = ImageDraw.Draw(sheet)
        draw.text((16, 12), "Retro Redline vehicle art review", fill="white")
        draw.text((16, 34), "Yellow: collision   Green: pivot   Cyan: front axle   Orange: rear axle   Red: exhaust   White: headlights",
                  fill="#d3dbe2")
        for column, (_, label) in enumerate(HEADINGS):
            draw.text((180 + 148 * column, 58), label, fill="white")
        for row, (vehicle_id, definition) in enumerate(rows):
            top = 75 + row * row_height
            draw.rectangle((8, top, 772, top + row_height - 4), fill="#2b3642")
            draw.text((16, top + 61), vehicle_id.replace("_", " "), fill="white")
            livery = definition["liveries"]["default"]
            with Image.open(ROOT / livery["path"].removeprefix("res://")) as source:
                texture = source.convert("RGBA")
            for column, (heading, _) in enumerate(HEADINGS):
                x = headings_width + 56 + column * 148
                index = draw_pose(sheet, texture, livery, definition, (x, top + 66), heading, 3)
                draw.text((x - 20, top + 125), f"Frame {index:02d}", fill="#c0aab0")
        path = destination / f"vehicles-{start // rows_per_page + 1:02d}.png"
        sheet.convert("RGB").save(path)
        print(path)


class Review:
 def __init__(self,root):
  self.root=root;root.title('Retro Redline | Vehicle asset review');self.data=json.loads((ROOT/'data/asset_catalog.json').read_text())['vehicles'];self.path=ROOT/'data/asset_overrides.json';self.overrides=json.loads(self.path.read_text()) if self.path.exists() else {};self.id=tk.StringVar(value=sorted(self.data)[0]);self.livery=tk.StringVar(value='default');self.fields={};self.preview=None
  top=ttk.Frame(root);top.pack(fill='x');self.pick=ttk.Combobox(top,textvariable=self.id,values=sorted(self.data),state='readonly');self.pick.pack(side='left');self.pick.bind('<<ComboboxSelected>>',lambda e:self.select());self.paint=ttk.Combobox(top,textvariable=self.livery,state='readonly');self.paint.pack(side='left');self.paint.bind('<<ComboboxSelected>>',lambda e:self.draw())
  controls=ttk.Frame(root);controls.pack(fill='x');labels=['zero_deg','step_sign','length_px','width_px','front_axle_x','rear_axle_x','exhaust_x','headlights_x']
  for i,label in enumerate(labels):
   ttk.Label(controls,text=label).grid(row=i//4*2,column=i%4);v=tk.StringVar();self.fields[label]=v;ttk.Entry(controls,textvariable=v,width=13).grid(row=i//4*2+1,column=i%4)
  ttk.Button(top,text='Preview changes',command=self.draw).pack(side='left');ttk.Button(top,text='Save override',command=self.save).pack(side='left')
  self.canvas=tk.Canvas(root,width=1000,height=350,background='#373b45');self.canvas.pack(fill='both',expand=True);self.status=tk.StringVar();ttk.Label(root,textvariable=self.status).pack(fill='x');self.select()
 def select(self):
  v=self.data[self.id.get()];self.paint['values']=sorted(v['liveries']);self.livery.set('default');o=self.overrides.get(self.id.get(),{});l=v['liveries']['default'];size=o.get('size_px',v['size_px']);a={**v['anchors'],**o.get('anchors',{})};values=[o.get('zero_deg',l['zero_deg']),o.get('step_sign',l['step_sign']),*size,a['front_axle'][0],a['rear_axle'][0],a['exhaust'][0],a['headlights'][0]]
  for k,val in zip(self.fields,values):self.fields[k].set(str(val))
  self.draw()
 def values(self):
  v={k:float(x.get()) for k,x in self.fields.items()}
  if not all(math.isfinite(x) for x in v.values()) or v['step_sign'] not in (-1,1) or not(4<=v['length_px']<=64 and 2<=v['width_px']<=64):raise ValueError('Invalid orientation or dimensions')
  if v['rear_axle_x']>=v['front_axle_x']:raise ValueError('Rear axle must be behind front axle')
  return v
 def draw(self):
  try:
   v=self.values();l=self.data[self.id.get()]['liveries'][self.livery.get()];im=Image.open(ROOT/l['path'].removeprefix('res://')).convert('RGBA');zoom=4;out=Image.new('RGBA',(1000,350),'#373b45');d=ImageDraw.Draw(out)
   frame={**l,'zero_deg':v['zero_deg'],'step_sign':v['step_sign']}
   geometry={'size_px':[v['length_px'],v['width_px']],'anchors':self.current_anchors(v)}
   for j,(heading,label) in enumerate(HEADINGS):
    x=125+j*245
    index=draw_pose(out,im,frame,geometry,(x,170),heading,zoom)
    d.text((x-75,12),f'{label} / frame {index}',fill='white')
   self.preview=ImageTk.PhotoImage(out);self.canvas.delete('all');self.canvas.create_image(0,0,anchor='nw',image=self.preview);self.status.set('Yellow collision bounds, green pivot, cyan front axle, orange rear axle, red exhaust, white headlights. Save then re-run importer.')
  except Exception as e:self.status.set(str(e))
 def current_anchors(self,values):
  vehicle=self.data[self.id.get()];old={**vehicle['anchors'],**self.overrides.get(self.id.get(),{}).get('anchors',{})}
  return {name:[values[name+'_x'],old[name][1]] for name in ANCHOR_COLORS}
 def save(self):
  try:
   v=self.values();self.overrides[self.id.get()]={'zero_deg':v['zero_deg'],'step_sign':int(v['step_sign']),'size_px':[v['length_px'],v['width_px']],'anchors':self.current_anchors(v)};dump(self.path,self.overrides);self.status.set('Saved data/asset_overrides.json; rerun the vehicle importer for this pack.')
  except ValueError as e:messagebox.showerror('Invalid override',str(e))
if __name__=='__main__':
 parser=argparse.ArgumentParser(description=__doc__)
 parser.add_argument('--contact-sheets',type=Path,help='Write default-livery contact sheets without opening the editor')
 args=parser.parse_args()
 if args.contact_sheets:
  export_contact_sheets(args.contact_sheets)
 else:
  root=tk.Tk();Review(root);root.mainloop()
