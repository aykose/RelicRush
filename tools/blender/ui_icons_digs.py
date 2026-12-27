import sys
P2=r'C:/Users/alexi/Perso/Projets/RelicRush/tools/blender/ui_icons_v2.py'
src=open(P2,encoding='utf-8').read(); i=src.index("which=sys.argv")
exec(compile(src[:i],P2,'exec'))
OUT=r'C:/Users/alexi/Perso/Projets/RelicRush/assets/ui/icons_v2/fouilles'
PAL.update({'turq':(.10,.55,.52),'turq_l':(.25,.75,.68),'lapis':(.07,.13,.42),'ghost':(.62,.80,.86),'ink':(.05,.03,.04),'sand':(.80,.60,.32),'jackal':(.10,.09,.14)})
S2=dict(metal=.6,rough=.28)
def sword():
    return [poly_prism([(-.2,-.35),(.2,-.35),(.2,1.0),(0,1.35),(-.2,1.0)],.2,'steel',bevel=.06,**S2),box((.07,.24,1.2),(0,0,.32),'cream',bevel=.02),box((1.05,.34,.24),(0,0,-.42),'gold',bevel=.08,**G),sph(.15,(0,-.2,-.42),'red',rough=.2),cyl(.12,.5,(0,0,-.75),'red_d',v=20,bevel=.03),sph(.2,(0,0,-1.08),'gold',**G)]
def khopesh():
    out=[];inn=[]
    for k in range(19):
        a=R(-120+k*11.5); out.append((.12+.72*math.cos(a),.62+.72*math.sin(a)))
    for k in range(18,-1,-1):
        a=R(-120+k*11.5); inn.append((.02+.42*math.cos(a),.66+.44*math.sin(a)))
    blade=poly_prism(out+inn,.2,'gold_l',bevel=.05,**G)
    return [blade,box((.24,.22,.62),(-.27,0,-.22),'gold_l',bevel=.05,**G),box((.62,.34,.2),(-.27,0,-.55),'turq',bevel=.06),cyl(.13,.62,(-.27,0,-.92),'lapis',v=20,bevel=.03),tor(.13,.04,(-.27,0,-.8),'gold',**G),tor(.13,.04,(-.27,0,-1.02),'gold',**G),sph(.19,(-.27,0,-1.26),'gold',**G)]
def _boot(c,trim):
    o=[poly_prism([(-.55,1.0),(.18,1.0),(.2,.05),(.95,-.18),(1.08,-.5),(-.6,-.5)],.62,c,bevel=.14),poly_prism([(-.66,-.46),(1.14,-.46),(1.1,-.72),(-.62,-.72)],.68,trim,bevel=.07),box((.92,.74,.24),(-.18,0,.92),trim,bevel=.08)]
    return o
def _wing(c,x,z):
    r=[]
    for k,(l,t) in enumerate(((1.0,28),(.8,12),(.58,-6))):
        w=poly_prism([(0,.13),(-l,.2),(-l-.12,.02),(-l*.8,-.12),(0,-.13)],.14,c,bevel=.05); w.location=(x,-.42-k*.03,z-k*.24); w.rotation_euler=(0,R(t),0); r.append(w)
    return r
def boot(): return _boot('red','gold')+_wing('cream',-.1,.42)
def sandal(): return _boot('turq','gold')+_wing('gold_l',-.1,.42)
def ghost():
    pts=[(math.cos(R(a))*.8,.2+math.sin(R(a))*.8) for a in range(0,181,12)]+[(-.86,-.8),(-.58,-1.08),(-.3,-.78),(0,-1.1),(.3,-.78),(.58,-1.08),(.86,-.8)]
    o=[poly_prism(pts,.7,'ghost',bevel=.16,rough=.35)]
    for s in(-1,1):
        o.append(sph(.15,(s*.29,-.36,.28),'ink',scale=(1,.5,1.3),rough=.2)); o.append(sph(.05,(s*.29+.05,-.45,.36),'cream'))
        b=poly_prism([(0,0),(s*.34,.2),(s*.34,-.2)],.14,'red',bevel=.04); b.location=(0,-.42,-.32); o.append(b)
    m=tor(.27,.045,(.29,-.42,.28),'gold',rot=E,**G); o+=[m,sph(.1,(0,-.48,-.32),'gold',**G)]
    o+=[cyl(.86,.12,(0,0,.86),'ink',v=40,bevel=.04,rough=.3),cyl(.54,.7,(0,0,1.2),'ink',v=40,bevel=.05,rough=.3),cyl(.56,.18,(0,0,1.0),'red',v=40,bevel=.02)]
    return o
