import sys, json; from PIL import Image
# look.py out.png scale id id ...  puts finished boards side by side for looking at
J=json.load(open('assets/textures/signs/signs.json'))['signs']; k=float(sys.argv[2]); S={}; ims=[]
for i in sys.argv[3:]:
    s=J[i]; S.setdefault(s['sheet'],Image.open(f"assets/textures/signs/signs_{s['sheet']}_color.webp").convert('RGBA')); x,y,w,h=s['px']; ims.append(S[s['sheet']].crop((x,y,x+w,y+h)).resize((int(w*k),int(h*k)),3))
x=y=0;rh=0;pos=[]
for m in ims:
    if x+m.width>1800: x=0;y+=rh+8;rh=0
    pos.append((x,y));x+=m.width+8;rh=max(rh,m.height)
o=Image.new('RGBA',(1800,y+rh),(128,134,126,255))
for m,p in zip(ims,pos): o.alpha_composite(m,p)
o.convert('RGB').save(sys.argv[1])
