"""Blender --background arte/poses_armas/agarres_fps.blend --python arte/poses_armas/exportar_poses.py

Lee las acciones editadas en Blender, convierte sus espacios de reposo al rig
original de Godot y exporta solo las rotaciones/anclajes usados en ejecucion.
No regenera poses ni reemplaza las ediciones del artista.
"""
import bpy
import json
import math
from pathlib import Path
from mathutils import Matrix

C=Matrix.Rotation(math.pi/2,4,'X')
CI=C.inverted()
NAMES=['Puno','Cuchillo','Pistola','Escopeta','Ametralladora']

def rows(m):return [[round(v,8) for v in row] for row in m]
def quaternion(m):
    q=m.to_quaternion().normalized()
    return [q.x,q.y,q.z,q.w]

output={'version':1,'rig':'res://modelos/arms_rig.glb',
        'source':'arte/poses_armas/agarres_fps.blend','poses':[]}
for idx,name in enumerate(NAMES):
    scene=bpy.data.scenes[f'{idx+1:02d}_{name}']
    bpy.context.window.scene=scene
    scene.frame_set(1)
    rig=next(o for o in scene.objects if o.type=='ARMATURE')
    correction={n:Matrix(v) for n,v in json.loads(rig['conversion_reposo']).items()}
    pose={n:CI@pb.matrix@correction[n].inverted()@C for n,pb in rig.pose.bones.items()}
    sk=CI@rig.matrix_world@C
    weapon=next((o for o in scene.objects if o.get('arma')==idx),None) if idx else None
    w=CI@weapon.matrix_world@C if weapon else Matrix.Identity(4)
    local={n:pose[pb.parent.name].inverted()@pose[n] if pb.parent else pose[n]
           for n,pb in rig.pose.bones.items()}
    output['poses'].append({
        'name':name,'index':idx,
        'rotations':{n:quaternion(m) for n,m in local.items() if n.startswith(('f_','thumb','palm'))},
        'right_hand_model':quaternion(pose['hand.R']),
        'left_hand_model':quaternion(pose['hand.L']),
        'left_shoulder_position':list(local['shoulder.L'].translation),
        'weapon_socket':rows((sk@pose['hand.R']).inverted()@w),
        'left_socket':rows(w.inverted()@sk@pose['hand.L']) if idx in (3,4) else None,
    })
out=Path(bpy.data.filepath).with_name('agarres.json')
out.write_text(json.dumps(output,indent=2),encoding='utf-8')
print('EXPORTACION_BLENDER',len(output['poses']),'poses',out)
