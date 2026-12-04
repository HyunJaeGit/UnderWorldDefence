import bpy, math, os
from mathutils import Vector
asset_dir = os.path.dirname(os.path.abspath(__file__))
out = os.path.join(asset_dir, '..', '..', 'docs')
scene=bpy.context.scene
scene.render.engine='BLENDER_EEVEE'; scene.render.resolution_x=1440; scene.render.resolution_y=760; scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG'; scene.render.film_transparent=False
scene.world.color=(0.025,0.04,0.055)
for a in list(scene.objects):
 if a.type in {'CAMERA','LIGHT'}: bpy.data.objects.remove(a,do_unlink=True)
def mat(n,c,metal=0,emit=0):
 m=bpy.data.materials.new(n);m.diffuse_color=(*c,1);m.use_nodes=True;p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Metallic'].default_value=metal;p.inputs['Roughness'].default_value=.58
 if emit:p.inputs['Emission Color'].default_value=(*c,1);p.inputs['Emission Strength'].default_value=emit
 return m
floor=(.035,.055,.07,1)
def cube(n,loc,size,m,bev=.04):
 bpy.ops.mesh.primitive_cube_add(size=1,location=loc);o=bpy.context.object;o.name=n;o.dimensions=size;bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);o.data.materials.append(m)
 if bev: b=o.modifiers.new('Bevel','BEVEL');b.width=bev;b.segments=2;o.modifiers.new('Weighted normals','WEIGHTED_NORMAL')
 return o
# reopen both and normalize uniform 0.66, as instantiated by Godot
for fn,label,x in [('soul_foundry.blend','영혼 제련소 · 강화소',-2.25),('afterlife_pawnshop.blend','저승 전당포',2.25)]:
 bpy.ops.wm.open_mainfile(filepath=os.path.join(asset_dir, fn))
 # Set up a self-contained review scene while preserving source via subsequent separate open/render procedure.
 objs=[o for o in bpy.context.scene.objects if o.type not in {'CAMERA','LIGHT'}]
 for o in objs:o.scale*=.66;o.location*=.66;o.location.x+=x
 scene=bpy.context.scene
 # add staging deck
 bpy.ops.mesh.primitive_cube_add(size=1,location=(x,0,-.02));pl=bpy.context.object;pl.dimensions=(2.1,1.85,.16);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);pl.data.materials.append(mat('Deck '+fn,(.11,.16,.18)))
 # Add title via text facing camera and rotate to upright camera-aligned
 bpy.ops.object.text_add(location=(x,-1.5,2.65));t=bpy.context.object;t.data.body=label;t.data.size=.25;t.data.extrude=.002;t.data.materials.append(mat('Title '+fn,(.85,.90,.88),0,1.0));t.rotation_euler=(math.pi/2,0,0)
# objects from last mainfile contain only second model: first one does not survive open_mainfile; load first blend as linked objects
# restore assembled models by importing GLB files instead, deterministic scene composition
for ob in list(bpy.context.scene.objects):
 if ob.type not in {'CAMERA','LIGHT'}: bpy.data.objects.remove(ob,do_unlink=True)
for fn,x in [('soul_foundry.glb',-2.25),('afterlife_pawnshop.glb',2.25)]:
 bpy.ops.import_scene.gltf(filepath=os.path.join(asset_dir, fn))
 imported=[o for o in bpy.context.selected_objects]
 root=[]
 for o in imported:
  o.scale*=.66;o.location*=.66;o.location.x+=x
 # staging floor
 bpy.ops.mesh.primitive_cube_add(size=1,location=(x,0,-.02));pl=bpy.context.object;pl.dimensions=(2.1,1.85,.16);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);pl.data.materials.append(mat('Review dark floor',(.035,.055,.07)))
 bpy.ops.object.text_add(location=(x,-1.5,2.25));t=bpy.context.object;t.data.body='강화소' if 'foundry' in fn else '전당포';t.data.size=.27;t.data.extrude=.003;t.data.materials.append(mat('Gold Label '+fn,(.88,.82,.63),0,.5));t.rotation_euler=(math.pi/2,0,0)
bpy.ops.object.camera_add(location=(6,-11,7));cam=bpy.context.object;cam.data.type='ORTHO';cam.data.ortho_scale=9.0;cam.rotation_euler=(Vector((0,0,1.2))-cam.location).to_track_quat('-Z','Y').to_euler();bpy.context.scene.camera=cam
for loc,power,size,col in [((-4,-5,7),1100,6,(.58,.78,1)),((4,-1,5),950,5,(1,.58,.28)),((0,4,5),800,4,(.35,.65,1))]:
 bpy.ops.object.light_add(type='AREA',location=loc);l=bpy.context.object;l.data.energy=power;l.data.shape='DISK';l.data.size=size;l.data.color=col;l.rotation_euler=(Vector((0,0,1))-l.location).to_track_quat('-Z','Y').to_euler()
bpy.context.scene.render.filepath=os.path.join(out,'buildings-review.png');bpy.ops.render.render(write_still=True)



