import bpy, math, os, sys
from mathutils import Vector
P=r'C:/Users/alexi/Perso/Projets/RelicRush/tools/blender/ui_icons.py'
exec(compile(open(P,encoding='utf-8').read(),P,'exec'))
OUT=r'C:/Users/alexi/Perso/Projets/RelicRush/assets/ui/icons_v2' # lancer : blender -b --factory-startup -P ui_icons_v2.py -- coin bag ...
R=math.radians
PAL.update({'gold':(0.93,0.66,0.20),'gold_d':(0.66,0.38,0.09),'gold_l':(1.0,0.86,0.48),'red':(0.62,0.10,0.16),'red_d':(0.38,0.05,0.10),
 'blue':(0.13,0.26,0.50),'blue_l':(0.28,0.48,0.74),'green':(0.20,0.46,0.31),'green_d':(0.10,0.27,0.19),'wood':(0.56,0.32,0.16),'wood_d':(0.33,0.17,0.08),
 'cream':(0.96,0.89,0.73),'orange':(0.80,0.40,0.18),'steel':(0.66,0.70,0.78),'leather':(0.62,0.34,0.16),'leather_l':(0.74,0.45,0.23)})
G=dict(metal=0.75,rough=0.28)
def ry(o,a): o.rotation_euler[1]+=a; return o
def coin():
    e=(R(90),0,0)
    o=[cyl(1.0,.3,color='gold',v=64,rot=e,bevel=.07,**G),tor(.84,.075,(0,-.16,0),'gold_l',rot=e,**G),cyl(.74,.04,(0,-.15,0),'gold_d',v=64,rot=e,bevel=.01,**G)]
    # fronton de musée : l'emblème du jeu
    o.append(poly_prism([(-.5,.16),(.5,.16),(0,.5)],.12,'gold_l',bevel=.03,**G)); o[-1].location=(0,-.2,0)
    for x in(-.33,0,.33): o.append(box((.15,.12,.42),(x,-.2,-.1),'gold_l',bevel=.03,**G))
    o.append(box((1.0,.12,.13),(0,-.2,-.38),'gold_l',bevel=.03,**G)); return o
def bag():
    o=[box((1.7,.75,1.25),(0,0,-.15),'leather',bevel=.2),box((1.78,.86,.72),(0,-.03,.22),'leather_l',bevel=.2),
       box((.26,.1,.62),(0,-.48,-.02),'wood_d',bevel=.05),box((.42,.12,.34),(0,-.52,-.16),'gold',bevel=.06,**G)]
    o.append(tor(.5,.085,(0,0,.58),'wood_d',rot=(R(90),0,0)))
    for x in(-.7,.7): o.append(sph(.08,(x,-.42,-.55),'gold',**G))
    return o
def pick():
    o=[cyl(.115,2.1,(0,0,-.1),'wood',v=20,bevel=.04),cyl(.15,.3,(0,0,-1.05),'wood_d',v=20,bevel=.05)]
    pts=[]
    for i in range(25):
        a=R(150-120*i/24); pts.append((1.5*math.cos(a),1.5*math.sin(a)-.72))
    for i in range(25):
        a=R(36+108*i/24); pts.append((1.5*math.cos(a)*.93,1.18*math.sin(a)-.66))
    h=poly_prism(pts,.3,'steel',bevel=.06,metal=.6,rough=.3); o.append(h)
    o.append(box((.44,.42,.42),(0,0,.66),'gold',bevel=.08,**G))
    return o
def museum():
    o=[box((2.1,1.1,.2),(0,0,-.8),'cream',bevel=.05),box((1.9,1.0,.16),(0,0,-.62),'cream',bevel=.04),box((1.5,.6,1.0),(0,.1,-.05),'red',bevel=.03)]
    for x in(-.72,-.25,.25,.72): o.append(cyl(.13,1.0,(x,-.36,-.05),'cream',v=20,bevel=.03))
    o.append(box((1.95,1.05,.18),(0,0,.52),'gold',bevel=.04,**G))
    r=poly_prism([(-1.05,.6),(1.05,.6),(0,1.2)],1.0,'cream',bevel=.05); o.append(r)
    o.append(cyl(.16,.1,(0,-.52,.8),'gold',v=24,rot=(R(90),0,0),bevel=.03,**G)); return o
