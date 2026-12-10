"""Original Wakewright lettering, electric boat shuttles, and loom diagram.
All shapes originate here, not in reference images. Standard library only.
"""
from pathlib import Path
from xml.etree import ElementTree as ET

OUT = Path(__file__).resolve().parents[1] / 'assets/art'

def save(name, w, h, body):
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">\n{body}\n</svg>\n'
    ET.fromstring(svg)
    (OUT / f'{name}.svg').write_text(svg)

def path(d, fill='none', stroke='none', w=1, a=1):
    return f'<path d="{d}" fill="{fill}" stroke="{stroke}" stroke-width="{w}" opacity="{a}" stroke-linejoin="round" stroke-linecap="round"/>\n'

def rect(x,y,w,h,ink,a=1):
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{ink}" opacity="{a}"/>\n'

def dot(x,y,r,ink,a=1):
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{ink}" opacity="{a}"/>\n'

# Slit terminals and squared counters, with custom spacing for the cabinet header.
glyphs = {
 'W': (56,'M0 0H10L14 29L23 8H32L37 29L46 0H56L41 43H31L26 23L17 43H6Z'),
 'A': (43,'M0 43L16 0H31L45 43H34L31 34H14L10 43ZM17 25H28L23 9Z'),
 'K': (42,'M2 0H12V18L30 0H43L23 21L44 43H30L12 24V43H2Z'),
 'E': (36,'M2 0H37V9H12V17H33V25H12V34H37V43H2Z'),
 'R': (42,'M2 0H33L41 8V21L33 28H30L43 43H30L18 29H12V43H2ZM12 9V20H28L31 17V12L28 9Z'),
 'I': (13,'M2 0H12V43H2Z'),
 'G': (43,'M11 0H36L42 6V13H32L29 9H16L12 13V30L16 34H31V26H22V18H42V43H11L2 34V9Z'),
 'H': (42,'M2 0H12V17H31V0H41V43H31V26H12V43H2Z'),
 'T': (40,'M0 0H40V9H25V43H15V9H0Z'),
}
x=0; letters=''
for ch in 'WAKEWRIGHT':
    advance, d=glyphs[ch]; letters+=f'<path transform="translate({x} 0)" d="{d}"/>'; x+=advance+3
save('wordmark',x+12,49,'<g fill="#f0f5ef" fill-rule="evenodd" transform="translate(9 3) skewX(-10)">'+letters+'</g>')

