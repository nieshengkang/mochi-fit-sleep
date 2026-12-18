"""Offline concept checks. Only use a desktop browser and fixture data."""
from render import BASE,OUT,HERE,TARGET,URI,ARCHIVE,errors,wait_art,check
from playwright.sync_api import sync_playwright
from zipfile import ZipFile
import hashlib,base64,json,sys
import verify
def assert_assets():
    doc=TARGET.read_bytes()
    refs=json.loads((BASE/'source'/'asset-map.json').read_text(encoding='utf8'))
    root=next(p for p in BASE.parents if (p/'AGENTS.md').exists())
    assert len(refs)==18
    for record in refs.values():
        data=(root/record['source']).read_bytes()
        assert hashlib.sha256(data).hexdigest()==record['sha256'] and base64.b64encode(data) in doc
    print('PASS original 17 WebPs and existing band embedded unchanged',flush=True)
def assert_archive():
    entries=json.loads((HERE/'manifest.json').read_text(encoding='utf8'))
    assert len(entries)==40 and len(list((OUT/'screenshots').glob('*.png')))==4 and len(list(OUT.glob('*.png')))==2
    with ZipFile(ARCHIVE) as z:
        assert z.testzip() is None and len(z.namelist())==40
        for row in entries:
            pic=z.read(row['file'])
            assert hashlib.sha256(pic).hexdigest()==row['sha256'] and row['theme']=='night'
            check(pic,1170,2532)
    print('PASS 6 boards, 40 night PNG files, size, hash and CRC')
def test_night(browser):
    page=browser.new_page(viewport=dict(width=1366,height=900),offline=True)
    problems=[]
    errors(page,problems)
    page.set_default_timeout(15000)
    for os in ['ios','android']:
        for key in ['A','B']:
            page.goto(URI+'?board='+key+'&os='+os)
            wait_art(page)
            assert page.locator('.phone:is(.night,.midnight)').count()==10
            assert page.locator('.midnight .status b').all_inner_texts()==(['20:41']*10 if key=='A' else ['20:41','20:32','20:32']+['20:41']*5)
            assert '09:41' not in page.inner_text('#desk')
            if key=='A':
                assert '晚上好' in page.locator('.p1 h1').inner_text()
                assert not page.locator('.mq-sun').count()
            else:
                assert page.locator('.p13 .bigreading b').evaluate('(b)=>getComputedStyle(b).color')=='rgb(171, 186, 218)'
                assert page.locator('.p15 .bigreading b').evaluate('(b)=>getComputedStyle(b).color')=='rgb(255, 207, 118)'
                assert page.locator('.landscape').count()==2
        page.goto(URI+'#'+os+'/8')
        page.locator('.p8 [data-toggle]').first.click()
        for flag in ['base','dark']:
            page.locator('.details [data-go='+flag+'View]').click()
            assert page.locator('.p8 [data-toggle][aria-checked=true]').count()==1
        page.goto(URI+'#'+os+'/16')
        for flag in ['base','dark']:
            page.locator('.p16 [data-go=theme]').click()
            page.locator('.sheet [data-go='+flag+'View]').click()
            assert page.locator('.phone.midnight').count()==int(flag=='dark')
        page.goto(URI+'#'+os+'/12')
        page.locator('.pause').click()
        page.locator('.details [data-go=baseView]').click()
        assert '已暂停' in page.locator('.bar strong').inner_text()
        page.set_viewport_size(dict(width=360,height=740))
        page.locator('.quickmode').click()
        assert page.locator('.phone.midnight').count()==1 and page.evaluate("document.documentElement.scrollWidth<=innerWidth")
        page.set_viewport_size(dict(width=1366,height=900))
    assert not problems,problems
    print('PASS night palette and times, desktop / mobile / profile switching, permissions and paused state preserved',flush=True)
    page.close()
if __name__=='__main__':
    if '--archive' in sys.argv:
        assert_archive()
    else:
        assert_assets()
        with sync_playwright() as pw:
            browser=pw.chromium.launch(channel='msedge',args=['--mute-audio'])
            print('Edge',browser.version,flush=True)
            test_night(browser)
            verify.URI=URI
            verify.test(browser)
            browser.close()