def friends():
    o=[]
    for x,y,c,s in((-.5,.25,'blue',.92),(.45,-.2,'red',1.0)):
        o+= [sph(.42*s,(x,y,.55),'cream'),sph(.62*s,(x,y,-.45),c,scale=(1,.75,.95)),tor(.3*s,.07,(x,y,.12),'gold',**G)]
    return o
def chest():
    o=[box((1.8,1.15,.85),(0,0,-.3),'wood',bevel=.08),cyl(.57,1.8,(0,0,.14),'red',v=32,rot=(0,R(90),0),bevel=.05)]
    for x in(-.68,.68): o+= [box((.2,1.24,.92),(x,0,-.3),'gold',bevel=.05,**G),cyl(.63,.2,(x,0,.14),'gold',v=32,rot=(0,R(90),0),bevel=.04,**G)]
    o+= [box((1.84,1.2,.14),(0,0,.12),'gold',bevel=.04,**G),box((.42,.16,.46),(0,-.62,.02),'gold_l',bevel=.07,**G),cyl(.07,.1,(0,-.7,.04),'wood_d',v=16,rot=(R(90),0,0),bevel=.01)]; return o
def rebirth():
    o=[]
    for a0,c in((20,'gold'),(200,'gold')):
        p=[(math.cos(R(a0+i*5.2))*.95,math.sin(R(a0+i*5.2))*.95) for i in range(24)]+[(math.cos(R(a0+i*5.2))*.6,math.sin(R(a0+i*5.2))*.6) for i in range(23,-1,-1)]
        o.append(poly_prism(p,.3,c,bevel=.06,**G))
        a=a0+23*5.2; m=.775
        def q(r,b): return(math.cos(R(b))*r,math.sin(R(b))*r)
        o.append(poly_prism([q(1.25,a-2),q(.775,a+38),q(.3,a-2)],.32,c,bevel=.06,**G))
    o.append(poly_prism(_star_pts(.42,.2),.3,'red',bevel=.05)); return o
def amphora():
    o=[sph(.72,(0,0,0),'orange',scale=(1,1,1.12)),cyl(.27,.55,(0,0,.92),'orange',v=32,bevel=.03),tor(.31,.09,(0,0,1.2),'wood_d'),tor(.68,.06,(0,0,.28),'wood_d'),tor(.66,.06,(0,0,-.28),'wood_d'),cyl(.36,.22,(0,0,-.85),'wood_d',v=32,bevel=.05)]
    for x in(-.52,.52): o.append(tor(.3,.075,(x,0,.72),'wood_d',rot=(R(90),0,0)))
    for i in range(12):
        a=i*math.pi/6; o.append(box((.13,.06,.13),(math.cos(a)*.73,math.sin(a)*.73,0),'gold_l',bevel=.01)); o[-1].rotation_euler=(0,R(45),a+math.pi/2)
    return o
def scarab():
    e=(R(90),0,0)
    o=[sph(.72,(0,0,-.12),'blue_l',scale=(.9,.45,1.05)),sph(.4,(0,-.02,.68),'blue',scale=(1,.6,.7)),box((.07,.1,1.25),(0,-.32,-.15),'gold',bevel=.02,**G),box((1.2,.12,.1),(0,-.27,.42),'gold',bevel=.03,**G),sph(.24,(0,0,1.1),'gold',**G)]
    for s in(-1,1):
        w=poly_prism([(s*.45,.35),(s*1.35,.75),(s*1.3,.2),(s*1.0,-.15),(s*.55,-.25)],.16,'gold',bevel=.05,**G); w.location=(0,.1,0); o.append(w)
        o.append(box((.12,.14,.55),(s*.45,0,-.85),'wood_d',bevel=.04)); 
    return o
def brush():
    o=[cyl(.15,1.1,(0,0,.55),'red',v=24,bevel=.05),cyl(.2,.3,(0,0,-.1),'gold',v=24,bevel=.04,**G),box((.62,.36,.62),(0,0,-.52),'cream',bevel=.1),box((.6,.34,.12),(0,0,-.24),'leather_l',bevel=.03),sph(.16,(0,0,1.12),'gold',**G)]
    return o
def lock():
    o=[box((1.4,.65,1.1),(0,0,-.35),'gold',bevel=.14,**G),tor(.46,.13,(0,0,.3),'steel',rot=(R(90),0,0),metal=.6,rough=.3),cyl(.17,.1,(0,-.33,-.25),'wood_d',v=24,rot=(R(90),0,0),bevel=.02),box((.13,.1,.4),(0,-.33,-.48),'wood_d',bevel=.03)]; return o
