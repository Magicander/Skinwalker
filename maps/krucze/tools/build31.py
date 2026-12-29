"""Offline orchestrator. Run with the Python bundled with Blender or another Python + NumPy."""
import argparse
import datetime
from pathlib import Path
import shutil
import subprocess
import sys

parser=argparse.ArgumentParser()
parser.add_argument("--stage31",action="store_true",required=True)
parser.add_argument("--godot",type=Path,required=True)
parser.add_argument("--blender",type=Path)
parser.add_argument("--verify-only",action="store_true")
args=parser.parse_args()
root=Path(__file__).resolve().parents[3]
base=root/"maps/krucze"
tools=base/"tools"
work=base/".build31"
work.mkdir(exist_ok=True)
(work/".gdignore").touch(exist_ok=True)
report=base/"raport/etap31"
report.mkdir(exist_ok=True,parents=True)
for name in ("terrain","wood","meshes","ground"):(base/"etap31"/name).mkdir(parents=True,exist_ok=True)
godot=args.godot.resolve(strict=True)
if not args.verify_only:
    if args.blender is None: parser.error("Provide --blender for a full rebuild")
    blender=args.blender.resolve(strict=True)
    backup=work/("saved-"+datetime.datetime.now().strftime("%Y%m%d-%H%M%S"))
    print("Preserving existing resources in",backup,flush=True)
    for folder in ("etap31","raport/etap31"):
        if (base/folder).is_dir(): shutil.copytree(base/folder,backup/folder,ignore=shutil.ignore_patterns("*.zip","before","after","trial","balanced","nofog","prototype"))

def run(*cmd):
    print("Running",*cmd,flush=True)
    subprocess.run([str(s) for s in cmd],cwd=root,check=True)

def engine(script,*options,render=False):
    mode=["--resolution","320x240","--disable-vsync"] if render else ["--headless","--fixed-fps","60"]
    log=report/"logs"/("verify-"+script.replace("/","-")+("-reverse" if "--reverse" in options else "")+".log")
    log.parent.mkdir(exist_ok=True)
    run(godot,"--path",root,"--log-file",log,*mode,"--script","res://maps/krucze/"+script,
        "--","--stage31",*options)
    lines=log.read_text(encoding="utf-8",errors="replace")
    if "ERROR:" in lines: raise RuntimeError("Review "+str(log))

def python(tool,*opts):
    run(sys.executable,"-X","utf8",tools/tool,"--stage31",*opts)

engine("tools/ground31.gd","--read")
if not args.verify_only:
    run(blender,"-b","--factory-startup","--python-exit-code","1","--python",tools/"models31.py","--","--stage31")
    engine("tools/ground31.gd","--layers","--wood")
    engine("tools/library31.gd")
    engine("tools/crowns31.gd",render=True)
    python("decks31.py")
    engine("tools/decks31.gd")
    python("layout31.py")
    for f in ["atlas.json","library.json","oak_near","split_near"]:
        shutil.copyfile(work/f,report/f)
else:
    # Only the small inventory and two meshes are needed to repeat placement & footprint checks.
    for f in ["atlas.json","library.json","oak_near","split_near"]:
        shutil.copyfile(report/f,work/f)
python("layout31.py","--verify")
python("audit31.py")
if not args.verify_only:
    engine("tools/ground31.gd","--write")
    engine("tools/pack31.gd")
    python("usage31.py")
for testcase in ["forest_resources","check","deck31","forest_check","routes"]:
    engine("tests/"+testcase+".gd")
engine("tests/routes.gd","--reverse")
print("Current scene verification passed. GPU benchmarks are separate.",flush=True)
