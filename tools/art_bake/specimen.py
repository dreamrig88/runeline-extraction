"""Blender 5.3 | Runeline. Pass the pilot folder, StudioKit root, then one or more IDs."""
import bpy, bmesh, sys, json, math, time
from pathlib import Path
from math import pi, tau, sin, cos, radians
from mathutils import Vector as V, Matrix
from bpy_extras.object_utils import world_to_camera_view

out, kit, *ids = sys.argv[sys.argv.index("--")+1:]
reuse_ao='--retain-ao' in ids
if reuse_ao:
    ids.remove('--retain-ao')
out, kit = Path(out).resolve(), Path(kit).resolve()
for sub in ('bakes','source','audit'):
    (out / sub).mkdir(exist_ok=True)
prefs = bpy.context.preferences.addons['cycles'].preferences
prefs.compute_device_type = 'OPTIX'
prefs.refresh_devices()
for d in prefs.devices:
    d.use = d.type == 'OPTIX' and '5060' in d.name
gpu = [(d.name,d.type) for d in prefs.devices if d.use]
assert gpu and bpy.app.version[:2] == (5,3)
bpy.context.preferences.filepaths.save_version = 0
X,Y,Z = V((1,0,0)), V((0,1,0)), V((0,0,1))
PAPER = 'vfx_textures/overlays/Texturelabs/Texturelabs_Paper_131L.jpg'
GRAIN = 'vfx_textures/particles/GoldSand/textures/Texturelabs_Metal_247L.jpg'
FIBRE = 'vfx_textures/overlays/Texturelabs/Texturelabs_Paper_123L.jpg'

def srgb(c):
    return tuple((x/3294.6 if x<=10 else ((x/255+.055)/1.055)**2.4) for x in bytes.fromhex(c))+(1,)

def finish(name, color, metallic, roughness, channel='', texture=None, power=0, scale=1):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    m['channel'] = channel
    nodes, link = m.node_tree.nodes, m.node_tree.links.new
    bs = nodes.get('Principled BSDF')
    c = srgb(color)
    m.diffuse_color = c
    bs.inputs['Base Color'].default_value = c
    bs.inputs['Metallic'].default_value = metallic
    bs.inputs['Roughness'].default_value = roughness
    if power:
        bs.inputs['Emission Color'].default_value = c
        bs.inputs['Emission Strength'].default_value = power
        if channel=='R':
            bs.inputs['Specular IOR Level'].default_value = .12
    if texture:
        def node(kind,x,y=0):
            a=nodes.new('ShaderNode'+kind)
            a.location=(x,y)
            return a
        coord=node('TexCoord',-1280)
        coord.object=origin
        mapping=node('Mapping',-1070)
        mapping.inputs['Scale'].default_value=(scale*.045,scale*.067,scale*.067)
        tex=node('TexImage',-840)
        tex.image=bpy.data.images.load(str(kit/texture),check_existing=True)
        tex.projection='BOX'
        tex.projection_blend=.24
        link(coord.outputs['Object'],mapping.inputs['Vector'])
        link(mapping.outputs[0],tex.inputs[0])
        relief=node('Bump',-400,-340)
        relief.inputs['Strength'].default_value=.38
        relief.inputs['Distance'].default_value=.016 if texture==GRAIN else .027
        link(tex.outputs[0],relief.inputs['Height'])
        link(relief.outputs[0],bs.inputs['Normal'])
        patina=node('ValToRGB',-450,120)
        ramp=patina.color_ramp
        lo,hi={GRAIN:(.055,.65),PAPER:(.405,.718),FIBRE:(.174,.448)}[texture]
        for e,k,pos in zip(ramp.elements,(.39,1.1),(lo,hi)):
            e.position=pos
            e.color=tuple(min(1,v*k) for v in c[:3])+(1,)
        link(tex.outputs[0],patina.inputs[0])
        link(patina.outputs[0],bs.inputs['Base Color'])
    return m

def palette():
    global bone,old,slate,ink,steel,brass,gold,blue,light,lapis,facet,ice,quartz
    bone=finish('01 | Cetacean ivory','e4e2d5',.025,.64,'',FIBRE,scale=.54)
    old=finish('02 | Fossil end grain','afa999',.14,.58,'',PAPER)
    slate=finish('03 | Cast graphite concrete','535868',.19,.72,'',PAPER,scale=.62)
    ink=finish('04 | Black enamel','15192a',.38,.35)
    steel=finish('05 | Burnished titanium','8794ac',.64,.33,'G',GRAIN)
    brass=finish('06 | Tarnished brass','bb925e',.71,.40,'G',GRAIN,scale=.48)
    gold=finish('07 | Inlaid meridians','eac47c',.64,.29,'B',GRAIN,.08,.42)
    blue=finish('08 | Klein glass #0E2EFF','0e2eff',.26,.25,'R',power=.78)
    light=finish('09 | Arc filament','94ddff',.25,.19,'R',power=1.3)
    lapis=finish('10 | Deep facets','091b8a',.62,.2,'R',power=.27)
    facet=finish('11 | Sapphire facets','255eff',.55,.15,'R',power=.54)
    ice=finish('12 | Fresnel edge','709eff',.54,.13,'R',power=.59)
    quartz=finish('13 | Quartz','d6edff',.49,.22,'R',power=.36)

def part(name, motion='static', pivot=(0,0,0), parent=''):
    global collection
    collection=bpy.data.collections.new(name)
    scene.collection.children.link(collection)
    layers.append(dict(id=name,motion=motion,pivot=pivot,parent=parent,z_index=len(layers)))

def obj(name, data, loc):
    o=bpy.data.objects.new(name,data)
    collection.objects.link(o)
    o.location=loc
    return o