def gangue():
    # relique encore prise dans la roche : bloc taillé, fissures d'or qui brillent
    import random; random.seed(4)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2,radius=1.0); a=bpy.context.object
    for v in a.data.vertices: v.co*=random.uniform(.84,1.1)
    finish(a,(.42,.32,.27),bevel=.03,rough=.8,smooth=False); a.scale=(1,.85,.92); o=[a]
    for x,z,h,t in((-.25,.72,.62,-14),(.18,.8,.8,8),(.52,.55,.5,30)):
        c=cone(.2,.0,h,(x,-.25,z+.1),'gold_l',v=6,bevel=.02,**G); c.rotation_euler=(0,R(t),0); o.append(c)
    for x,z in((-.62,-.1),(.45,-.35),(.05,.1)): o.append(sph(.13,(x,-.78,z),'gold',**G))
    return o
def xx():
    a=box((.42,.34,1.9),(0,0,0),'cream',bevel=.12); a.rotation_euler=(0,R(45),0); b=box((.42,.34,1.9),(0,0,0),'cream',bevel=.12); b.rotation_euler=(0,R(-45),0); return[a,b]
E=(R(90),0,0) # disque ou anneau tourné vers la caméra
def gift():
    o=[box((1.5,1.3,1.05),(0,0,-.35),'red',bevel=.1),box((1.72,1.5,.36),(0,0,.32),'red',bevel=.1)]
    o+=[box((.34,1.36,1.1),(0,0,-.35),'gold',bevel=.04,**G),box((1.56,.34,1.1),(0,0,-.35),'gold',bevel=.04,**G),box((.36,1.56,.42),(0,0,.32),'gold',bevel=.04,**G),box((1.78,.36,.42),(0,0,.32),'gold',bevel=.04,**G)]
    for s in(-1,1):
        b=tor(.27,.12,(s*.33,0,.78),'gold_l',rot=E,**G); b.scale=(1.25,1,.85); b.rotation_euler=(R(90),R(s*-22),0); o.append(b)
    o.append(sph(.19,(0,-.05,.68),'gold_l',**G)); return o
def crown():
    pts=[(-.95,-.45),(.95,-.45),(1.15,.62),(.55,.12),(0,.95),(-.55,.12),(-1.15,.62)]
    o=[poly_prism(pts,.55,'gold',bevel=.09,**G),box((2.06,.72,.32),(0,0,-.55),'gold_l',bevel=.09,**G)]
    for x,z,c in((-1.15,.72,'red'),(0,1.06,'red'),(1.15,.72,'red')): o.append(sph(.17,(x,0,z),c,rough=.2))
    for x,c in((-.6,'blue_l'),(0,'red'),(.6,'blue_l')): o.append(sph(.14,(x,-.36,-.55),c,rough=.2))
    return o
def flask():
    o=[sph(.82,(0,0,-.3),'green',rough=.15),cyl(.27,.75,(0,0,.62),'cream',bevel=.04,rough=.2),tor(.29,.09,(0,0,.92),'gold',**G),tor(.3,.08,(0,0,.38),'gold',**G),cyl(.23,.34,(0,0,1.12),'wood',bevel=.06)]
    for x,z,r in((-.28,-.12,.12),(.22,-.42,.09),(.02,.08,.07)): o.append(sph(r,(x,-.72,z),'gold_l',rough=.3))
    return o
def star():
    a=poly_prism(_star_pts(1.12,.56),.42,'gold',bevel=.12,**G); b=poly_prism(_star_pts(.68,.34),.14,'gold_l',bevel=.05,**G); b.location=(0,-.24,0); return[a,b]
def bolt():
    return[poly_prism([(.28,1.15),(-.72,-.12),(-.1,-.12),(-.36,-1.15),(.74,.22),(.1,.22),(.62,1.15)],.44,'gold',bevel=.09,**G)]
