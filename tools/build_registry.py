from track_author import ROOT,dump,validate
import json
if __name__=='__main__':
 rows=[]
 for p in sorted((ROOT/'data/tracks').glob('*.json')):
  t=json.loads(p.read_text());validate(t);assert p.stem==t['id'];rows.append({'id':t['id'],'name':t['name'],'modes':t['modes'],'revision':t['revision']})
 dump(ROOT/'data/track_registry.json',{'schema':1,'tracks':rows});print('Registered',len(rows),'tracks')
