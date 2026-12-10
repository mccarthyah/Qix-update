"""Rebuild the original vector artwork. Standard Python only; no runtime dependency."""
from math import cos, sin, pi
from pathlib import Path
from random import Random

OUT = Path(__file__).resolve().parents[1] / "assets" / "art"
OUT.mkdir(parents=True, exist_ok=True)

def save(name, w, h, content):
    (OUT / (name + ".svg")).write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">\n{content}\n</svg>\n')

def path(d, color, width=1, opacity=1, fill="none"):
    return f'<path d="{d}" fill="{fill}" stroke="{color}" stroke-width="{width}" opacity="{opacity}" stroke-linejoin="round"/>\n'

def line(x, y, x2, y2, color, width=1, opacity=1):
    return path(f'M{x:.2f},{y:.2f}L{x2:.2f},{y2:.2f}', color, width, opacity)

def circle(x,y,r,color,opacity=1):
    return f'<circle cx="{x:.2f}" cy="{y:.2f}" r="{r}" fill="{color}" opacity="{opacity}"/>\n'

# A folded family of skew quadrilaterals, not a rendered model or stock image.
def mixed(a,b,t):
    return '#' + ''.join(f'{round(int(a[i:i+2],16)*(1-t)+int(b[i:i+2],16)*t):02x}' for i in (0,2,4))

ribbon = '''<defs><radialGradient id="a"><stop stop-color="#e645e7" stop-opacity=".22"/><stop offset=".6" stop-color="#c633bc" stop-opacity=".08"/><stop offset="1" stop-color="#be29b4" stop-opacity="0"/></radialGradient></defs>
<ellipse cx="160" cy="120" rx="159" ry="118" fill="url(#a)"/>\n'''
save('aura',320,240,ribbon)
lines=[]
for i in range(30):
    t=i/29
    cx=86+146*t; cy=138-41*t-8*sin(t*pi*2)
    a=-1.03+2.16*t; b=1.43-2.21*t
    u=(47*cos(a),58*sin(a)); v=(40*cos(b),38*sin(b))
    pts=[(cx+m*u[0]+n*v[0],cy+m*u[1]+n*v[1]) for m,n in [(-1,-1),(1,-1),(1,1),(-1,1)]]
    d='M'+'L'.join(f'{x:.2f},{y:.2f}' for x,y in pts)+'Z'
    color=mixed('9f57fb','ff58c8',min(1,t*2)) if t<.5 else mixed('ff58c8','ffa1dd',(t-.5)*2)
    lines.append((d,color))
for w,alpha in [(7,.04),(3.6,.10),(1.3,.88)]:
    ribbon+=''.join(path(d,c,w,alpha) for d,c in lines)
save('qix',320,240,ribbon)

# Inked grid and registration marks around the CRT glass.
field='''<defs><radialGradient id="glass" cx=".57" cy=".45" r=".82"><stop stop-color="#151428"/><stop offset=".66" stop-color="#101320"/><stop offset="1" stop-color="#0d1420"/></radialGradient></defs>
<rect width="1000" height="480" fill="#0b0f1a"/><rect x="22" y="19" width="956" height="442" fill="url(#glass)"/>\n'''
for x in range(22,979,24): field+=line(x,19,x,461,'#606687',.75,.20)
for y in range(19,462,24): field+=line(22,y,978,y,'#606687',.75,.20)
for x in range(70,977,96):
    for y in range(67,459,96):field+=path(f'M{x-2},{y}h4M{x},{y-2}v4','#7b81aa',.85,.40)
rng=Random(1981)
for i in range(115):
    x,y=rng.uniform(25,975),rng.uniform(23,457)
    field+=circle(x,y,rng.choice([.55,.7,.8,1]),rng.choice(['#96a1d0','#9685b7','#78d4d3']),rng.uniform(.18,.53))
for x in range(22,979,12):
    l=4 if (x-22)%48==0 else 2
    field+=line(x,11-l,x,11,'#737991',1,.48)+line(x,469,x,469+l,'#737991',1,.35)
for y in range(19,462,12):
    l=4 if (y-19)%48==0 else 2
    field+=line(14-l,y,14,y,'#737991',1,.37)+line(986,y,986+l,y,'#737991',1,.37)
outline='M22 19H978V461H22Z'
field+=path(outline,'#3af3da',5,.04)+path(outline,'#5ab7b9',1.2,.68)
for x,dx in [(22,1),(978,-1)]:
    for y,dy in [(19,1),(461,-1)]:field+=path(f'M{x+dx*13} {y}H{x}v{dy*13}','#87f8e8',2,.95)
