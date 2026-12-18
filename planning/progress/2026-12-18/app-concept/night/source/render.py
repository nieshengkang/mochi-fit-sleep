"""Export the two feature strips, four contact sheets and 40 high resolution night screens."""
from build import BASE, OUT, HERE, TARGET
from playwright.sync_api import sync_playwright
from zipfile import ZipFile, ZIP_STORED
import sys,hashlib,json
sys.path.insert(0,str(BASE/'source'))
from export import check,errors,wait_art
URI=TARGET.as_uri()
ARCHIVE=OUT/'夜间模式_双端40张单图.zip'
def render(browser):
    problems=[]
    sheet=browser.new_page(viewport={'width':2206,'height':2140},device_scale_factor=1,offline=True)
    sheet.set_default_timeout(60000)
    errors(sheet,problems)
    for kind,os,file in [
      ('core','ios','夜间模式_核心界面.png'),('home','ios','夜间模式_四大主页.png'),
      *[(key,platform.lower(),f'screenshots/{platform}_{key}_{name}.png')
        for platform in ('iOS','Android') for key,name in [('A','夜间登录与手环'),('B','夜间运动与生活')]]
    ]:
        sheet.goto(URI+'?board='+kind+'&os='+os)
        wait_art(sheet)
        size=sheet.locator('.paper').bounding_box()
        assert sheet.locator('.phone:is(.night,.midnight)').count()==(4 if kind in ['home','core'] else 10)
        sheet.screenshot(path=OUT/file,clip=size,timeout=60000)
        print(file,int(size['width']),int(size['height']),flush=True)
    names=sheet.evaluate('screenNames')
    sheet.close()
    page=browser.new_page(viewport={'width':390,'height':844},device_scale_factor=3,offline=True)
    errors(page,problems)
    page.goto(URI)
    items=[]
    with ZipFile(ARCHIVE.with_suffix('.tmp'),mode='w',compression=ZIP_STORED) as z:
        for os in ('iOS','Android'):
            for n,name in enumerate(names,1):
                page.evaluate("([n,os])=>{desk.innerHTML=plate(n,os)}",[n,os.lower()])
                wait_art(page)
                assert page.locator('.phone:is(.midnight,.night)').count()==1
                img=page.screenshot(timeout=60000)
                check(img,1170,2532)
                path=f'{os}/{n:02}_{name.replace(" · ","_")}_夜间.png'
                z.writestr(path,img)
                items.append(dict(platform=os,id=n,theme='night',name=name,route=f'#{os.lower()}/{n}',file=path,sha256=hashlib.sha256(img).hexdigest()))
            print(os,'20 PNGs ready',flush=True)
    assert len(items)==40 and not problems,problems
    with ZipFile(ARCHIVE.with_suffix('.tmp')) as z:
        assert z.testzip() is None and len(z.namelist())==40
    ARCHIVE.with_suffix('.tmp').replace(ARCHIVE)
    (HERE/'manifest.json').write_text(json.dumps(items,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
    print('PASS 6 boards and 40 1170x2532 PNG files')
if __name__=='__main__':
    with sync_playwright() as p:
        browser=p.chromium.launch(channel='msedge',args=['--mute-audio'])
        render(browser)
        browser.close()