def mesh(name, verts, faces, mat, bevel=0, center=(0,0,0), smooth=False):
    data=bpy.data.meshes.new(name)
    data.from_pydata(verts,[],faces)
    bm=bmesh.new()
    bm.from_mesh(data)
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    bm.to_mesh(data)
    bm.free()
    data.update()
    data.materials.append(mat)
    o=obj(name,data,center)
    if smooth or bevel:
        for p in data.polygons:
            p.use_smooth=True
    if bevel:
        b=o.modifiers.new('Worn edges','BEVEL')
        b.width=bevel
        b.segments=3
        b.harden_normals=True
        w=o.modifiers.new('Workshop normals','WEIGHTED_NORMAL')
        w.keep_sharp=True
    return o

def skins(n, rows, caps=True, wrap=False):
    faces=[]
    for j in range(rows if wrap else rows-1):
        a,b=j*n,((j+1)%rows)*n
        for i in range(n):
            k=(i+1)%n
            faces.append((a+i,a+k,b+k,b+i))
    if caps and not wrap:
        faces.extend((tuple(reversed(range(n))),tuple(range(n*(rows-1),n*rows))))
    return faces

def axes(normal):
    w=V(normal).normalized()
    u=(Z if abs(w.z)<.9 else Y).cross(w).normalized()
    return u,w.cross(u),w

def polar(a,r,axis=Z):
    u,v,_=axes(axis)
    return r*(u*cos(a)+v*sin(a))

def box(c,d,mat,b=.025,rot=0):
    x,y,z=V(d)/2
    vs=[(i*x,j*y,k*z) for k in (-1,1) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]]
    o=mesh('Chamfered plate',vs,skins(4,2),mat,b,c)
    if isinstance(rot,(int,float)):
        o.rotation_euler.z=rot
    else:
        o.rotation_euler=rot
    return o

def plate(coords,y,t,mat,b=.024):
    return mesh('Armour relief',[(x,h,z) for h in (y-t/2,y+t/2) for x,z in coords],
                skins(len(coords),2),mat,b)

def drum(c,r,h,m,axis=Z,b=.012,n=48,r2=None):
    u,v,w=axes(axis)
    vs=[w*z+rad*(cos(i*tau/n)*u+sin(i*tau/n)*v)
        for rad,z in [(r,-h/2),(r if r2 is None else r2,h/2)] for i in range(n)]
    return mesh('Lathe',vs,skins(n,2),m,min(b,h*.28,r*.25),c)

def rod(a,b,r,m,n=16,bevel=.006,r2=None):
    a,b=V(a),V(b)
    return drum((a+b)/2,r,(b-a).length,m,b-a,bevel,n,r2)

def band(c,r,width,h,m,axis=Z,start=0,end=tau,b=.008,n=80):
    whole=abs(end-start-tau)<.0001
    count=max(4,round(n*(end-start)/tau))
    rows=count if whole else count+1
    u,v,w=axes(axis)
    vs=[]
    for i in range(rows):
        a=start+(end-start)*i/count
        p=u*cos(a)+v*sin(a)
        vs.extend(p*(r+j*width/2)+w*(k*h/2) for j,k in [(-1,-1),(1,-1),(1,1),(-1,1)])
    return mesh('Inlaid arc',vs,skins(4,rows,wrap=whole),m,min(width*.27,h*.27,b),c)

def tube(path,r,m,curved=False):
    data=bpy.data.curves.new('Capillary','CURVE')
    data.dimensions='3D'
    data.resolution_u=10
    data.bevel_depth=r
    data.bevel_resolution=3
    data.use_fill_caps=True
    sp=data.splines.new('BEZIER' if curved else 'POLY')
    points=sp.bezier_points if curved else sp.points
    points.add(len(path)-1)
    for p,v in zip(points,path):
        if curved:
            p.co=v
            p.handle_left_type=p.handle_right_type='AUTO'
        else:
            p.co=(*v,1)
    data.materials.append(m)
    return obj('Duct',data,(0,0,0))

def fossil(sections,normal,mat=None,subdiv=2):
    # Hand-shaped varying keeled cross sections, with narrow apex and flattened underside.
    vs=[]
    for i,(p,a,b) in enumerate(sections):
        t=V(sections[min(i+1,len(sections)-1)][0])-V(sections[max(0,i-1)][0])
        u=V(normal).cross(t).normalized()
        v=t.cross(u).normalized()
        for x,y in [(-1,0),(-.84,.58),(-.26,1.08),(.56,.72),(1,.25),(.92,-.53),(.27,-1),(-.7,-.72)]:
            vs.append(V(p)+a*x*u+b*y*v)
    o=mesh('Carved whalebone',vs,skins(8,len(sections)),mat or bone,smooth=True)
    mod=o.modifiers.new('Polish','SUBSURF')
    mod.levels=mod.render_levels=subdiv
    return o

def cog(c,r,h,mat,axis=Z,n=20):
    vs=[]
    for j in (-1,1):
        for i in range(n):
            for a,k in [(0,.84),(.15,1),(.55,1),(.68,.84)]:
                vs.append(polar((i+a)*tau/n,r*k,axis)+axis*h*.5*j)
    return mesh('Ratchet',vs,skins(4*n,2),mat,.006,c)

def bolts(c,r,n,size=.032,axis=Z,m=None,offset=0):
    for i in range(n):
        drum(V(c)+polar(offset+i*tau/n,r,axis),size,size*.81,m or brass,axis,.004,6)

def dial(c,r,axis=-Y,gear=True):
    c=V(c)
    drum(c,r,.24*r,ink,axis)
    if gear:
        cog(c+axis*r*.11,r*.97,r*.25,brass,axis,24)
    p=c+axis*r*.27
    drum(p,r*.76,r*.15,old,axis)
    band(p+axis*r*.06,r*.72,r*.09,r*.12,gold,axis)
    drum(p+axis*r*.08,r*.53,.09*r,ink,axis)
    bolts(p+axis*r*.13,r*.6,12,r*.045,axis,ink)
    band(p+axis*r*.16,r*.41,r*.09,.06*r,blue,axis,.37,4.57)
    rod(p+axis*r*.23-polar(.85,.24*r,axis),p+axis*r*.23+polar(.85,r*.62,axis),r*.04,gold)
    drum(p+axis*r*.23,.132*r,r*.14,gold,axis)

