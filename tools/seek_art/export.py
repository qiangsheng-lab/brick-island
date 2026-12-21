"""Render the original inline SVG art to native Godot textures, offline.

Run python3 tools/seek_art/export.py with Playwright, Pillow and Chromium
installed. Set CHROMIUM to the browser executable if it isn't on PATH.
"""
from io import BytesIO
import os
from pathlib import Path
import shutil

from PIL import Image
from playwright.sync_api import sync_playwright


HERE = Path(__file__).resolve().parent
OUTPUT = HERE.parents[1] / 'assets' / 'seek'
SPRITES = [
    *((name, 'spot', name, 480, 336) for name in ('pine', 'house', 'rover', 'castle')),
    *((f'cat{i}', 'cat', i, 300, 300) for i in range(3)),
]


def main():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    chromium = os.getenv('CHROMIUM') or shutil.which('chromium')
    with sync_playwright() as pw:
        browser = pw.chromium.launch(executable_path=chromium, headless=True)
        page = browser.new_page(offline=True, device_scale_factor=1)
        page.set_content('<!doctype html><style>body{margin:0}svg{display:block;width:100vw;height:100vh}</style><body></body>')
        page.add_script_tag(content=(HERE / 'art.js').read_text(encoding='utf-8'))
        for name, method, key, width, height in SPRITES:
            page.set_viewport_size({'width': width, 'height': height})
            page.evaluate('([fn, key]) => { document.body.innerHTML = SeekArt[fn](key); }',
                          [method, key])
            data = page.screenshot(type='png', omit_background=True)
            with Image.open(BytesIO(data)) as image:
                if image.size != (width, height) or image.mode != 'RGBA':
                    raise ValueError(f'Unexpected texture format for {name}')
                alpha = image.getchannel('A')
                if alpha.getextrema() != (0, 255):
                    raise ValueError(f'Invalid transparency for {name}')
                print(f'{name}.png {width}x{height} RGBA bounds={alpha.getbbox()}')
            path = OUTPUT / f'{name}.png'
            if not path.exists() or path.read_bytes() != data:
                path.write_bytes(data)
        browser.close()


if __name__ == '__main__':
    main()
