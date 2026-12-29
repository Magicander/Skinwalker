# Generator offline. Metry, Godot Y-up. Bez bpy i dodatkowych pakietów.
import math as m
from random import Random

def root_mesh(variant, x, z, yaw, radius, height, mid=False):
    '''Zwraca wierzchołki świata XYZ, UV, trójkąty. height(x,z) zwraca Y gruntu.'''
    rng=Random(37701+variant%16)
    length=min(3.2,max(1.05,radius*rng.uniform(6,10)))
    thickness=min(.18,max(.055,radius*.42))
    phase=rng.uniform(-1,1)
    bend=rng.uniform(.09,.20)*(-1 if variant%2 else 1)
    def main(t):
        return length*t,bend*length*m.sin(4*t+phase)*t
    paths=[(main,length,thickness,0)]
    for k in range(1+variant%3):
        at=.24+.17*k+rng.uniform(-.04,.04)
        u,v=main(at)
        angle=rng.uniform(.43,1.08)*(-1 if (k+variant)%2 else 1)
        size=length*rng.uniform(.28,.50)
        def fork(t,u=u,v=v,a=angle,s=size):
            return u+s*t*m.cos(a),v+s*t*m.sin(a+.18*m.sin(5*t))
        paths.append((fork,size,thickness*(1-at)*.54,at))
    vertices=[]; uv=[]; faces=[]
    c,s=m.cos(yaw),m.sin(yaw)
    for path,L,R,start in paths:
        n=(9 if mid else 18) if not start else (5 if mid else 10)
        sides=5 if mid else 8
        for i in range(n+1):
            t=i/n
            u,v=path(t)
            p,q=path(t+.001)
            a=yaw+m.atan2(q-v,p-u)
            r=R*(1-.96*t)**1.18
            h=.18+.30*m.sin(8*t+phase)-1.9*t**6
            for j in range(sides+1):
                b=2*m.pi*j/sides
                w=r*m.cos(b)
                X=x+c*u-s*v-w*m.sin(a)
                Z=z+s*u+c*v+w*m.cos(a)
                join=thickness*(1-.96*start)**1.18*(.18+.30*m.sin(8*start+phase)-1.9*start**6)
                lift=(join-R*(.18+.30*m.sin(phase)))*(1-t)**5 if start else 0.
                Y=float(height(X,Z))+lift+r*(h+.84*m.sin(b))-.035*t**8
                k=len(vertices)
                vertices.append((X,Y,Z));uv.append((L*t/.8,j/sides))
                if i and j:
                    d=sides+1
                    faces.extend([(k-d-1,k-d,k),(k-d-1,k,k-1)])
    return vertices,uv,faces

if __name__=='__main__':
    for i in range(16):
        for mid in (False,True):
            v,u,f=root_mesh(i,12,4,.72,.28,lambda x,z:.14*x-.07*z,mid)
            assert len(v)==len(u) and all(0<=j<len(v) for tri in f for j in tri)
            assert all(m.isfinite(j) for p in v for j in p)
            assert max(y-.14*x+.07*z for x,y,z in v)<.21
            assert v==root_mesh(i,12,4,.72,.28,lambda x,z:.14*x-.07*z,mid)[0]

