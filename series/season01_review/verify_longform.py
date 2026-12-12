"""Exercise the portable cut as a reader; no writes to real review storage."""
from pathlib import Path
from tempfile import TemporaryDirectory
from playwright.sync_api import sync_playwright
dist = Path(__file__).resolve().parent / 'dist'
with sync_playwright() as pw, TemporaryDirectory() as tmp:
    browser = pw.chromium.launch(channel='msedge')
    page = browser.new_page()
    errors = []
    page.on('pageerror', lambda err: errors.append(str(err)))
    page.goto((dist/'index.html').as_uri())
    page.locator('[href="longform.html"]').click()
    for i in range(1, 37):
        page.locator(f'#ep{i:02}:visible').wait_for()
        assert page.locator('article:visible').count() == 1
        if i < 36: page.locator('#next').click()
    page.locator('#note').fill('留足回乡戏')
    page.locator('#cast').select_option('通过')
    page.reload()
    assert page.locator('#note').input_value() == '留足回乡戏'
    page.locator('#prev').click()
    page.locator('#ep35:visible').wait_for()
    assert page.locator('#note').input_value() == ''
    page.set_viewport_size({'width':390,'height':844})
    page.locator('#pick').select_option('#ep01')
    assert page.locator('#ep01 video').get_attribute('src') == 'media/opening-live-v14.mp4'
    page.wait_for_function('document.querySelector("#ep01 video").duration>274 && document.querySelector("#ep01 video").duration<275')
    page.locator('#ep01:visible summary').click()
    page.wait_for_function('Array.from(document.images).every(i=>i.complete&&i.naturalWidth>0)')
    assert page.evaluate('document.documentElement.scrollWidth<=innerWidth')
    with page.expect_download() as result: page.locator('#export').click()
    target = Path(tmp)/'review.txt'
    result.value.save_as(target)
    assert '36　酒带走，印留下　剧情：待审　人物：通过\n留足回乡戏' in target.read_text('utf-8-sig')
    assert not errors, errors
    browser.close()
    print('36 episodes, navigation, references, mobile, reload, review isolation and export: OK')