def book():
    o=[box((1.5,.5,1.9),(0,0,0),'red',bevel=.1),box((1.42,.36,1.74),(.1,0,0),'cream',bevel=.03),box((.3,.54,1.92),(-.68,0,0),'red_d',bevel=.1)]
    for z in(-.6,.6): o.append(box((.34,.58,.14),(-.68,0,z),'gold',bevel=.03,**G))
    for x in(.62,):
        for z in(-.82,.82): o.append(box((.3,.56,.3),(x,0,z),'gold',bevel=.05,**G))
    # amphore dorée sur la couverture
    o+=[sph(.32,(.05,-.27,-.08),'gold_l',scale=(1,.35,1.1),**G),box((.2,.14,.3),(.05,-.28,.32),'gold_l',bevel=.03,**G),box((.36,.16,.09),(.05,-.28,.48),'gold_l',bevel=.03,**G),box((.3,.14,.1),(.05,-.28,-.45),'gold_l',bevel=.03,**G)]
    return o
def gem():
    k=dict(bevel=.025,rough=.12,smooth=False)
    PAL.update({'gem':(.44,.20,.60),'gem_l':(.62,.36,.78)})
    o=[cone(.06,1.05,1.15,(0,0,-.45),'gem',v=8,**k),cone(1.05,.62,.42,(0,0,.33),'gem_l',v=8,**k)]
    for x in o: x.scale=(1,.7,1)
    return o
def frame():
    # vitrine de musée : socle, montants dorés, relique dedans
    o=[box((1.5,1.1,.5),(0,0,-.95),'red',bevel=.07),box((1.66,1.26,.14),(0,0,-.66),'gold',bevel=.04,**G),box((1.66,1.26,.14),(0,0,-1.2),'gold',bevel=.04,**G),box((1.6,1.2,.18),(0,0,1.05),'gold',bevel=.05,**G),box((1.3,.06,1.6),(0,.5,.2),'blue_l',bevel=.01)]
    for x in(-.7,.7):
        for y in(-.5,.5): o.append(box((.12,.12,1.7),(x,y,.2),'gold',bevel=.03,**G))
    o+=[sph(.38,(0,-.05,.05),'orange',scale=(1,1,1.1)),cyl(.15,.32,(0,-.05,.5),'orange',bevel=.02),tor(.18,.055,(0,-.05,.66),'wood_d'),cyl(.22,.16,(0,-.05,-.42),'wood_d',bevel=.03)]
    return o
def bell():
    pts=[(-.92,.8),(0,1.0),(.92,.8),(.92,0),(.72,-.55),(0,-1.15),(-.72,-.55),(-.92,0)]
    o=[poly_prism(pts,.36,'gold',bevel=.08,**G)]
    i=poly_prism([(x*.78,z*.78) for x,z in pts],.14,'blue',bevel=.04); i.location=(0,-.2,0); o.append(i)
    s=poly_prism(_star_pts(.46,.22),.14,'gold_l',bevel=.04,**G); s.location=(0,-.3,.05); o.append(s); return o
def check():
    return[poly_prism([(-1.05,-.02),(-.66,.38),(-.26,-.06),(.7,.92),(1.08,.52),(-.26,-.86)],.42,(.26,.60,.36),bevel=.11)]
def _arrow(c): return[poly_prism([(0,1.1),(-1.0,.08),(-.42,.08),(-.42,-1.0),(.42,-1.0),(.42,.08),(1.0,.08)],.44,c,bevel=.11)]
def arrow_up(): return _arrow((.26,.60,.36))
def arrow_white(): return _arrow('cream')
def question():
    bpy.ops.object.text_add(); t=bpy.context.object; t.data.body='?'; t.data.align_x='CENTER'; t.data.size=2.5; t.data.extrude=.2; t.data.offset=.015; t.data.bevel_depth=.06; t.data.bevel_resolution=3
    bpy.ops.object.convert(target='MESH'); t=bpy.context.object; t.rotation_euler=E; bpy.ops.object.transform_apply(rotation=True); finish(t,'gold',bevel=0,**G); return[t]
def ticket():
    p=[(-1.2,.62),(1.2,.62),(1.2,.22),(1.0,.1),(1.0,-.1),(1.2,-.22),(1.2,-.62),(-1.2,-.62),(-1.2,-.22),(-1.0,-.1),(-1.0,.1),(-1.2,.22)]
    a=poly_prism(p,.24,'red',bevel=.05); b=poly_prism([(x*.86,z*.72) for x,z in p],.1,'gold',bevel=.02,**G); b.location=(0,-.14,0); s=poly_prism(_star_pts(.36,.17),.1,'red',bevel=.02); s.location=(0,-.22,0); return[a,b,s]