def deck(r=1.18):
    for z,radius,h,mat,n in [(.08,.98,.16,ink,12),(.17,1,.12,slate,12),(.245,.915,.065,brass,48),
                             (.32,.86,.115,ink,48),(.40,.935,.1,steel,12),(.455,.842,.06,slate,48)]:
        drum((0,0,z),radius*r,h,mat,Z,.023,n)
    band((0,0,.31),r*.875,.044,.049,blue)
    band((0,0,.488),r*.785,.024,.018,gold)
    band((0,0,.49),r*.65,.037,.022,ink)
    bolts((0,0,.46),r*.87,12,.043,Z,brass,pi/12)
    for i in range(12):
        a=i*tau/12
        band((0,0,.494),.72*r,.034,.024,blue if i%3==0 else brass,Z,a+.035,a+.34)
        if i%3==0:
            box(polar(a,r*.929)+Z*.27,(.135*r,.32,.286),ink,.027,a)
            box(polar(a,r*.999)+Z*.28,(.043,.205,.155),brass,.014,a)
            box(polar(a,r*1.023)+Z*.29,(.02,.12,.069),blue,.006,a)


def ballista(turret):
    z=1.58
    pivot=V((-.40,0,z))
    muzzle=V((2.79,0,z))
    mount=V((-.40,0,z-.36)) if turret else V((0,0,.03))
    part('base','static',mount)
    if not turret:
        deck(1.27)
        drum((0,0,.56),.69,.15,brass)
        drum((0,0,.68),.55,.23,ink)
        cog((0,0,.79),.61,.12,steel)
        for sign in (-1,1):
            y=sign*.296
            plate([(-.85,.68),(.42,.68),(.55,.83),(-.06,1.37),(-.63,1.47)],y,.17,slate,.045)
            rod((.4,y,.76),(-.11,y,1.33),.105,brass)
            rod((-.62,y,.78),(-.44,y,1.39),.093,steel)
            rod((.4,y*1.26,.74),(-.22,y*1.26,1.4),.038,blue)
    else:
        for off,r,h,m in [(.21,.72,.33,ink),(.025,.674,.155,steel),(-.08,.605,.11,slate)]:
            drum(pivot+Y*off,r,h,m,-Y,.034,16)
        band(pivot-Y*.14,.531,.064,.063,blue,-Y)
        bolts(pivot-Y*.155,.602,12,.044,-Y,brass)
        plate([(-.94,1.31),(-.83,1.03),(-.32,.84),(.18,1.15),(.06,1.42)],-.17,.19,ink)
    part('bow','aim_recoil',pivot,'base')
    # A twin channel carriage, blue dart nested between the rails.
    box((.12,0,z-.14),(3.52,.51,.30),ink,.055)
    box((-.71,0,z-.10),(1.62,.66,.36),slate,.056)
    for s in (-1,1):
        box((.33,s*.222,z+.045),(3.53,.12,.18),steel,.028)
        box((.36,s*.287,z+.01),(3.45,.029,.063),blue,.009)
        box((.56,s*.21,z-.213),(2.79,.159,.082),brass,.014)
        box((.76,s*.22,z+.145),(2.45,.032,.02),gold,.005)
        for x in (-1.33,-.81,.37,.53,1.65,1.94):
            box((x,s*.24,z-.044),(.086,.16,.392),brass,.013)
            drum((x,s*.33,z-.105),.041,.023,ink,Y,n=6)
        # Rear feathered counterweight.
        fossil([((-1.75,s*.25,z+.39),.02,.02),((-1.44,s*.33,z+.21),.118,.079),
                ((-.92,s*.32,z+.12),.115,.08),((-.64,s*.31,z+.1),.022,.03)],Y)
    # Hooded winch, exposed toothed drum and pivot dial.
    for i in range(8):
        drum((-1.18,-.28+.08*i,z-.18),.249,.07,brass,Y,.012,32)
    for s in (-1,1):
        cog((-1.18,s*.386,z-.18),.338,.092,steel,Y,18)
        drum((-1.18,s*.442,z-.18),.224,.048,ink,Y)
        band((-1.18,s*.47,z-.18),.178,.026,.034,gold,Y)
        drum((-1.18,s*.51,z-.18),.093,.12,brass,Y,n=8)
        p=pivot+Y*(s*.414)
        dial(p,.415,Y*s)
        rod((-1.18,s*.465,z-.18),(-.42,s*.465,z-.25),.049,brass)
    # Roll the two limbs clear of the bore for the side elevation.
    lean=radians(58 if turret else 9)
    w=Y*cos(lean)+Z*sin(lean)
    f=Z*cos(lean)-Y*sin(lean)
    def pt(x,t,d=0):
        return X*x+w*t+f*d+Z*z
    for s in (-1,1):
        def p(x,t,d=0): return pt(x,s*t,d)
        sections=[(1.28,.17,.23,.195),(1.48,.51,.265,.202),(1.45,.96,.231,.177),
                  (1.21,1.40,.193,.146),(.71,1.87,.154,.115),(.42,2.09,.096,.09),
                  (.45,2.32,.058,.056),(.53,2.5,.008,.009)]
        fossil([(p(x,t),a,b) for x,t,a,b in sections],f)
        fossil([(p(x,t,-.04),a,b) for x,t,a,b in [(1.05,.24,.146,.14),(1.01,.67,.13,.1),
                 (.91,1.17,.102,.084),(.53,1.68,.047,.047),(.24,1.82,.007,.009)]],f,old)
        # A second narrow whalebone spur and a flush energy conduit along each wing.
        tube([p(x,t,d) for x,t,d in [(1.32,.39,.19),(1.44,.84,.174),(1.28,1.28,.151),
                                      (.84,1.72,.119),(.42,2.06,.081)]],.047,ink,True)
        tube([p(x,t,d) for x,t,d in [(1.32,.39,.215),(1.44,.84,.20),(1.28,1.28,.176),
                                      (.84,1.72,.142),(.42,2.06,.099)]],.032,blue,True)
        for x,t,r,ax in [(1.37,.425,.273,w*s+X*.37),(1.32,1.19,.206,w*s-X*.59),
                         (.54,2.01,.131,w*s-X*.9)]:
            drum(p(x,t),r,.133,brass,ax)
            drum(p(x,t),r+.012,.043,gold,ax)
        drum(p(1.25,.493),.256,.47,ink,f)
        dial(p(1.25,.493,.246),.222,f)
        rod(p(1.13,.41),p(.66,1.62),.044,brass)
        drum(p(.42,2.15),.138,.21,ink,f)
        for side in (-1,1):
            drum(p(.42,2.15,side*.117),.124,.06,brass,f)
            drum(p(.42,2.15,side*.161),.059,.037,blue,f)
        for delta in (-.04,.04):
            rod(p(.42,2.15,delta),p(-1.36,.09,.165+delta),.024,ink)
        rod(p(.405,2.15,.04),p(-1.37,.09,.234),.012,light)
    rod((-1.35,0,z+.105),(2.18,0,z+.021),.108,blue)
    rod((-1.3,0,z+.207),(2.21,0,z+.131),.026,light)
    for x in (1.96,2.075):
        drum((x,0,z+.025),.154,.078,brass,X,n=8)
    rod((2.184,0,z),muzzle,.246,steel,4,.008,.006)
    rod((2.145,0,z),(2.655,0,z),.264,blue,4,.006,.022)
    for s in (-1,1):
        rod((2.015,s*.242,z),(2.68,0,z),.054,bone,6,.007,.002)
        rod((2.01,s*.246,z),(2.25,0,z),.049,brass)
    return dict(pivot=pivot,muzzle=muzzle,mount=mount)

