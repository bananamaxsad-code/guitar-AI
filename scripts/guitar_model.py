"""Build the original six-string teaching model. Run from the repository root.
blender --background --factory-startup --python scripts/guitar_model.py
All construction dimensions below are in millimetres.
"""
import bpy
import math
from mathutils import Vector
from pathlib import Path
from math import sin,cos,pi
root=Path.cwd()
(root/'design').mkdir(exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene=bpy.context.scene
scene.unit_settings.system='METRIC'
scene.unit_settings.scale_length=.001
def mat(name,rgb,metal=0,rough=.34):
    m=bpy.data.materials.new(name);m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value=(*rgb,1)
    p.inputs['Metallic'].default_value=metal
    p.inputs['Roughness'].default_value=rough
    m.diffuse_color=(*rgb,1)
    return m
def wood(name,lo,hi):
    m=mat(name,hi);n=m.node_tree.nodes;link=m.node_tree.links.new
    uv=n.new('ShaderNodeTexCoord');mapping=n.new('ShaderNodeMapping')
    mapping.inputs['Scale'].default_value=(2,72,8)
    noise=n.new('ShaderNodeTexNoise');noise.inputs['Scale'].default_value=3.0
    ramp=n.new('ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].color=(*lo,1);ramp.color_ramp.elements[1].color=(*hi,1)
    link(uv.outputs['Generated'],mapping.inputs['Vector']);link(mapping.outputs['Vector'],noise.inputs[0 if noise.noise_dimensions=='1D' else 'Vector'])
    link(noise.outputs['Fac'],ramp.inputs['Fac']);link(ramp.outputs[0],n.get('Principled BSDF').inputs['Base Color'])
    return m
spruce=wood('Honey spruce',(.22,.047,.009),(.86,.43,.105))
rose=wood('Rosewood',(.018,.004,.002),(.128,.047,.023))
shell=wood('Mahogany',(.032,.009,.003),(.25,.054,.016))
brass=mat('Bronze',(.78,.45,.16),.78,.22)
silver=mat('Nickel',(.64,.66,.68),.85,.19)
cream=mat('Bone',(.94,.83,.62))
pearl=mat('Pearl',(.82,.92,.89),.12)
black=mat('Interior',(.004,.002,.001))
dark=mat('Velvet',(.009,.013,.018))
def finish(o,name,m,b=0):
    o.name=name;o.data.materials.append(m)
    if b:
        bev=o.modifiers.new('Round edges','BEVEL');bev.width=b;bev.segments=3
    return o
def cube(name,loc,dimensions,m,b=0):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc);o=bpy.context.object;o.dimensions=dimensions
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    return finish(o,name,m,b)
def cyl(name,loc,r,h,m,b=0):
    bpy.ops.mesh.primitive_cylinder_add(vertices=64,radius=r,depth=h,location=loc)
    return finish(bpy.context.object,name,m,b)
def wire(name,points,r,m):
    c=bpy.data.curves.new(name,'CURVE');c.dimensions='3D';c.bevel_depth=r;c.bevel_resolution=3
    s=c.splines.new('POLY');s.points.add(len(points)-1)
    for p,v in zip(s.points,points):p.co=(*v,1)
    o=bpy.data.objects.new(name,c);scene.collection.objects.link(o)
    return finish(o,name,m)
def slab(name,points,z,h,m,b=0):
    n=len(points);v=[(x,y,t) for t in (z,z+h) for x,y in points]
    faces=[tuple(reversed(range(n))),tuple(range(n,2*n))]+[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]
    mesh=bpy.data.meshes.new(name);mesh.from_pydata(v,[],faces);mesh.update()
    o=bpy.data.objects.new(name,mesh);scene.collection.objects.link(o);return finish(o,name,m,b)
# Smooth mirrored bouts through measured half-widths.
profile=[(-862,0),(-852,85),(-815,153),(-750,190),(-683,196),(-630,180),(-553,134),(-514,127),(-456,143),(-410,133),(-370,83),(-357,0)]
outline=[]
for i in range(len(profile)-1):
    p,q,r,s=[Vector(profile[min(max(j,0),len(profile)-1)]) for j in (i-1,i,i+1,i+2)]
    for j in range(14):
        t=j/14
        point=.5*(2*q+(-p+r)*t+(2*p-5*q+4*r-s)*t*t+(-p+3*q-3*r+s)*t*t*t)
        outline.append(tuple(point))
outline.append(profile[-1])
outline=outline+[(x,-y) for x,y in outline[-2:0:-1]]
outline.reverse()
body=slab('Body',outline,-102,96,shell,3)
binding=slab('Binding',outline,-6,6,cream,1.2)
top=slab('Soundboard',[(x*.99-6,y*.984) for x,y in outline],-.5,1.2,spruce,.4)
# Bore an actual soundhole in all three layers.
tool=cyl('Cut',(-510,0,0),49,105,black)
for obj in (body,binding,top):
    cut=obj.modifiers.new('Soundhole','BOOLEAN');cut.object=tool;cut.operation='DIFFERENCE'
    bpy.context.view_layer.objects.active=obj;bpy.ops.object.modifier_apply(modifier=cut.name)
bpy.data.objects.remove(tool,do_unlink=True)
cyl('Shadow',(-510,0,-12),49.2,1,black)
for r,m,w in [(51,rose,1),(54,cream,1.6),(56,brass,1.1),(60,rose,2.4),(65,rose,.7)]:
    wire('Rosette',[(-510+r*cos(i*pi/96),r*sin(i*pi/96),.86) for i in range(193)],w,m)
slab('Neck',[(-378,-28),(10,-21),(10,21),(-378,28)],-20,21,shell,7)
slab('Fingerboard',[(-445,-29),(0,-22),(0,22),(-445,29)],1,6.2,rose,1)
cube('Nut',(1.5,0,6),(3,44,8),cream,.65)
cube('Bridge',(-655,0,4),(30,155,8),rose,3.8)
cube('Saddle',(-648,0,10),(2.6,76,6),cream,.8)
def distance(n):return 648*(1-2**(-n/12))
for i in range(1,21):
    d=distance(i);half=22+7*d/445
    wire('Fret %02d'%i,[(-d,-half,7.6),(-d,half,7.6)],.95,silver)
    if i in (3,5,7,9,12,15,17,19):
        for y in ([-8,8] if i==12 else [0]):cyl('Dot',(-(d+distance(i-1))/2,y,7.26),2.65,.18,pearl)
slab('Headstock',[(0,-21),(35,-34),(160,-37),(175,-28),(175,28),(160,37),(35,34),(0,21)],-12,16,shell,3)
for i in range(6):
    k=min(i,5-i);side=1 if i<3 else -1
    x=55+42*k;y=side*23
    cyl('Tuning post',(x,y,7),4,13,silver,.45)
    cyl('Washer',(x,y,5),7,1.6,brass,.3)
    wire('Key shaft',[(x,y,-4),(x,side*44,-4)],2.3,silver)
    cube('Key',(x,side*48,-4),(18,9,11),silver,4)
    a=(2.5-i)*7.1;b=(2.5-i)*11
    cyl('Pin',(-663,b,8.5),3.35,3,cream,.8)
    wire('String %d'%(6-i),[(-663,b,10),(-648,b,13),(0,a,10),(x,y,9)],(.67,.54,.42,.31,.2,.16)[i],brass if i<4 else silver)
cube('Ground',(-350,0,-109),(3500,3500,10),dark)
def point(o,target):o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
for pos,power,color in [((-560,-380,750),9000000,(1,.85,.66)),((-200,470,455),6000000,(.58,.8,1)),((320,-150,240),1600000,(1,.94,.87))]:
    bpy.ops.object.light_add(type='AREA',location=pos);o=bpy.context.object;o.data.energy=power;o.data.color=color;o.data.shape='DISK';o.data.size=480;point(o,(-350,0,0))
bpy.ops.object.camera_add(location=(-430,-465,1130));camera=bpy.context.object;point(camera,(-345,-30,-15));camera.data.type='ORTHO';camera.data.ortho_scale=1220;camera.data.clip_end=5000
scene.camera=camera;scene.world=bpy.data.worlds.new('Studio');scene.world.color=(.24,.24,.24)
scene.render.engine='CYCLES';scene.cycles.samples=6;scene.cycles.use_denoising=True
scene.render.resolution_x=1480;scene.render.resolution_y=664;scene.render.resolution_percentage=100
scene.render.filepath='//../assets/images/instrument.png'
bpy.ops.wm.save_as_mainfile(filepath=str(root/'design/Guitar.blend'),compress=True,relative_remap=False)
bpy.ops.render.render(write_still=True)