# A real bobbin opening, two independent runners, copper windings and an eye at
# the tip. A short, notched double-prong with an offset spindle denotes the rival.
def shuttle(rival=False):
    light = '#ffdfa1' if rival else '#c7fff0'
    mid = '#fb995d' if rival else '#68e3cc'
    dark = '#90485b' if rival else '#227783'
    deep = '#462e48' if rival else '#16424c'
    bot = '#251f34' if rival else '#102733'
    s = path('M15 64L-1 46L53 27L137 20L188 34L233 59L243 66L195 86L106 105L49 97Z','#020b13',a=.66)
    # An undercut below the highlights makes the two rails read in perspective.
    s+=path('M8 51L53 30L131 18L191 31L238 58V69L190 88L103 103L44 93L12 76L20 63Z',bot,dark,1.2)
    s+=path('M15 69L51 77L99 84L176 74L236 58L224 73L184 88L103 99L46 90Z',deep)
    s+=path('M27 70L75 81L110 84L187 69L218 56L180 43L127 31L67 39L32 52Z','#101b28',dark,1.7)
    s+=path('M4 41L49 20L114 12L149 16L171 28L138 32L61 36L23 49Z',dark)
    s+=path('M4 41L47 17L111 9L144 12L157 18L131 23L63 27L19 43Z',light)
    s+=path('M16 45L60 29L130 23L152 18L148 24L132 29L55 36Z',mid)
    s+=path('M31 43L65 35L133 28L167 24L192 34L226 52L189 47L142 35L75 42L48 53Z',dark)
    s+=path('M40 38L72 31L137 24L161 21L197 34L231 52L206 50L147 32L80 37L54 45Z',mid)
    s+=path('M68 32L135 25L161 22L189 33M193 35L220 48',stroke=light,w=1.7)
    # Core/axle sits beneath the armature (not painted onto the hull).
    s+=path('M54 57L169 49',stroke='#b19670',w=7)
    s+=path('M62 58L172 50',stroke='#e7d8af',w=2)
    s+=path('M82 42L133 39L145 44L150 53L147 65L138 70L86 74L76 66L74 55Z','#6c4d55', '#2c2634',2)
    for i in range(17):
        bx=79+i*3.7; by=56-i*.27
        s+=path(f'M{bx:.1f} {by-12:.1f}q7 2 8 12t-3 14',stroke='#ffcb8b' if i%4<2 else '#b78077',w=2)
    s+=path('M75 46L80 41L85 43L78 52L78 63L85 72L79 73L72 65L71 54Z',dark,light,.8)
    s+=path('M141 40L148 42L154 51L152 62L146 69L140 68L146 59L146 50Z',deep,mid,1.2)
    # Lower runner has a stepped tail and a bright glancing chamfer.
    s+=path('M7 74L19 65L54 68L88 77L144 73L194 59L226 53L240 59L224 68L178 82L111 94L69 94L37 86Z',mid)
    s+=path('M7 74L25 69L53 72L90 81L145 77L196 63L227 55L237 59L178 78L111 89L72 90L35 82Z',light)
    s+=path('M10 77L36 84L73 92L112 91L172 81L191 78L179 86L112 98L69 97L33 88Z',dark)
    s+=path('M13 54L31 45L59 42L78 43L66 50L51 63L28 62L16 69L8 63Z',mid)
    s+=path('M25 53L46 45L64 45L52 52L30 58Z',light)
    s+=path('M18 58L32 60L49 55L37 65L22 64L12 69Z',deep)
    s+=path('M158 37L181 39L214 49L235 49L246 56L238 60L209 58L184 51L161 51L151 46Z',mid)
    if rival:
        s+=path('M189 41L219 42L250 48L223 51L201 48Z',light)
        s+=path('M192 65L218 61L247 62L228 70L205 73Z',light)
    else:
        s+=path('M171 38L185 39L213 47L236 48L247 55L224 53L182 44Z',light)
    s+=path('M172 49L180 47L196 49L185 52Z','#fff2b9')
    for bx,by in [(41,27),(123,20),(160,28),(206,47),(51,79),(119,84),(171,74)]:
        s+=dot(bx,by,1.45,deep)+dot(bx-.4,by-.5,.55,'#effff3')
    for i in range(5): s+=path(f'M{56+4*i} {20-i*.55}l4 -1',stroke=dark,w=1)
    for i in range(4): s+=path(f'M{65+5*i} {83+i*.42}l4 -2',stroke=dark,w=1.2)
    return s

mint=shuttle(); ember=shuttle(True)
save('shuttle',254,114,mint);save('rival',254,114,ember)
save('key-shuttle',24,24,path('M2 7L15 5L23 12L14 18L2 17L6 12Z','#63ead3')+path('M7 10L15 9L17 12L13 14H7L9 12Z','#14383d'))
save('key-rival',24,24,path('M2 5L12 6L23 10L16 12L23 14L12 18L2 19L6 12Z','#ffad7c')+path('M7 10L14 12L7 14Z','#402e32'))
save('key-wake',24,24,path('M2 15H9V8H22',stroke='#baffdf',w=1.8)+path('M3 20h3m3 0h5v-7h8',stroke='#ffad7c',w=1.6))
save('key-weave',24,24,rect(3,3,18,18,'#16363d')+path('M3 3H21V21H3Z M3 9H21M3 15H21M8 3V10M8 12V21M15 3V14M15 16V21',stroke='#7be0c6',w=1.3))

# Registration plate. The fine grid is the real 96 x 44 driving lattice.
# Darker thin guides let the bright rails and hazardous double strand dominate.
plate = ('<defs><radialGradient id="glass"><stop stop-color="#162630"/>'
         '<stop offset="1" stop-color="#101923"/></radialGradient></defs>\n')
plate+=rect(0,0,1000,480,'#0b1019')+rect(22,19,956,442,'url(#glass)')
for col in range(97):
    x=22+956*col/96
    plate+=path(f'M{x:.2f} 19V461',stroke='#799ba6',w=.8 if col%4==0 else .55,a=.20 if col%4==0 else .10)
    tick=5 if col%8==0 else (3 if col%2==0 else 1.5)
    plate+=path(f'M{x:.2f} 11v-{tick}M{x:.2f} 469v{tick}',stroke='#82a1a5',w=.9,a=.49)
for row in range(45):
    y=19+442*row/44
    plate+=path(f'M22 {y:.2f}H978',stroke='#729099',w=.8 if row%4==0 else .6,a=.20 if row%4==0 else .10)
    tick=5 if row%8==0 else (3 if row%2==0 else 1.5)
    plate+=path(f'M14 {y:.2f}h-{tick}M986 {y:.2f}h{tick}',stroke='#82a1a5',w=.9,a=.49)
    if row%8==4:
        for col in range(4,96,8):
            x=22+956*col/96
            plate+=path(f'M{x-2:.2f} {y:.2f}h4M{x:.2f} {y-2:.2f}v4',stroke='#82a3ad',w=.9,a=.38)