def net():
    o=[tor(.72,.11,(0,0,.45),'gold',rot=E,**G),cyl(.12,1.25,(0,0,-.85),'wood',bevel=.04),cyl(.16,.26,(0,0,-.32),'gold',bevel=.04,**G)]
    for i in range(-2,3):
        d=i*.26; h=2*math.sqrt(max(.01,.68**2-d*d)); o+= [cyl(.035,h,(d,.03,.45),'cream',v=10,bevel=0),cyl(.035,h,(0,.03,.45+d),'cream',v=10,rot=(0,R(90),0),bevel=0)]
    return o
def person():
    return[sph(.46,(0,0,.6),'cream'),sph(.72,(0,0,-.5),'blue',scale=(1,.75,.95)),tor(.33,.08,(0,0,.1),'gold',**G)]
def chest_choice():
    PAL['red']=(.42,.17,.40); o=chest(); s=poly_prism(_star_pts(.42,.2),.16,'gold_l',bevel=.05,**G); s.location=(0,-.72,.45); PAL['red']=(0.62,0.10,0.16); return o+[s]
L={'coin':(coin,(0,0,-22)),'bag':(bag,(0,0,-22)),'pick':(pick,(0,38,-14)),'museum':(museum,(0,0,-24)),'friends':(friends,(0,0,0)),'chest':(chest,(-6,0,-28)),'rebirth':(rebirth,(0,0,-14)),'amphora':(amphora,(0,0,-15)),'scarab':(scarab,(0,0,-14)),'brush':(brush,(0,34,-15)),'lock':(lock,(0,0,-22)),'gangue':(gangue,(0,0,-14)),'close':(xx,(0,0,-10)),
 'gift':(gift,(0,0,-26)),'crown':(crown,(0,0,-14)),'flask':(flask,(0,12,0)),'star':(star,(0,0,-14)),'bolt':(bolt,(0,0,-16)),'book':(book,(0,8,-24)),'gem':(gem,(0,0,-12)),'frame':(frame,(0,0,-24)),'bell':(bell,(0,0,-16)),'check':(check,(0,0,-12)),'arrow_up':(arrow_up,(0,0,-14)),'arrow_white':(arrow_white,(0,0,-14)),'question':(question,(0,0,-14)),'ticket':(ticket,(0,-14,-12)),'net':(net,(0,26,-10)),'person':(person,(0,0,0)),'chest_choice':(chest_choice,(-6,0,-28))}
which=sys.argv[sys.argv.index('--')+1:]
for n in which:
    fn,rot=L[n]; clear(); setup_scene()
    sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.samples=72; sc.cycles.use_denoising=True; sc.render.threads_mode='FIXED'; sc.render.threads=4
    sc.render.resolution_x=sc.render.resolution_y=384
    for o in list(bpy.data.objects):
        if o.type=='LIGHT': bpy.data.objects.remove(o,do_unlink=True)
    bg=next(x for x in sc.world.node_tree.nodes if x.type=='BACKGROUND'); bg.inputs['Color'].default_value=(1,.86,.68,1); bg.inputs['Strength'].default_value=.55
    def area(loc,e,size,col):
        l=bpy.data.lights.new('Light','AREA'); l.energy=e; l.size=size; l.color=col; ob=bpy.data.objects.new('Light',l); sc.collection.objects.link(ob); ob.location=loc; ob.rotation_euler=(-Vector(loc)).to_track_quat('-Z','Y').to_euler()
    area((-3,-4,4.5),520,2.2,(1,.93,.8)); area((4,-3,1),130,3,(1,.8,.6)); area((2.5,3.5,3.5),420,1.6,(1,.78,.45)); area((0,-5,-3),40,3,(.6,.75,1))
    objs=fn(); root=group(objs,'icon_'+n); root.rotation_euler=[R(a) for a in rot]; bpy.context.view_layer.update()
    pts=[o.matrix_world@Vector(c) for o in objs for c in o.bound_box]
    lo=Vector([min(p[i] for p in pts) for i in range(3)]); hi=Vector([max(p[i] for p in pts) for i in range(3)])
    root.location-=(lo+hi)/2; cam=sc.camera; cam.location=(0,-6,2.0); cam.rotation_euler=(-cam.location).to_track_quat('-Z','Y').to_euler(); cam.data.ortho_scale=max(hi.x-lo.x,hi.z-lo.z)*1.2+.12
    sc.render.filepath=OUT+'/'+n+'.png'; bpy.ops.render.render(write_still=True)
