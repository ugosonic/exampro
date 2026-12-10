"""Build platform icon sizes from the imagegen-created master (no artwork edits)."""
import json
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
image = Image.open(ROOT / 'assets/branding/uk_logo.png').convert('RGB')
for density, size in {'mdpi':48,'hdpi':72,'xhdpi':96,'xxhdpi':144,'xxxhdpi':192}.items():
    image.resize((size,size), Image.Resampling.LANCZOS).save(ROOT / f'android/app/src/main/res/mipmap-{density}/ic_launcher.png')
icons = ROOT / 'ios/Runner/Assets.xcassets/AppIcon.appiconset'
for item in json.loads((icons/'Contents.json').read_text())['images']:
    size = round(float(item['size'].split('x')[0])*float(item['scale'][:-1]))
    image.resize((size,size), Image.Resampling.LANCZOS).save(icons/item['filename'])
launch = ROOT / 'ios/Runner/Assets.xcassets/LaunchImage.imageset'
for scale in range(1, 4):
    suffix = '' if scale == 1 else f'@{scale}x'
    image.resize((120*scale, 120*scale), Image.Resampling.LANCZOS).save(launch/f'LaunchImage{suffix}.png')
for size in [192,512]:
    for name in [f'Icon-{size}.png',f'Icon-maskable-{size}.png']:
        target=ROOT/'web/icons'/name
        target.parent.mkdir(parents=True,exist_ok=True)
        image.resize((size,size),Image.Resampling.LANCZOS).save(target)
image.resize((48,48),Image.Resampling.LANCZOS).save(ROOT/'web/favicon.png')
image.resize((512,512),Image.Resampling.LANCZOS).save(ROOT/'assets/branding/uk_logo.png',optimize=True)
manifest=ROOT/'web/manifest.json'
data=json.loads(manifest.read_text())
data.update(name='Life in the UK',short_name='UK Test',description='Offline UK test practice by Zenovtech')
manifest.write_text(json.dumps(data,indent=2))
html=ROOT/'web/index.html'
html.write_text(html.read_text().replace('<title>exampro</title>','<title>Life in the UK</title>').replace('content="exampro"','content="UK Test"'))
print('Generated Android, iOS and web icons from the UK shield master.')
