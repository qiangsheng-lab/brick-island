"""Generate project fonts from Debian fonts-noto-cjk / fonts-dejavu-core."""
from pathlib import Path
from fontTools import subset
base = Path(__file__).resolve().parents[1]
s = ''.join(p.read_text(encoding="utf-8")
            for folder in ("app", "core", "features", "shared", "locales", "data")
            for p in (base / folder).rglob("*") if p.suffix in (".gd", ".json"))
used = {ord(i) for i in s} | set(range(32, 0x300)) | set(range(0x2000,0x2800)) | set(range(0x3000,0x3100)) | set(range(0xff00,0xfff0))
for a in range(0xa1, 0xf8):
    for b in range(0xa1,0xff):
        used.update(map(ord,bytes([a,b]).decode('gb2312',errors='ignore')))
for path,out in [('/usr/share/fonts/opentype/noto/NotoSansCJK-Medium.ttc','sans'),('/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc','bold')]:
    if not Path(path).exists(): path=path.replace('Medium','Regular')
    subset.main([path, '--font-number=2', '--unicodes='+','.join(format(i,'X') for i in sorted(used)), '--output-file='+str(base / 'assets' / (out+'.otf'))])
