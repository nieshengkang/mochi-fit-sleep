"""Capture design boards and lossless 3x artwork from the offline HTML. Python Playwright + Edge."""
from pathlib import Path
from zipfile import ZipFile, ZIP_STORED
import hashlib, json, struct
from playwright.sync_api import sync_playwright
HERE=Path(__file__).resolve().parent
OUT=HERE.parent
URI=(OUT/'煤球App_双端交互图集.html').as_uri()
SHOTS=OUT/'screenshots'
SHOTS.mkdir(exist_ok=True)
def errors(page, problems):
    page.on('pageerror',lambda e:problems.append(str(e)[:200]))
    page.on('console',lambda line:problems.append(line.text[:150]) if line.type=='error' else None)
    page.on('request',lambda req:problems.append('unexpected '+req.url[:100]) if req.url.startswith('http') else None)
def wait_art(page):
    page.evaluate("""async()=>{await document.fonts.ready;await Promise.all(Array.from(document.images,x=>x.decode()));
      if (Array.from(document.querySelectorAll('image')).some(e=>!e.getAttribute('href').startsWith('data:image/')))throw Error('portrait is missing');
      await new Promise(resolve=>requestAnimationFrame(()=>requestAnimationFrame(resolve))) }""")
def check(data,w,h):
    assert data.startswith(b'\x89PNG') and struct.unpack('>II',data[16:24])==(w,h)
def export(browser):
    problems=[]
    board=browser.new_page(viewport=dict(width=2206,height=2130),device_scale_factor=1,offline=True)
    errors(board,problems)
    board.goto(URI+'?board=core')
    wait_art(board)
    board.locator('.paper').screenshot(path=OUT/'煤球App_核心界面.png')
    names=board.evaluate('screenNames')
    page=browser.new_page(viewport=dict(width=390,height=844),device_scale_factor=3,offline=True)
    errors(page,problems)
    page.goto(URI)
    manifest=[]
    archive=OUT/'双端UI单图.zip'
    with ZipFile(archive.with_suffix('.tmp'),mode='w',compression=ZIP_STORED) as z:
        for platform,folder in [('ios','iOS'),('android','Android')]:
            for key,topic in [('A','登录与手环'),('B','运动与生活')]:
                board.goto(URI+'?board='+key+'&os='+platform)
                wait_art(board)
                assert board.locator('.paper .phone.'+platform).count()==10
                board.locator('.paper').screenshot(path=SHOTS/(folder+'_'+key+'_'+topic+'.png'))
            for idx,name in enumerate(names,1):
                page.evaluate("""([n,os])=>{desk.innerHTML=plate(n,os)}""",[idx,platform])
                wait_art(page)
                data=page.screenshot()
                check(data,1170,2532)
                fname=f'{folder}/{idx:02}_{name.replace(" · ","_")}.png'
                z.writestr(fname,data)
                manifest.append(dict(platform=folder,id=idx,name=name,route=f'#{platform}/{idx}',theme='night' if idx>=19 else 'light',file=fname,sha256=hashlib.sha256(data).hexdigest()))
            print(folder,'20 PNGs and 2 boards',flush=True)
    assert not problems,problems
    assert len(manifest)==40
    with ZipFile(archive.with_suffix('.tmp')) as z:assert z.testzip() is None and len(z.namelist())==40
    archive.with_suffix('.tmp').replace(archive)
    (HERE/'manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
    print("PASS 40 individual PNGs, 1170 x 2532 each. 4 boards, 1 overview. ZIP integrity OK.")
if __name__=='__main__':
    with sync_playwright() as p:
        browser=p.chromium.launch(channel='msedge',args=['--mute-audio'])
        export(browser)
        browser.close()
