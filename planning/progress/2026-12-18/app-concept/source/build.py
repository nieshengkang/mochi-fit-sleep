"""Assemble the offline design gallery. Only read V1 art and icons."""
import json,base64,hashlib
from pathlib import Path
HERE=Path(__file__).resolve().parent
OUT=HERE.parent
ROOT=next(p for p in HERE.parents if (p/'AGENTS.md').is_file() and (p/'prototype').is_dir())
def read(p):return p.read_text(encoding='utf-8-sig')
def digest(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def embed(p):
    return 'data:image/'+p.suffix[1:]+';base64,'+base64.b64encode(p.read_bytes()).decode()
ip='master mood_greet mood_happy mood_victory sleep_drowsy sport_remind sport_rope sport_warmup sport_win sport_strength sport_kettlebell state_empty'.split()
paths={f'ip/ip_{key}.webp': ROOT/f'assets/ip/ip_{key}.webp' for key in ip}
for key in ['ui/workout_stretch','ui/workout_run','ui/workout_rope','scenes/scene_sleep_pillow','scenes/scene_sleep_deep']:
    paths[key+'.webp']=ROOT/('assets/'+key+'.webp')
paths['band.png']=HERE/'band.png'
art={key:embed(p) for key,p in paths.items()}
manifest={key:{'source':p.relative_to(ROOT).as_posix(),'sha256':digest(p)} for key,p in paths.items()}
icons=read(ROOT/'prototype/js/icons.js')
bundle='\n'.join(read(HERE/x) for x in ['ui.js','screens.js','viewer.js'])
doc=read(HERE/'shell.html').replace('/*STYLE*/',read(HERE/'ui.css')+'\n'+read(HERE/'pages.css')+'\n'+read(HERE/'viewer.css'))
doc=doc.replace('/*ASSETS*/','const artFiles='+json.dumps(art,separators=(',',':'))+';\nwindow.MochiApp={asset:k=>artFiles[k]};\n'+icons).replace('/*PAGES*/',bundle)
(OUT/'煤球App_双端交互图集.html').write_bytes(doc.encode('utf8'))
(HERE/'asset-map.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
print('Preview built with',len(ip),'original IP files,',len(paths),'assets total.')
