"""Layer a night review onto the approved offline App proposal without writing to it."""
from pathlib import Path
import json, hashlib
HERE = Path(__file__).resolve().parent
OUT = HERE.parent
BASE = OUT.parent
TARGET = OUT/'煤球App_夜间模式.html'
def read(path):
    return path.read_text(encoding='utf-8-sig')
def build():
    # Use the exact same page components, original IP, embedded art and icons as the supplied day gallery.
    doc = read(BASE/'煤球App_双端交互图集.html')
    marker="if(params.has('board'))desk.innerHTML="
    assert doc.count(marker)==1 and doc.count('</style>')==1
    doc=doc.replace('<title>煤球运动睡眠助手 · App 双端设计图集</title>','<title>煤球运动睡眠助手 · 双端夜间模式</title>')
    doc=doc.replace('</style>',read(HERE/'night.css')+'\n</style>')
    doc=doc.replace(marker,read(HERE/'night.js')+'\n'+marker)
    TARGET.write_bytes(doc.encode('utf8'))
    print('Built',TARGET.name,hashlib.sha256(TARGET.read_bytes()).hexdigest()[:16])
if __name__=='__main__':
    build()
