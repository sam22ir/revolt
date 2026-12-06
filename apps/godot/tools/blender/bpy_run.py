"""Runs a Blender script (camp_render.py and the like) from the `bpy` Python module, where no Blender 5 program is installed:

  python3 -m venv ~/bpyenv && ~/bpyenv/bin/pip install bpy==5.1.2 OpenImageIO numpy     (once, about 1 GB)
  ~/bpyenv/bin/python tools/blender/bpy_run.py tools/blender/camp_render.py stills plot   (from apps/godot)

The script reads its arguments after "--", as it does under `blender -b -P script -- args`. The Ubuntu Blender (4.0) cannot run
camp_render.py (it needs Blender 5 and its OpenImageIO); it is only for the glTF exporters."""
import os, runpy, sys
script = os.path.abspath(sys.argv[1])
sys.argv = ["blender", "--"] + sys.argv[2:]
sys.path.insert(0, os.path.dirname(script))
runpy.run_path(script, run_name="__main__")
