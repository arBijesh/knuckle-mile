import sys; from PIL import Image
L=sys.argv[2:]; o=Image.new('RGB',(1500,760),(150,170,180)); x=y=0
for n in L:
    im=Image.open(f'build/art/{n}.png'); im.thumbnail((375,380)); o.paste(im,(x,y),im); x+=375
    if x>1200: x=0;y+=380
o.save(sys.argv[1])