def citadel():
    # Back-project stage registration marks onto the actual mounting face of the revetment.
    a=radians(4)
    sight=V((sin(a)*cos(a),cos(a)*cos(a),-sin(a)))
    right=V((cos(a),-sin(a),0))
    up=right.cross(sight)
    eye=-48*sight
    def seat(y):
        ray=48*sight-2.90*right+(5.12-y*10.24)*up
        return eye+ray*((-.74-eye.y)/ray.y)
    points={f'mount_{i}':seat(r) for i,r in enumerate((.33,.56,.79))}
    points['pivot']=points['mount_1']
    part('bastion','static',points['pivot'])
    # Deep core / concrete foundation. A cutaway silhouette below the cranium.
    plate([(-4.93,-4.81),(-4.93,3.51),(-4.6,4.12),(-3.68,3.87),(-3.35,3.29),
           (-3.31,-3.6),(-2.45,-4.32),(-2.33,-4.87)],.12,.68,ink,.07)
    plate([(-4.84,-4.83),(-4.87,-3.8),(-3.49,-3.53),(-2.38,-4.21),(-2.14,-4.84)],
          -.32,.64,slate,.07)
    for z in (-4.76,-4.46,-4.17):
        box((-3.61,-.678,z),(2.21 if z<-4.2 else 1.94,.17,.15),steel,.025)
    for i in range(4):
        x=-4.67+i*.42
        box((x,-.83,-4.45),(.29,.23,.63),ink,.04,(0,-.29,0))
        box((x,-.97,-4.44),(.09,.05,.29),blue,.01,(0,-.29,0))
    # Vertebral column. Fluted edges, transverse processes, threaded conduit.
    for i in range(10):
        z=-3.99+i*.807
        plate([(-4.88,z-.16),(-4.83,z+.31),(-4.57,z+.4),(-4.30,z+.21),
               (-4.34,z-.21),(-4.63,z-.34)],-.30,.44,old,.072)
        fossil([((-4.4,-.36,z-.02),.19,.14),((-4.84,-.6,z+.09),.23,.16),
                ((-4.90,-.67,z+.34),.104,.13),((-4.82,-.7,z+.6),.012,.02)],-Y)
        box((-4.62,-.563,z),(.22,.096,.271),slate,.026)
        drum((-4.62,-.62,z),.077,.055,brass,Y,n=6)
    tube([(-4.24,-.63,-4.12),(-4.38,-.68,-3.56),(-4.36,-.68,2.80),(-4.15,-.61,3.65)],.123,ink)
    tube([(-4.24,-.745,-4.12),(-4.38,-.795,-3.56),(-4.36,-.795,2.80),(-4.15,-.725,3.65)],.068,blue)
    # Three cantilevered casemates and the curved rib cages bracing each deck.
    for j in range(3):
        mx,_,z=points[f'mount_{j}']
        for x,r,mat in [(-4.07,.118,steel),(-3.83,.086,brass),(-3.54,.066,blue)]:
            drum((x,-.31,z),r,2.43,mat)
            for dz in (-.9,-.25,.4,.91):
                drum((x,-.31,z+dz),r+.034,.093,ink)
        def shield(coords,y,t,m,b=.03):
            plate([(mx+u,z+v) for u,v in coords],y,t,m,b)
        shield([(-1.31,.88),(-.8,1.04),(-.02,.93),(.43,.49),(.45,-.48),
                (-.1,-.72),(-.9,-.68),(-1.18,-.46)],-.041,.76,slate,.055)
        shield([(-1.08,.79),(-.6,.95),(-.05,.83),(.37,.44),(-.16,.23),(-.84,.26)],-.45,.21,ink)
        shield([(-.78,.82),(-.22,.77),(.02,.56),(-.79,.55)],-.577,.079,steel,.018)
        for n in range(6):
            box((mx-.72+.092*n,-.642,z+.658),(.047,.06,.145),ink,.006,(0,.28,0))
        # Recessed magazine and stepped deck.
        for u,w,dz,m in [(-.42,1.67,-.61,steel),(-.33,1.73,-.731,ink),(-.34,1.63,-.829,brass)]:
            box((mx+u,-.213,z+dz),(w,.89,.124),m,.026)
        shield([(-1.31,-.75),(.34,-.75),(-.17,-1.03),(-1.02,-1.06)],-.215,.51,slate)
        box((mx-.49,-.69,z-.743),(1.012,.042,.056),blue,.01)
        # Brass lined wheel, blue insulator and hex key at the exact anchor.
        c=V((mx,-.53,z))
        for r,h,y,m,n in [(.645,.26,.084,ink,12),(.56,.15,-.045,steel,16),
                          (.48,.092,-.116,ink,48),(.267,.078,-.163,brass,8),(.148,.021,-.199,ink,6)]:
            drum(c+Y*y,r,h,m,-Y,.018,n)
        ring=c-Y*.171
        band(ring,.42,.055,.052,blue,-Y)
        band(ring,.321,.028,.046,gold,-Y)
        bolts(c-Y*.139,.511,12,.036,-Y,brass)
        for i in range(6):
            ang=i*pi/3
            band(c-Y*.148,.579,.078,.121,brass if i%3==1 else slate,-Y,ang+.18,ang+.68)
        # Whale rib blades form an arch from the spine to the underside of the gun deck.
        for k in (0,1):
            t=z-.21*k
            seq=[(-4.58,.962,.134),(-4.39,.67,.257),(-4.31,.292,.209),(-4.14,-.19,.176),
                 (-3.89,-.542,.151),(-3.47,-.853,.128),(-2.91,-.988,.087),(-2.51,-.863,.021)]
            rib=[((x+.28*k,-.82+.234*k,t+dz+.62*k),w*(1 if not k else .66),w*.89) for x,dz,w in seq]
            fossil(rib,-Y,bone if not k else old)
        line=[(-4.41,-1.00,z+.64),(-4.32,-1.009,z+.27),(-4.14,-.982,z-.179),
              (-3.89,-.972,z-.517),(-3.485,-.942,z-.804),(-2.97,-.904,z-.965)]
        tube(line,.061,ink,True)
        tube([V(v)-Y*.036 for v in line],.042,blue,True)
        tube([V(v)-Y*.076+X*.012 for v in line],.009,ice,True)
        for x,dz,r,d in [(-4.32,.31,.213,.23),(-3.96,-.438,.162,.77),(-3.34,-.877,.132,1.29)]:
            axis=V((sin(d),0,-cos(d)))
            drum((x,-.825,z+dz),r,.121,brass,axis)
            drum((x,-.825,z+dz),r+.013,.04,gold,axis)
        # Local service cap.
        dial((-4.397,-1.018,z+.673),.222,-Y)
        for i in range(3-j):
            box((-3.99+.065*i,-.67,z+.85),(.038,.05,.17),gold,.006,(0,.23,0))
    # Cetacean cranium, orbit, long rostrum and articulated jaw, baleen suspended in the gap.
    skull=[((-4.87,-.21,3.18),.29,.25),((-4.60,-.29,3.43),.688,.52),
           ((-4.11,-.296,3.78),.76,.542),((-3.55,-.31,3.785),.694,.56),
           ((-3.11,-.30,3.667),.483,.434),((-2.75,-.28,3.604),.301,.36),
           ((-2.37,-.27,3.438),.232,.279),((-1.79,-.22,3.13),.176,.205),
           ((-1.30,-.166,2.764),.035,.083)]
    fossil(skull,-Y)
    plate([(-4.19,3.19),(-3.69,3.74),(-2.33,3.21),(-1.51,2.68),(-2.91,2.571),
           (-3.65,2.73)],-.241,.295,ink)
    fossil([((-4.33,-.51,3.39),.21,.17),((-3.94,-.45,2.92),.25,.23),
            ((-3.59,-.425,2.61),.239,.214),((-2.93,-.452,2.55),.145,.175),
            ((-2.04,-.41,2.57),.086,.109),((-1.378,-.228,2.751),.018,.028)],-Y)
    for i in range(16):
        t=i/15
        x=-3.09+1.543*t
        z=3.47-.45*t-.275*t*t
        rod((x,-.479+.108*t,z),(x+.075,-.47+.112*t,2.665+.068*t),.039+.011*(1-t),
            old if i%4 else brass,8,.005,.018)
    fossil([((-4.62,-.658,3.91),.133,.105),((-4.04,-.795,4.19),.214,.16),
            ((-3.58,-.812,4.094),.194,.153),((-2.81,-.663,3.608),.054,.076),
            ((-2.22,-.571,3.273),.015,.035)],-Y)
    for i in range(4):
        x=-4.7+.189*i
        plate([(x,3.58+i*.091),(x+.06,3.327+.099*i),(x+.16,3.697+.11*i)],
              -.819,.085,slate,.011)
    eye=V((-3.526,-.949,3.58))
    drum(eye,.488,.134,old,-Y,n=12)
    drum(eye-Y*.087,.431,.13,ink,-Y)
    cog(eye-Y*.168,.373,.094,brass,-Y,28)
    drum(eye-Y*.222,.262,.051,ink,-Y)
    band(eye-Y*.252,.194,.047,.051,blue,-Y)
    drum(eye-Y*.27,.117,.049,blue,-Y,n=8)
    drum(eye-Y*.31,.057,.02,light,-Y,n=6)
    tube([(-3.14,-.814,3.62),(-2.92,-.725,3.606),(-2.21,-.546,3.307),(-1.47,-.34,2.846)],.047,ink,True)
    tube([(-3.14,-.852,3.62),(-2.92,-.763,3.606),(-2.21,-.584,3.307),(-1.47,-.378,2.846)],.028,blue,True)
    # Exhaust stack with an independent top lip origin.
    for i,(x,h) in enumerate([(-4.531,4.74),(-4.047,4.84),(-3.674,4.597)]):
        r=.181 if i==1 else .109
        drum((x,.065,h-.53),r,1.06,slate)
        for dz,m in [(-.356,steel),(-.178,blue),(-.055,brass)]:
            drum((x,.065,h+dz),r+.042,.081,m)
        band((x,.065,h),r,.048,.082,ink)
        if i==1: points['exhaust_valve']=V((x,.065,h+.042))
    return points