save('field',1000,480,field)

# Hand-stepped territory for the attract screen. Gameplay itself starts unclaimed.

def patch(vertices,edge,fill):
    d='M'+'L'.join(f'{x},{y}' for x,y in vertices)+'Z'
    s=f'<path d="{d}" fill="{fill}"/>\n'
    # Intersect finite diagonal hatch lines with an axis-aligned polygon. This
    # avoids SVG patterns/clip paths, so the art is identical in Godot and HTML.
    for k in range(-460,980,9):
        hits=[]
        for (a,b),(c,e) in zip(vertices, vertices[1:]+vertices[:1]):
            if a==c and min(b,e)<=(a-k)<max(b,e):hits.append((a,a-k))
            elif b==e and min(a,c)<(b+k)<=max(a,c):hits.append((b+k,b))
        hits=sorted(set(hits))
        for i in range(0,len(hits)-1,2): s+=line(*hits[i],*hits[i+1],edge,.85,.26)
    return s+path(d,edge,7,.07)+path(d,edge,3.5,.13)+path(d,edge,1.65,1)

attract=patch([(22,237),(118,237),(118,307),(237,307),(237,367),(321,367),(321,461),(22,461)],'#48e8d6','#0d313a')
attract+=patch([(719,19),(978,19),(978,199),(900,199),(900,129),(805,129),(805,80),(719,80)],'#9c7bfa','#29213f')

def player(x,y):
    return f'''<g transform="translate({x} {y})"><circle r="20" fill="#44f6dc" opacity=".035"/><circle r="13" fill="#44f6dc" opacity=".09"/>
    <path d="M0 -8L8 0L0 8L-8 0Z" fill="#113e42" stroke="#6dffdf" stroke-width="2"/><path d="M0 -3.7L3.7 0L0 3.7L-3.7 0Z" fill="#c0ffec"/>
    </g>'''

def spark(x,y):
    return f'''<g transform="translate({x} {y})"><circle r="18" fill="#ffbf5b" opacity=".045"/><circle r="10" fill="#ffbe51" opacity=".08"/>
    <path d="M0-10L2-3L7-6L4-1L10 0L3 2L6 7L1 4L0 10L-2 3L-7 6L-4 1L-10 0L-3-2L-6-7L-1-4Z" fill="#ffbd61"/><circle r="2" fill="#fff3c9"/></g>'''
attract+=player(237,307)+spark(331,19)+spark(781,461)
save('attract',1000,480,attract)
save('mark',48,48,'''<path d="M25 4L44 13L33 32L25 28L31 17L20 12Z" fill="#b7a6ff"/><path d="M17 12L28 17L20 31L28 35L22 45L4 36Z" fill="#60eddc"/><path d="M27 24L36 28L28 42L19 38Z" fill="#8e77ed"/>''')
save('wordmark',174,64,'''<g transform="skewX(-13) translate(13 0)" fill="#f4f3fa" fill-rule="evenodd"><path d="M12 2H48L57 11V41L48 50H37L46 60H31L22 50H10L1 41V12ZM18 13L14 17V35L18 39H39L44 34V18L39 13Z"/><path d="M68 2H81V50H68Z"/><path d="M91 2H108L121 17L137 2H155L130 26L152 50H134L120 34L102 50H84L111 25Z"/></g>''')
# Native UI pictograms do not rely on the host having a symbol font installed.
save('heart',18,16,'<path fill="#ffffff" d="M1 2h2V0h4v2h4V0h4v2h2v6h-2v2h-2v2h-2v2H9v2H8v-2H6v-2H4v-2H2V8H0V2Z"/>')
save('key-player',24,24,path('M12 2L22 12L12 22L2 12Z','#6af1da',1.7) + path('M12 7L17 12L12 17L7 12Z','none',0,1,'#9affdf'))
save('key-qix',24,24,path('M2 12L9 5L14 18Z M6 12L13 3L14 18Z M9 13L18 6L14 18Z M12 13L22 10L14 18Z','#ff8ad0',1.3))
save('key-sparx',24,24,spark(12,12))
save('key-territory',24,24,path('M3 3H21V21H3Z M3 8L8 3M3 14L14 3M3 20L20 3M8 21L21 8M14 21L21 14','#b499ff',1.5))
print('Original arcade artwork generated in', OUT)
