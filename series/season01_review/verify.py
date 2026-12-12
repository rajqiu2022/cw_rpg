"""Offline QA: disposable Edge context; does not touch the director's actual reviews."""
from pathlib import Path
from tempfile import TemporaryDirectory
from playwright.sync_api import sync_playwright
here=Path(__file__).resolve().parent
with sync_playwright() as pw, TemporaryDirectory() as temp:
    browser=pw.chromium.launch(channel='msedge',headless=True)
    page=browser.new_page(viewport={'width':1280,'height':800})
    errs=[];page.on('pageerror',lambda error:errs.append(str(error)))
    page.goto((here/'dist/index.html').as_uri())
    for i in range(1,9):
        page.locator(f'nav a[href="#ch{i}"]').click()
        page.locator(f'nav a[aria-current][href="#ch{i}"]').wait_for()
        page.wait_for_function("Array.from(document.images).every(i=>i.complete&&i.naturalWidth>0)")
        assert page.locator('.gallery figure').count()==2
    page.locator('#plot').select_option('通过');page.locator('#people').select_option('通过')
    page.locator('#memo').fill('测试：保留红线');page.reload()
    assert '1 / 8' in page.locator('#count').inner_text() and page.locator('#memo').input_value()=='测试：保留红线'
    with page.expect_download() as result:page.locator('#export').click()
    result.value.save_as(Path(temp)/'notes.txt')
    assert '保留红线' in (Path(temp)/'notes.txt').read_text('utf-8-sig')
    page.locator('nav a[href="#ch1"]').click()
    assert page.locator('video').get_attribute('src') == 'media/opening-live-v14.mp4'
    page.wait_for_function('document.querySelector("video").duration>274 && document.querySelector("video").duration<275')
    page.eval_on_selector('video','v=>{v.currentTime=18}')
    page.wait_for_function('(()=>{const v=document.querySelector("video");return !v.seeking && v.readyState>=2 && v.videoWidth===1080 && v.currentTime===18})()')
    page.set_viewport_size({'width':390,'height':844})
    assert page.evaluate('document.documentElement.scrollWidth<=innerWidth')
    assert not errs,errs
    print('8 chapters, 16 references, offline save/reload/export, sample metadata, mobile width: OK')
    browser.close()