def jewel(center,steps,n,phase,colors,name='Cut crystal'):
    # Star-cut positive and negative facets. All panes have a material ID for live refraction.
    verts=[]
    for z,r,turn in steps:
        for i in range(n):
            a=i*tau/n+phase+turn
            verts.append((cos(a)*r,sin(a)*r,z))
    fs=[]
    for j in range(len(steps)-1):
        for i in range(n):
            a=n*j+i
            b=n*j+(i+1)%n
            fs.extend([(a,b,b+n),(a,b+n,a+n)] if j%2 else [(a,b,a+n),(b,b+n,a+n)])
    fs.extend([tuple(range(n)),tuple(range(len(verts)-n,len(verts)))])
    o=mesh(name,verts,fs,lapis,.005,center)
    for mat in (blue,facet,ice,quartz,light):
        o.data.materials.append(mat)
    for i,p in enumerate(o.data.polygons):
        p.material_index=colors[i%len(colors)]
        p.use_smooth=False
    return o

def furnace():
    # Escapement cradle. Gimbal axes are distinct in space but share the same image-space centre.
    center=Z*2.36
    part('base')
    deck(1.52)
    drum((0,0,.548),1.008,.146,ink)
    cog((0,0,.61),1.021,.079,brass,n=32)
    drum((0,0,.698),.885,.167,slate,n=16,r2=.724)
    for i in range(16):
        a=tau*i/16
        box(polar(a,.79)+Z*.734,(.223,.143,.226),steel,.021,a)
    drum((0,0,.815),.69,.18,ink)
    band((0,0,.87),.654,.104,.134,brass)
    band((0,0,.939),.519,.157,.06,blue)
    band((0,0,.988),.363,.053,.06,light)
    # Slender carved teeth between cast-iron supports.
    for i in range(6):
        a=i*pi/3+.22
        x,y=polar(a,1),polar(a+pi/2,1)
        drum(1.098*x+Z*.554,.184,.184,ink,n=8)
        drum(1.098*x+Z*.645,.186,.064,brass,n=8)
        p=[(1.11,.61,.146),(1.24,.86,.189),(1.35,1.16,.127),(1.288,1.43,.084),(1.136,1.61,.009)]
        fossil([(r*x+Z*z,v,.96*v) for r,z,v in p],y)
        drum(1.283*x+Z*.993,.158,.106,brass,Z+.34*x)
        tube([1.41*x+Z*.942,1.463*x+Z*1.16,1.352*x+Z*1.39],.028,blue,True)
    dial((-.25,-1.264,.482),.26,-Y)
    # Suspended fuel behind a three-axis escapement.
    a=radians(18)
    across=V((cos(a),-sin(a),0))
    forward=V((-sin(a),-cos(a),0))
    normal=forward*cos(radians(35))+Z*sin(radians(35))
    up=normal.cross(across)
    part('ring_1','rotate_cw',center,'base')
    for i in range(4):
        ang=pi*i/2+.16
        band(center,1.385,.129,.147,brass,normal,ang,ang+1.49,.018)
        band(center+normal*.074,1.41,.044,.031,gold,normal,ang+.067,ang+1.28)
        band(center,1.289,.053,.078,ink,normal,ang-.18,ang+1.27)
        band(center+normal*.051,1.293,.035,.046,blue,normal,ang-.167,ang+.84)
        p=center+polar(ang-.038,1.369,normal)
        drum(p,.153,.18,ink,normal,n=8)
        drum(p+normal*.087,.104,.063,bone,normal,n=8)
        drum(p+normal*.137,.066,.051,blue,normal,n=6)
    for i in range(48):
        t=i*tau/48+.03
        if i%12 in (0,1): continue
        rod(center+polar(t,1.368,normal)+normal*.082,
            center+polar(t,1.483 if i%3==0 else 1.42,normal)+normal*.082,.014,ink,8)
    axis=(normal+.43*across-.38*up).normalized()
    part('ring_2','rotate_ccw',center,'base')
    band(center,1.049,.089,.117,steel,axis)
    band(center+axis*.069,1.061,.037,.027,blue,axis)
    for i in range(3):
        t=i*tau/3+.483
        band(center,1.049,.153,.181,bone,axis,t,t+1.17,.019)
        for d in (.03,.118,1.135):
            band(center,1.049,.18,.197,brass,axis,t+d,t+d+.036,.005)
        rod(center+polar(t-.27,1.055,axis),center+polar(t-.27,.906,axis),.045,gold)
    part('core','breathe',center,'base')
    jewel(center,[(-.835,.01,0),(-.093,.657,.21),(.236,.619,0),(.865,.01,.31)],8,.04,
          [0,2,1,3,0,1,2,1,1,0,3,1,2,0,1,2,1,3,1,2,0,1,3,1,4,2,3,2,3,1,2,5])
    for i in range(4):
        p=center+polar(i*pi/2+.321,.76,normal)
        jewel(p,[(-.105,.006,0),(0,.058,0),(.122,.006,0)],5,.17,[4,3,5,1])
    part('ring_3','rotate_cw',center,'base')
    axis=(.323*normal-.419*across+up).normalized()
    band(center+normal*.03,.947,.10,.067,gold,axis)
    for i in (0,pi):
        band(center+normal*.036,.954,.145,.104,ink,axis,i,i+1.24)
        band(center+normal*.055,.959,.145,.073,blue,axis,i+.167,i+1.16)
        p=center+polar(i+.22,.96,axis)
        drum(p,.106,.133,brass,normal,n=6)
        drum(p+normal*.088,.066,.063,light,normal,n=6)
    return dict(pivot=center,core=center,mount=Z*.067,feed=Z*.982)

