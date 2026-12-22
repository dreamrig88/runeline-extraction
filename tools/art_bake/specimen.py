"""Blender 5.3 | Runeline. Pass the pilot folder, StudioKit root, then one or more IDs."""
import bpy, bmesh, sys, json, math, time
from pathlib import Path
from math import pi, tau, sin, cos, radians
from mathutils import Vector as V, Matrix
from bpy_extras.object_utils import world_to_camera_view

out, kit, *ids = sys.argv[sys.argv.index("--")+1:]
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
        mapping.inputs['Scale'].default_value=(scale*.52,scale*.79,scale*.79)
        tex=node('TexImage',-840)
        tex.image=bpy.data.images.load(str(kit/texture),check_existing=True)
        tex.projection='BOX'
        tex.projection_blend=.24
        link(coord.outputs['Object'],mapping.inputs['Vector'])
        link(mapping.outputs[0],tex.inputs[0])
        relief=node('Bump',-400,-340)
        relief.inputs['Strength'].default_value=.38
        relief.inputs['Distance'].default_value=.025 if texture==GRAIN else .045
        link(tex.outputs[0],relief.inputs['Height'])
        link(relief.outputs[0],bs.inputs['Normal'])
        patina=node('ValToRGB',-450,120)
        ramp=patina.color_ramp
        lo,hi=(.06,.58) if texture==GRAIN else (.46,.95)
        for e,k,pos in zip(ramp.elements,(.41,1.16),(lo,hi)):
            e.position=pos
            e.color=tuple(min(1,v*k) for v in c[:3])+(1,)
        link(tex.outputs[0],patina.inputs[0])
        link(patina.outputs[0],bs.inputs['Base Color'])
    return m

def palette():
    global bone,old,slate,ink,steel,brass,gold,blue,light,lapis,facet,ice,quartz
    bone=finish('01 | Cetacean ivory','f1eee2',.06,.49,'',FIBRE,scale=.54)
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
    mats={o:o.data.materials[0] for o in objects}
    colors=dict(R=(1,0,0),G=(0,1,0),B=(0,0,1))
    colors['']=(0,0,0)
    ids={k:emit('Linear ID '+k,c)[0] for k,c in colors.items()}
    for layer in layers:
        active=set(bpy.data.collections[layer['id']].objects)
        for o in objects:
            o.visible_camera=o in active
        pass_png(layer['id'],32 if size==512 else 40,denoise=True)
        for o in objects:
            o.data.materials[0]=ids[mats[o]['channel']]
        pass_png(layer['id']+'_rgb',12,True)
        for o in objects:
            o.data.materials[0]=mats[o]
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
    scene.cycles.samples=32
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
    (out/'audit'/(asset+'.json')).write_text(json.dumps(report,indent=2),encoding='utf8')
    bake()

