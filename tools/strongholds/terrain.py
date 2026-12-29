"""Фон экрана кампании. Дальний план из утверждённого макета и плитка земли."""
import json, os, random, shutil, subprocess, tempfile
from pathlib import Path
import chaos

root = Path(__file__).resolve().parents[2]
cli = os.getenv('PIXELBOLT', str(Path.home() / 'Applications/PixelboltStudio/pixelbolt'))
rng = random.Random(56)
ops = []
def rect(x,y,w,h,tone):
    ops.append(dict(op='rect',x=x,y=y,w=w,h=h,color=tone,filled=True))
rect(0,0,256,128,'earth')
for i in range(330):
    rect(rng.randrange(234),rng.randrange(126),rng.randrange(2,22),rng.choice([1,1,2]),rng.choice(['dust','earth','clay','shadow']))
for y in range(6,125,14):
    for x in range(rng.randrange(16),225,32):
        v = y+rng.randrange(-3,4)
        rect(x,v,21,1,'shadow')
        rect(x+4,v+1,12,1,'sun')
        rect(x+21,v-1,4,1,'shadow')
soil = dict(version=1,name='soil',width=256,height=128,frames=[dict(name='floor',ops=ops)],animations={},
            palette=dict(earth='#30233b',dust='#392a46',clay='#291d34',shadow='#21182b',sun='#533653'))
with tempfile.TemporaryDirectory() as tmp:
    folder = Path(tmp)
    (folder/'soil.json').write_text(json.dumps(soil))
    sky = json.loads((root/'docs/forge/stage2/v6/valley.json').read_text())
    chaos.landscape(sky)
    (folder/'valley.json').write_text(json.dumps(sky))
    for src in [folder/'soil.json', folder/'valley.json']:
        subprocess.run([cli,'validate',src],check=True)
        subprocess.run([cli,'inspect',src,'--native','--diagnostics','--out',folder/(src.stem+'.png')],check=True,stdout=subprocess.DEVNULL)
        subprocess.run([cli,'render',src,'--plain','--out',folder/src.stem],check=True,stdout=subprocess.DEVNULL)
        shutil.copyfile(folder/src.stem/(src.stem+'.png'),root/'assets/strongholds'/(src.stem+'.png'))