def prism():
    center=Z*2.13
    part('base')
    deck(1.29)
    drum((0,0,.558),.709,.136,brass)
    drum((0,0,.66),.57,.141,ink)
    band((0,0,.708),.519,.078,.06,blue)
    drum((0,0,.765),.37,.143,steel,n=8,r2=.272)
    drum((0,0,.86),.258,.118,gold,n=8,r2=.312)
    # Yoke, rack, radial scale and sliding collimation lens.
    axis=V((-.34,-.94,.06)).normalized()
    x=axes(axis)[0]
    band(center,1.169,.159,.187,brass,axis,-.27,pi+.27,.02)
    band(center,1.29,.057,.098,steel,axis,.1,pi-.10)
    band(center+axis*.103,1.174,.035,.044,gold,axis,.49,pi-.49)
    for i in range(29):
        ang=(i+1)*pi/30
        p=center+polar(ang,1.134,axis)+axis*.107
        rod(p,p+polar(ang,.156 if i%5==4 else .072,axis),.018,ink)
    for s in (-1,1):
        # Hinged ivory cheeks, slender paired calibrated rods, travelling brass spindle.
        c=center+x*s*1.094
        a=x*s*.693+Z*.51
        r=x*s*1.087+Z*1.49
        rod(a,r,.157,ink)
        rod(a+axis*.106,r+axis*.116,.083,brass)
        rod(r,c,.132,steel)
        for d in (-1,1):
            rod(a+axis*d*.213,c+axis*d*.213,.045,brass)
        drum(a,.195,.157,brass,Z,n=8)
        fossil([(x*s*u+Z*z+axis*.067,w,w*.9) for u,z,w in [
              (.84,.64,.116),(1.16,1.043,.147),(1.28,1.49,.109),(1.187,1.811,.016)]],axis)
        drum(c,.213,.63,ink,x,n=12)
        drum(c,.241,.258,brass,x,n=12)
        drum(c-x*s*.29,.127,.182,steel,x)
        drum(c-x*s*.383,.119,.066,blue,x)
        dial(c+axis*.23,.312,axis)
    dial((-.31,-1.115,.478),.227,-Y)
    part('crystal','deflect',center,'base')
    jewel(center,[(-1.116,.016,.02),(-.42,.571,.06),(-.214,.741,.2),(.629,.529,.244),
                 (1.43,.013,.21)],6,.117,[0,2,1,3,2,1,4,1,1,0,2,3,
                 2,1,3,1,1,0,1,2,3,1,3,2,0,2,3,5,1,0,4,1,0,1,1,2,3,1,4,2,5,3,3,4,1,3,2,1])
    # Pick out the six knife edges using polished quartz. An open meridian ring marks the waist.
    for i in range(6):
        t=i*tau/6+.117
        tip=center+Z*1.426
        waist=center+polar(t+.2,.74)-Z*.214
        shoulder=center+polar(t+.244,.529)+Z*.629
        rod(waist,shoulder,.014,quartz)
        rod(shoulder,tip,.014,ice)
        rod(waist,center+polar(t+.06,.572)-Z*.42,.013,light)
        rod(center+polar(t+.06,.572)-Z*.42,center-Z*1.116,.012,facet)
        band(center-Z*.215,.727,.046,.057,gold,Z,t+.2,t+1.036)
    return dict(pivot=center,mount=Z*.034,focus=center+Z*1.427,output=center+x*.753)

