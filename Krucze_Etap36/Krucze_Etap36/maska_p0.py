"""Maska P0. Współrzędne świata X,Z w metrach. Bez zależności Godot."""
from pathlib import Path
import json, math
D=json.loads(Path(__file__).with_name("P0.json").read_text(encoding="utf8"))
P=D["approx_XZ_m"]
def distance_p0(x,z):
    """Ujemna wewnątrz. Do testu obrysu użyj distance_p0(x,z) <= promień."""
    inside=False
    best=float("inf")
    for (a,b),(c,d) in zip(P,P[1:]+P[:1]):
        if (b>z)!=(d>z) and x<(c-a)*(z-b)/(d-b)+a: inside=not inside
        u,v=c-a,d-b
        t=max(0,min(1,((x-a)*u+(z-b)*v)/max(1e-12,u*u+v*v)))
        best=min(best,math.hypot(x-a-t*u,z-b-t*v))
    return -best if inside else best
if __name__=="__main__":
    assert all(distance_p0(*q)<0 for q in D["anchors_XZ"].values())
    assert all(distance_p0(*q)<=0 for q in D["red_marks_approx_XZ"])
    assert distance_p0(-135,110)>0