plate+=path('M22 19H978V461H22Z',stroke='#49d9c6',w=5,a=.06)+path('M22 19H978V461H22Z',stroke='#70bdb2',w=1.35,a=.9)
for x,dx in [(22,1),(978,-1)]:
    for y,dy in [(19,1),(461,-1)]:plate+=path(f'M{x+dx*13} {y}H{x}v{dy*13}',stroke='#9cf2d9',w=2)
save('loom-field',1000,480,plate)
# Explicitly clip the warp/weft fibers to this stepped bank (SVG pattern fills
# and clipPaths differ across Godot's and the browser's vector backends).
territory=[(22,290),(120,290),(120,333),(241,333),(241,398),(350,398),(350,461),(22,461)]
shape='M'+'L'.join(f'{x} {y}' for x,y in territory)+'Z'
s=path(shape,'#14343d')
for x0,x1,top in [(22,120,290),(120,241,333),(241,350,398)]:
    for y in range(top+3,461,6):
        s+=path(f'M{x0} {y}H{x1}',stroke='#63cfbc',w=.7,a=.38)
    for x in range(x0+3,x1,6):
        s+=path(f'M{x} {top}V461',stroke='#65dfc8',w=.9,a=.27)
        for y in range(top+4+((x-x0)//6%2)*6,458,12): s+=path(f'M{x-2} {y}h4',stroke='#6ad1bc',w=1.1,a=.41)
s+=path(shape,stroke='#23e9c5',w=7,a=.08)+path(shape,stroke='#64e4cb',w=1.6)
# A small indicator at the latch makes the illustration's origin readable.
s+=dot(120,312,12,'#66ead3',.07)+dot(120,312,6,'#173c40')+path('M120 306l6 6-6 6-6-6Z','#b5ffeb')
# Mint tracer sweeps up and around an angular shoulder into the large shuttle.
# 20 filaments countertwist around one another, narrowing at the bobbin eye.
for i in range(22):
    t=i/21; spread=(t-.5)*30
    d=(f'M120 {312+spread*.16:.2f}H{257+spread:.2f}L{282+spread:.2f} {287+spread*.16:.2f}V{249-spread:.2f}'
       f'Q{282+spread:.2f} {233-spread:.2f} {304+spread:.2f} {227-spread:.2f}'
       f'C{360+spread:.2f} {214-spread*2.1:.2f} {403-spread:.2f} {238+spread*2.2:.2f} {448+spread*.35:.2f} {217+spread*.25:.2f}'
       f'S{487+spread*.8:.2f} {203-spread*1.15:.2f} 522 {206+spread*.05:.2f}')
    col=f'#{round(68+94*t):02x}{round(193+52*t):02x}{round(207-18*t):02x}'
    s+=path(d,stroke=col,w=3.8,a=.045)+path(d,stroke=col,w=1.14,a=.83)
# Rival route, an angular double strand with visible fading gaps at its tail.
for off in [-2.5,2.5]:
    d=f'M{883+off} 100V{246+off}L{863+off} {266+off}H{756+off}L{742+off} {280+off}V{330+off}H682'
    s+=path(d,stroke='#ff9369',w=9,a=.06)+path(d,stroke='#f1a37b',w=1.55,a=.76)
for i in range(9):
    s+=rect(877,98+i*9,12,4,'#111923',max(.03,.95-i*.11))
# Leader lines and machine registration marks are not collisions.
s+=path('M650 135l17-31h59M537 269l-14 24h-40M682 358l-16 25h-57',stroke='#94becc',w=.95,a=.63)
for x,y in [(667,104),(523,293),(666,383)]:s+=dot(x,y,2,'#b8d7d5',.7)
for x in [448,806]:
    for y in [97,269]:
        dx=9 if x==448 else -9;dy=9 if y==97 else -9
        s+=path(f'M{x+dx} {y}h{-dx}v{dy}',stroke='#7ebbb4',w=1,a=.55)
s+=f'<g transform="translate(637 179) rotate(-13) scale(1.07) translate(-127 -57)">{mint}</g>'
s+=f'<g transform="translate(630 333) rotate(172) scale(.49) translate(-127 -57)">{ember}</g>'
save('loom-attract',1000,480,s)
print('Wakewright lettering and loom artwork rebuilt.')