def camera(wall,side,size):
    global cam
    cam=obj('Plate camera',bpy.data.cameras.new('Specimen lens'),(0,0,0))
    scene.camera=cam
    pitch,yaw=(4,4) if wall else ((4,0) if side else (35,18))
    a,e=radians(yaw),radians(pitch)
    look=V((-sin(a)*cos(e),-cos(a)*cos(e),sin(e)))
    target=V((0,0,0)) if wall else V((0,0,1.58))
    distance=48 if wall else 34
    cam.location=target+look*distance
    cam.rotation_euler=(-look).to_track_quat('-Z','Y').to_euler()
    cam.data.type='PERSP' if side else 'ORTHO'
    cam.data.lens=distance*36/(10.24 if wall else 5.26)
    cam.data.ortho_scale=5.0
    cam.data.clip_end=150
    bpy.context.view_layer.update()
    if not wall:
        dg=bpy.context.evaluated_depsgraph_get()
        points=[]
        for o in objects:
            ev=o.evaluated_get(dg)
            me=ev.to_mesh()
            points.extend(ev.matrix_world@v.co for v in me.vertices)
            ev.to_mesh_clear()
        # Measure on the actual bevelled mesh so the safe area includes bowstring and tips.
        inv=cam.matrix_world.inverted()
        local=[inv@v for v in points]
        u=[p.x/(-p.z/distance if side else 1) for p in local]
        v=[p.y/(-p.z/distance if side else 1) for p in local]
        span=max(max(u)-min(u),max(v)-min(v))/(.90 if side else .748)
        if side: cam.data.lens=distance*36/span
        else: cam.data.ortho_scale=span
        cam.data.shift_x=(max(u)+min(u))/(2*span)
        cam.data.shift_y=(max(v)+min(v))/(2*span)
    bpy.context.view_layer.update()
    return dict(pitch=pitch,yaw=yaw,projection=cam.data.type,ortho_scale=cam.data.ortho_scale,
                lens_mm=cam.data.lens,shift=[cam.data.shift_x,cam.data.shift_y])

def project(v):
    p=world_to_camera_view(scene,cam,V(v))
    return [round(size*p.x,3),round(size*(1-p.y),3)]