def anubis():
    o=[poly_prism([(-.62,-.95),(.62,-.95),(.74,.35),(.42,.62),(-.42,.62),(-.74,.35)],.5,'lapis',bevel=.08)]
    for z in(-.75,-.45,-.15,.15): o.append(box((1.42-.1*abs(z-.2),.56,.12),(0,0,z),'gold',bevel=.03,**G))
    for s in(-1,1):
        e=poly_prism([(s*.12,.5),(s*.52,.5),(s*.44,1.55)],.26,'jackal',bevel=.05,rough=.35); o.append(e)
        i=poly_prism([(s*.22,.62),(s*.42,.62),(s*.39,1.25)],.08,'gold',bevel=.02,**G); i.location=(0,-.16,0); o.append(i)
        o.append(sph(.11,(s*.24,-.52,.36),'gold_l',scale=(1.35,.5,.75),metal=.3,rough=.2))
    o+=[sph(.5,(0,-.12,.3),'jackal',scale=(.95,.85,.9),rough=.35),box((.4,.75,.38),(0,-.6,.02),'jackal',bevel=.13,rough=.35),sph(.13,(0,-1.0,.13),'ink',scale=(1.2,.7,.8),rough=.15),box((1.25,.7,.2),(0,0,-.98),'turq',bevel=.06)]
    return o
def painting():
    o=[box((1.7,.12,1.3),(0,0,0),'lapis',bevel=.01),sph(.2,(.4,-.05,.32),'gold_l',scale=(1,.3,1)),poly_prism([(-.8,-.6),(.8,-.6),(.8,-.2),(.3,.02),(-.2,-.25),(-.8,.05)],.08,'turq',bevel=.01)]
    o[-1].location=(0,-.07,0)
    h=poly_prism([(-.8,-.62),(.8,-.62),(.8,-.38),(.1,-.3),(-.8,-.42)],.08,'cream',bevel=.01); h.location=(0,-.11,0); o.append(h)
    for z in(-.76,.76): o.append(box((2.15,.34,.27),(0,-.06,z),'gold',bevel=.08,**G))
    for x in(-.96,.96): o.append(box((.27,.34,1.75),(x,-.06,0),'gold',bevel=.08,**G))
    for x in(-.96,.96):
        for z in(-.76,.76): o.append(sph(.23,(x,-.14,z),'gold_l',**G))
    return o
def sarco():
    out=[(-.3,1.35),(.3,1.35),(.52,1.0),(.5,.72),(.82,.4),(.5,-1.2),(-.5,-1.2),(-.82,.4),(-.5,.72),(-.52,1.0)]
    o=[poly_prism(out,.55,'gold',bevel=.1,**G),poly_prism([(x*.86,z*.93) for x,z in out],.2,'lapis',bevel=.05)]
    o[-1].location=(0,-.27,0)
    o+=[sph(.34,(0,-.36,.95),'gold_l',scale=(.95,.55,1.1),**G)]
    for s in(-1,1):
        o.append(sph(.055,(s*.12,-.56,1.0),'ink',scale=(1.5,.6,.8)))
        a=box((.78,.16,.16),(s*.14,-.44,.28),'gold_l',bevel=.05,**G); a.rotation_euler=(0,R(s*32),0); o.append(a)
    o.append(box((.12,.14,.3),(0,-.52,.62),'turq',bevel=.04))
    for z,c in((-.1,'gold'),(-.38,'turq_l'),(-.66,'gold'),(-.94,'turq_l')): o.append(box((1.0+z*.12,.2,.13),(0,-.36,z),c,bevel=.03))
    return o
def heart():
    p=[]
    for k in range(48):
        t=2*math.pi*k/48; p.append((16*math.sin(t)**3/15,(13*math.cos(t)-5*math.cos(2*t)-2*math.cos(3*t)-math.cos(4*t))/15))
    return [poly_prism(p,.5,(.80,.09,.13),bevel=.16),sph(.16,(-.5,-.33,.42),'cream',scale=(1.2,.4,.8))]
L={'sword':(sword,(0,40,-14)),'khopesh':(khopesh,(0,28,-14)),'boot':(boot,(0,0,-18)),'sandal':(sandal,(0,0,-18)),'ghost':(ghost,(0,0,-12)),'anubis':(anubis,(0,0,-18)),'painting':(painting,(0,0,-18)),'sarco':(sarco,(0,12,-18)),'heart':(heart,(0,0,-14))}
exec(compile(src[i:],P2,'exec'))
