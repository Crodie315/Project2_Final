"""
Burning Empire State Building - Maya -> FBX -> Godot pipeline test (Dec 1)

Builds a placeholder: a box skinned to 3 joints, with two animation clips
("sway" frames 1-24, "bend" frames 25-48), then exports:

  pipeline_test_all_clips.fbx   both clips as separate takes in one file
  pipeline_test_sway.fbx        one clip per file, same skeleton
  pipeline_test_bend.fbx

Run it in Maya's Script Editor (Python tab): open this file and press Execute All.
It asks for an export folder: pick  <your Godot project>/art/pipeline_test
Maya stays in centimeters on purpose; Godot converts the units on import.

Then in Godot, double-click each FBX > Advanced Import Settings and check:
  1. Do the two takes in the all_clips file show up as two separate animations?
  2. If not, the one-FBX-per-clip files are the fallback (that's the usual way).
"""
import os

import maya.cmds as cmds
import maya.mel as mel

CLIPS = [("sway", 1, 24), ("bend", 25, 48)]


def build_test_rig():
    cmds.file(new=True, force=True)
    cmds.currentUnit(linear="cm", time="film")  # 24 fps, centimeters

    box = cmds.polyCube(name="testBox", width=20, height=90, depth=20, subdivisionsHeight=9)[0]
    cmds.move(0, 45, 0, box)

    cmds.select(clear=True)
    root = cmds.joint(name="root_jnt", position=(0, 0, 0))
    mid = cmds.joint(name="mid_jnt", position=(0, 45, 0))
    top = cmds.joint(name="top_jnt", position=(0, 90, 0))
    cmds.skinCluster(root, mid, top, box, toSelectedBones=True, maximumInfluences=2, name="testBox_skin")

    joints = [root, mid, top]

    def key(joint, attr, frame, value):
        cmds.setKeyframe(joint, attribute=attr, time=frame, value=value)

    # Rest pose keys on every clip boundary so clips don't bleed into each other.
    for _name, start, end in CLIPS:
        for j in joints:
            for attr in ("rotateX", "rotateZ"):
                key(j, attr, start, 0)
                key(j, attr, end, 0)

    # "sway": side to side
    key(mid, "rotateZ", 7, 25)
    key(top, "rotateZ", 7, 25)
    key(mid, "rotateZ", 18, -25)
    key(top, "rotateZ", 18, -25)

    # "bend": forward bend, like reaching for a ledge
    key(mid, "rotateX", 36, 40)
    key(top, "rotateX", 36, 35)

    cmds.playbackOptions(minTime=1, maxTime=48)
    return box, root


def export_fbx(path, box, root, takes):
    if not cmds.pluginInfo("fbxmaya", query=True, loaded=True):
        cmds.loadPlugin("fbxmaya")
    mel.eval("FBXResetExport")
    mel.eval("FBXExportSkins -v true")
    mel.eval("FBXExportShapes -v true")
    mel.eval("FBXExportBakeComplexAnimation -v true")
    mel.eval("FBXExportInputConnections -v false")
    mel.eval("FBXExportUpAxis y")
    mel.eval("FBXExportSplitAnimationIntoTakes -c")
    for name, start, end in takes:
        mel.eval('FBXExportSplitAnimationIntoTakes -v "{}" {} {}'.format(name, start, end))
    cmds.select([box, root], replace=True)
    mel.eval('FBXExport -f "{}" -s'.format(path.replace("\\", "/")))
    print("Exported:", path)


def run():
    folder = cmds.fileDialog2(fileMode=3, caption="Export folder (e.g. <godot project>/art/pipeline_test)")
    if not folder:
        print("Cancelled.")
        return
    folder = folder[0]
    box, root = build_test_rig()
    export_fbx(os.path.join(folder, "pipeline_test_all_clips.fbx"), box, root, CLIPS)
    for clip in CLIPS:
        export_fbx(os.path.join(folder, "pipeline_test_{}.fbx".format(clip[0])), box, root, [clip])
    cmds.confirmDialog(title="Pipeline test", message="Exported 3 FBX files to:\n" + folder, button=["OK"])


run()
