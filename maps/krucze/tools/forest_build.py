"""Offline orchestrator. Run with the Python bundled with Blender or another Python + NumPy."""
import argparse
import datetime
from pathlib import Path
import shutil
import subprocess
import sys

parser=argparse.ArgumentParser()
parser.add_argument("--stage3",action="store_true",required=True)
parser.add_argument("--godot",type=Path,required=True)
parser.add_argument("--blender",type=Path)
parser.add_argument("--verify-only",action="store_true")
args=parser.parse_args()
root=Path(__file__).resolve().parents[3]
base=root/"maps/krucze"
tools=base/"tools"
work=base/".checks"
work.mkdir(exist_ok=True)
godot=args.godot.resolve(strict=True)
if not args.verify_only:
    if args.blender is None: parser.error("Provide --blender for a full rebuild")
    blender=args.blender.resolve(strict=True)
    backup=work/("saved-"+datetime.datetime.now().strftime("%Y%m%d-%H%M%S"))
    print("Preserving existing resources in",backup,flush=True)
    for folder in ("forest","raport/etap3"):
        if (base/folder).is_dir(): shutil.copytree(base/folder,backup/folder)

def run(*cmd):
    print("Running",*cmd,flush=True)
    subprocess.run([str(s) for s in cmd],cwd=root,check=True)

def engine(script,*options,render=False):
    mode=["--resolution","320x240","--disable-vsync"] if render else ["--headless","--fixed-fps","60"]
    log=work/("build-"+script.replace("/","-")+".log")
    run(godot,"--path",root,"--log-file",log,*mode,"--script","res://maps/krucze/"+script,
        "--","--stage3",*options)
    lines=log.read_text(encoding="utf-8",errors="replace")
    if "ERROR:" in lines: raise RuntimeError("Review "+str(log))

if not args.verify_only:
    engine("tools/forest_ground.gd","--read","--layers")
    run(blender,"-b","--factory-startup","--python-exit-code","1","--python",tools/"forest_mesh.py","--","--stage3")
    engine("tools/forest_library.gd")
    engine("tools/crowns.gd",render=True)
    run(sys.executable,"-X","utf8",tools/"forest_layout.py","--stage3")
elif (work/"atlas.json").is_file():
    engine("tools/forest_ground.gd","--read")

if (work/"atlas.json").is_file():
    run(sys.executable,"-X","utf8",tools/"forest_layout.py","--stage3","--verify")
else:
    print("Installed-resource checks only. Full rebuild required to reproduce placement.",flush=True)
if not args.verify_only:
    engine("tools/forest_ground.gd","--write")
    engine("tools/forest_pack.gd")

engine("tests/forest_resources.gd")
engine("tests/check.gd")
engine("tests/routes.gd")
engine("tests/routes.gd","--reverse")
engine("tests/forest_check.gd")
print("Stage 3 checks passed.",flush=True)