def light_rig(wall):
    center=V((-3.7,0,0) if wall else (0,0,1.32))
    for name,offset,color,energy,r in [
        ('Northwest | key',(-5,-4,6.4),(.89,.956,1),1010,4.4),
        ('Southeast | fill',(4,-3,-1.45),(.36,.72,1),158,3.1),
        ('Ridge | separation',(2,3,4.5),(.75,.83,1),710,3.0)]:
        data=bpy.data.lights.new(name,'AREA')
        data.energy=energy*(1.42 if wall else 1)
        data.shape='DISK'
        data.size=r
        data.color=color
        lamp=obj(name,data,center+V(offset)*(1.25 if wall else 1))
        lamp.rotation_euler=(-V(offset)).to_track_quat('-Z','Y').to_euler()
    scene.world=bpy.data.worlds.new('Specimen cabinet')
    scene.world.color=(.29,.314,.36)

def emit(name,c):
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    nt=m.node_tree
    em=nt.nodes.new('ShaderNodeEmission')
    em.inputs[0].default_value=(*c,1)
    nt.links.new(em.outputs[0],nt.nodes.get('Material Output').inputs[0])
    return m,em

def pass_png(label,samples,raw=False,denoise=False):
    scene.view_settings.view_transform='Raw' if raw else 'Standard'
    scene.cycles.samples=samples
    scene.cycles.use_denoising=denoise
    scene.cycles.max_bounces=0 if raw else 4
    scene.render.filepath=str(out/'bakes'/(asset+'_'+label+'.png'))
    print('EXPOSURE',asset,label,gpu,scene.cycles.device,samples,scene.view_settings.view_transform,flush=True)
    bpy.ops.render.render(write_still=True)

def bake():
    mats={o:tuple(o.data.materials) for o in objects}
    colors=dict(R=(1,0,0),G=(0,1,0),B=(0,0,1))
    colors['']=(0,0,0)
    ids={k:emit('Linear ID '+k,c)[0] for k,c in colors.items()}
    for layer in layers:
        active=set(bpy.data.collections[layer['id']].objects)
        for o in objects:
            o.visible_camera=o in active
        pass_png(layer['id'],32 if size==512 else 40,denoise=True)
        for o in objects:
            for i,m in enumerate(mats[o]):
                o.data.materials[i]=ids[m['channel']]
        pass_png(layer['id']+'_rgb',12,True)
        for o in objects:
            for i,m in enumerate(mats[o]):
                o.data.materials[i]=m
    if reuse_ao:
        assert (out/'bakes'/(asset+'_ao.png')).is_file()
        return
    for o in objects:
        o.visible_camera=False
    # Ambient occlusion evaluated at a real backing surface. No beauty silhouette offset.
    material,em=emit('Occlusion plate',(1,1,1))
    nt=material.node_tree
    ao=nt.nodes.new('ShaderNodeAmbientOcclusion')
    ao.inputs['Distance'].default_value=1.45 if side else .84
    ao.samples=12
    inv=nt.nodes.new('ShaderNodeMath')
    inv.operation='SUBTRACT'
    inv.inputs[0].default_value=1.
    nt.links.new(ao.outputs['AO'],inv.inputs[1])
    nt.links.new(inv.outputs[0],em.inputs[0])
    if side: box((0,.64 if wall else .55,0),(48,.05,48),material,0)
    else: box((0,0,-.036),(48,48,.064),material,0)
    pass_png('ao',8,True)

for asset in ids:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene=bpy.context.scene
    scene.render.engine='CYCLES'
    scene.cycles.device='GPU'
    prefs=bpy.context.preferences.addons['cycles'].preferences
    prefs.compute_device_type='OPTIX'
    prefs.refresh_devices()
    for d in prefs.devices:
        d.use=d.type=='OPTIX' and '5060' in d.name
    assert any(d.use for d in prefs.devices)
    bpy.context.preferences.filepaths.save_version=0
    scene.render.film_transparent=True
    scene.render.image_settings.file_format='PNG'
    scene.render.image_settings.color_mode='RGBA'
    scene.render.image_settings.color_depth='8'
    scene.render.dither_intensity=0
    scene.render.resolution_percentage=100
    scene.cycles.use_adaptive_sampling=False
    scene.cycles.seed=200201
    scene.cycles.denoiser='OPENIMAGEDENOISE'
    scene.cycles.samples=40 if asset.startswith('fortress') else 32
    scene.cycles.max_bounces=4
    scene.view_settings.view_transform='Standard'
    wall=asset.startswith('fortress')
    side=wall or asset.startswith('turret')
    size=1024 if wall else 512
    scene.render.resolution_x=scene.render.resolution_y=size
    layers=[]
    studio=collection=bpy.data.collections.new('Optics & registration')
    scene.collection.children.link(studio)
    origin=obj('Texture reference',None,(0,0,0))
    palette()
    if asset.endswith('ballista'): anchors=ballista(side)
    elif wall: anchors=citadel()
    elif asset.endswith('prism'): anchors=prism()
    else: anchors=furnace()
    collection=studio
    objects=[o for o in scene.objects if o.type in ('MESH','CURVE')]
    specs=camera(wall,side,size)
    light_rig(wall)
    for key,v in anchors.items():
        marker=obj('SOCKET | '+key,None,v)
        marker.empty_display_size=.15
    sockets={k:project(v) for k,v in anchors.items()}
    for layer in layers:
        layer['pivot']=project(layer['pivot'])
    scene.render.filepath='//'+asset+'_assembled.png'
    source=out/'source'/(asset+'.blend')
    bpy.ops.wm.save_as_mainfile(filepath=str(source),compress=True,relative_remap=False)
    report=dict(asset_id=asset,canvas_size=[size,size],camera=specs,sockets=sockets,parts=layers,
                blender=bpy.app.version_string,build=bpy.app.build_hash.decode(),cycles=gpu,
                objects=len(objects),samples=32 if size==512 else 40)
    print('PILOT',json.dumps(report),flush=True)
    record=out/'audit'/(asset+'.json')
    if reuse_ao:
        assert json.loads(record.read_text())==json.loads(json.dumps(report)), 'Rebake AO after lens or mesh changes'
    record.write_text(json.dumps(report,indent=2),encoding='utf8')
    bake()
