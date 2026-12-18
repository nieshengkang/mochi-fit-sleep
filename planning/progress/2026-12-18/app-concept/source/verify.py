"""Checks the static offline design gallery only. No requests or hardware."""
from pathlib import Path
from zipfile import ZipFile
import json, hashlib, base64
from playwright.sync_api import sync_playwright
from export import OUT, HERE, URI, errors, wait_art, check
root=next(p for p in HERE.parents if (p/'AGENTS.md').exists())
def load(name):
    return json.loads((HERE/name).read_text(encoding='utf8'))
def sha(data):
    return hashlib.sha256(data).hexdigest()
def verify():
    doc=(OUT/'煤球App_双端交互图集.html').read_bytes()
    for asset,info in load('asset-map.json').items():
        data=(root/info['source']).read_bytes()
        assert sha(data)==info['sha256'] and base64.b64encode(data) in doc,asset
    assert len(load('asset-map.json'))==18
    with ZipFile(OUT/'双端UI单图.zip') as z:
        records=load('manifest.json')
        assert len(records)==len(z.namelist())==40 and z.testzip() is None
        for rec in records:
            data=z.read(rec['file'])
            assert rec['sha256']==sha(data)
            check(data,1170,2532)
    print("PASS asset hashes 18/18, individual PNGs 40/40")
def layout(page):
    return page.evaluate("""()=>[...document.querySelectorAll('.phone')].map(p=>{
     let end=p.querySelector('.tabs,.dock,.controls,.gesture'),node=end.previousElementSibling;
     const r=e=>e.getBoundingClientRect(), w=r(p);
     const scale=w.width/390;
     const over=Array.from(p.querySelectorAll('button,.field,.card,header strong')).filter(e=>r(e).right>w.right+1||r(e).left<w.left-1||r(e).bottom>w.bottom||e.scrollWidth>e.clientWidth+3).map(e=>e.className);
     const clearance=Math.round((r(end).top-r(node).bottom)/scale);
     return [Number(p.dataset.page),clearance,over]
    })""")
def test(browser):
    issues=[]
    p=browser.new_page(viewport=dict(width=1440,height=960),offline=True)
    p.set_default_timeout(4500)
    errors(p,issues)
    for os in ['ios','android']:
        rows=[]
        for part in ['A','B']:
            p.goto(URI+'?board='+part+'&os='+os)
            wait_art(p)
            rows+=layout(p)
            assert 'undefined' not in p.inner_text('#desk')
            assert p.locator('input,form,[contenteditable]').count()==0
            assert p.locator('.capsule').count()==(1 if part=='A' else 0)
            assert p.locator('.phone.'+os).count()==10
            if part=='A':
                assert p.locator('.p2 .black').count()==int(os=='ios')
                assert ('Apple 健康' if os=='ios' else 'Health Connect') in p.locator('.p9').inner_text()
                assert p.locator('.p8 [aria-checked=false]').count()==4
        failures=[i for i in rows if i[1]<7 or i[2]]
        assert not failures,(os,failures)
        print(os, 'PASS 20 screens, min clearance',min(i[1] for i in rows),'px')
    def goto(n,os='ios'):
        p.goto(URI+'#'+os+'/'+str(n))
        screen(n)
    def screen(n):
        p.locator('.frame .p'+str(n)).wait_for()
    def tap(target):
        p.locator('.phone '+target).first.click()
    def btn(to):
        tap('[data-go="'+str(to)+'"]')
    def access_to(mask):
        goto(8)
        for idx,v in enumerate(mask):
            if v:p.locator('.phone [data-toggle]').nth(idx).click()
        btn('grant')
    for os in ['ios','android']:
        goto(2,os)
        btn(3);p.locator('.sheet').wait_for();btn('dismiss')
        tap('[data-check]');btn(3);screen(3);btn(7);screen(7);btn(8);screen(8)
        for sw in p.locator('.phone [data-toggle]').all():sw.click()
        btn('grant');screen(9);btn(11);screen(11)
        for i in range(6):
            p.locator('.exercise').nth(i).click()
            screen(12)
            wait_art(p)
            assert p.evaluate('i=>document.querySelector(".bar strong").innerText.includes(roles[i])',i)
            assert p.locator('.runline').count()==int(i in [0,2])
            assert layout(p)[0][1]>=7
            btn('pause');assert '已暂停' in p.locator('.bar').inner_text()
            btn('pause');btn(13);screen(13)
            assert p.locator('.bigreading b').inner_text()=='—'
            assert p.locator('.chart.missing').count()==1
            btn('reconnect');screen(12)
            if i<5:btn(11);screen(11)
        btn('finish');btn(14);screen(14);btn(15);screen(15)
        goto(2,os);btn(4);screen(4);btn(6);screen(6);btn(4);btn(5);screen(5)
        tap('[data-check]');btn(7);tap('.sheet .cta');screen(7)
        goto(16,os);btn(17);screen(17);btn(18);screen(18)
        btn('revoke');assert p.locator('.permissions [aria-checked=true]').count()==0
        goto(19,os);btn(20);screen(20);p.locator('.mood').last.click()
        assert p.locator('.picked').inner_text()=='没休息好'
        print(os, 'PASS account, pairing, six workouts, gap/reconnect, report, privacy and journal navigation')
    access_to([0,0,0,0]);screen(12)
    assert p.locator('.solo').count()==1 and p.locator('.chart').count()==0
    access_to([1,0,0,0]);screen(12)
    assert p.locator('.chart').count()==1 and p.locator('.livefacts').count()==0
    p.locator('.variants [data-go=defer]').click()
    assert '运动结束后同步' in p.locator('.phone').inner_text()
    p.locator('.variants [data-go=full]').click()
    assert p.locator('.livefacts').count()==1
    p.locator('.platform [data-go=android]').click()
    p.locator('.android.p12').wait_for()
    p.keyboard.press('ArrowRight');screen(13)
    for size in [(1440,900),(1024,768),(390,844),(360,740)]:
        p.set_viewport_size(dict(zip(('width','height'),size)))
        p.evaluate("()=>new Promise(ok=>requestAnimationFrame(()=>requestAnimationFrame(ok)))")
        assert p.evaluate("""()=>{let r=document.querySelector('.phone').getBoundingClientRect();return r.bottom<=innerHeight+1&&r.left>=0&&r.right<=innerWidth&&r.top>=0}"""),size
    p.locator('.mini-tools [data-go=menu]').click()
    p.locator('.toc.menu [data-go="1"]').click();screen(1)
    assert not issues,issues
    print('PASS no permission / heart only / delayed / full, keyboard and mobile menu, 4 viewports. HTTP requests and browser errors 0.')
if __name__=='__main__':
    verify()
    with sync_playwright() as pw:
        browser=pw.chromium.launch(channel='msedge',args=['--mute-audio'])
        print('Edge',browser.version)
        test(browser)
        browser.close()
