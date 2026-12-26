import base64, io, re, pathlib
from PIL import Image
dart = pathlib.Path('lib/shoply_logo_image.dart').read_text()
b64 = ''.join(re.findall(r"'([A-Za-z0-9+/=]{40,})'", dart))
src = Image.open(io.BytesIO(base64.b64decode(b64))).convert('RGB')
sizes = {'mdpi':(48,108),'hdpi':(72,162),'xhdpi':(96,216),'xxhdpi':(144,324),'xxxhdpi':(192,432)}
for d,(icon,fg) in sizes.items():
    base = pathlib.Path(f'android/app/src/main/res/mipmap-{d}'); base.mkdir(parents=True, exist_ok=True)
    src.resize((icon,icon), Image.LANCZOS).save(base/'ic_launcher.png')
    src.resize((icon,icon), Image.LANCZOS).save(base/'ic_launcher_round.png')
    src.resize((fg,fg), Image.LANCZOS).save(base/'ic_launcher_foreground.png')
splash = pathlib.Path('android/app/src/main/res/drawable-nodpi'); splash.mkdir(parents=True, exist_ok=True)
src.resize((512,512), Image.LANCZOS).save(splash/'splash_logo.png')
print('android icons generated from embedded logo')
