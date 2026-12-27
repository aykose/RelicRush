"""Contour sombre + recadrage des rendus de ui_icons_v2.py : assets/ui/icons_v2/<nom>.png -> final/rr_<nom>.png (256 px).
Lancer : python tools/blender/ui_icons_v2_outline.py gift crown ..."""
import sys
from PIL import Image, ImageFilter
D = 'assets/ui/icons_v2/'
for n in sys.argv[1:]:
    a = Image.open(D + n + '.png').convert('RGBA')
    st = a.getchannel('A').filter(ImageFilter.MaxFilter(11)).filter(ImageFilter.GaussianBlur(1.2))
    o = Image.new('RGBA', a.size, (38, 16, 10, 0)); o.putalpha(st); o.alpha_composite(a)
    o = o.crop(o.getbbox()); s = max(o.size); q = Image.new('RGBA', (s, s), (38, 16, 10, 0))
    q.paste(o, ((s - o.width) // 2, (s - o.height) // 2)); q = q.resize((244, 244), Image.LANCZOS)
    f = Image.new('RGBA', (256, 256), (38, 16, 10, 0)); f.paste(q, (6, 6)); f.save(D + 'final/rr_' + n + '.png')
