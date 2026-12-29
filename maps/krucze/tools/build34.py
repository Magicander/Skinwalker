"""Regenerate Krucze 3.4 from the fixed 3.1 field, or repeat only layout and checks."""
from pathlib import Path
import argparse, datetime, shutil, sys, subprocess, os

parser=argparse.ArgumentParser()
parser.add_argument("--stage34",action="store_true",required=True)
parser.add_argument("--verify-only",action="store_true")
parser.add_argument("--godot",type=Path,required=True)
parser.add_argument("--blender",type=Path)
args=parser.parse_args()
godot=args.godot.resolve(strict=True)
root=Path(__file__).resolve().parents[3]
os.chdir(root)
base=root/"maps/krucze"
tools=base/"tools"
work=base/".build34"
out=base/"etap34"
report=base/"raport/etap34"
for p in (work,out/"meshes",report/"logs"):p.mkdir(exist_ok=True,parents=True)
(work/".gdignore").touch(exist_ok=True)

def run(*cmd):
    print("Running",*cmd,flush=True)
    subprocess.run([str(token) for token in cmd],check=True,cwd=root)

def engine(script,*options,render=False):
    mode=["--resolution","320x240","--disable-vsync"] if render else ["--headless","--fixed-fps","60"]
    suffix="-reverse" if "--reverse" in options else ""
    log=report/"logs"/("verify-"+script.replace("/","-")+suffix+".txt")
    run(godot,"--path",root,"--log-file",log,*mode,"--script","res://maps/krucze/"+script+".gd",
        "--","--stage34",*options)
    if "ERROR:" in log.read_text(encoding="utf-8",errors="replace"):
        raise RuntimeError("Review "+str(log))

def python(script,*opts):
    run(sys.executable,"-X","utf8",tools/(script+".py"),"--stage34",*opts)

if not args.verify_only:
    if not args.blender:parser.error("--blender is needed for mesh generation")
    blender=args.blender.resolve(strict=True)
    backup=work/("saved-"+datetime.datetime.now().strftime("%Y%m%d-%H%M%S"))
    shutil.copytree(out,backup/"etap34")
    for item in report.iterdir():
        if item.is_file() and item.suffix!=".zip":shutil.copyfile(item,backup/item.name)
engine("tools/ground34","--read")
if args.verify_only:
    for f in ["atlas.json","library.json"]:shutil.copyfile(report/f,work/f)
else:
    run(blender,"-b","--factory-startup","--python-exit-code","1","--python",tools/"models34.py","--","--stage34")
    engine("tools/library34")
    engine("tools/crowns34",render=True)
    python("layout34")
    engine("tools/pack34")
python("layout34","--verify")
python("audit34")
for testcase in ["forest_resources","check","check34","deck31","forest_check","routes"]:
    engine("tests/"+testcase)
engine("tests/routes","--reverse")
print("Stage 3.4 verification passed. GPU benchmarks are separate.",flush=True)
