"""Local-space mesh primitives and rigid articulated transforms. Y up, +Z forward."""
import numpy as np
from math import sin,cos,sqrt,pi,radians,atan2,acos
from functools import lru_cache
F=np.float32
def v(*x):return np.array(x,dtype=F)
def unit(a):return a/max(1e-8,np.linalg.norm(a))
def trans(x=0,y=0,z=0):
 m=np.eye(4,dtype=F);m[:3,3]=x,y,z;return m
def sc(x,y=None,z=None):return np.diag(v(x,x if y is None else y,x if z is None else z,1))
def rx(a):
 c,s=cos(a),sin(a);return np.array(((1,0,0,0),(0,c,-s,0),(0,s,c,0),(0,0,0,1)),F)
def ry(a):
 c,s=cos(a),sin(a);return np.array(((c,0,s,0),(0,1,0,0),(-s,0,c,0),(0,0,0,1)),F)
def rz(a):
 c,s=cos(a),sin(a);return np.array(((c,-s,0,0),(s,c,0,0),(0,0,1,0),(0,0,0,1)),F)
def up(y):
 y=unit(y);x=unit(np.cross(y,(0,0,1) if abs(y[2])<.97 else (1,0,0)))
 m=trans();m[:3,:3]=np.stack([x,y,np.cross(x,y)],1);return m
def segment(a,b):return trans(*a)@up(v(*b)-v(*a))
def sat(t):return max(0,min(1,t))
def sm(t):
 u=sat(t);return u*u*(3-2*u)
def ease(t,a,b):return sm((t-a)/(b-a))
def bell(t,a,b,d=.3):return ease(t,a,a+d)*(1-ease(t,b-d,b))
@lru_cache(None)
def col(s):
 if isinstance(s,tuple):return v(*s)
 s=s.strip('#');return np.array([int(s[i:i+2],16) for i in (0,2,4)],F)/255.
parts=[];inds=[];names={};offset=0;matrices=[];current=0
def node(name):
 global current
 if name not in names:
  names[name]=len(names);matrices.append(trans())
 current=names[name]
def setpose(name,m):
 matrices[names[name]]=m
def emit(mesh,c,m=None,mat=0):
 global offset
 p,n,f=mesh
 if m is not None:
  r=m[:3,:3];p=p@r.T+m[:3,3];n=n@np.linalg.inv(r)
 n=n/np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1.e-8)
 arr=np.empty((len(p),11),F);arr[:,:3]=p;arr[:,3:6]=n;arr[:,6:9]=col(c);arr[:,9]=mat;arr[:,10]=current
 parts.append(arr);inds.append(f+offset);offset+=len(p)
def geometry():return np.concatenate(parts),np.concatenate(inds).astype('u4')
@lru_cache(None)
def grid(rows,cols,loop=True):
 a=np.arange((rows-1)*cols,dtype=np.int32).reshape(-1,cols)
 b=np.roll(a,-1,1)
 if not loop:a=a[:,:-1];b=b[:,:-1]
 return np.stack((a,b,b+cols,a,b+cols,a+cols),-1).ravel()
def surf(p,normal=None,loop=True):
 if normal is None:
  dr=np.gradient(p,axis=0);ds=(np.roll(p,-1,1)-np.roll(p,1,1)) if loop else np.gradient(p,axis=1)
  normal=np.cross(ds,dr)
 return p.reshape(-1,3),normal.reshape(-1,3),grid(*p.shape[:2],loop)
@lru_cache(None)
def sphere(n):
 a=np.linspace(-pi/2+.0004,pi/2-.0004,n//2+1)[:,None]
 b=np.arange(n)[None,:]*(2*pi/n)
 p=np.stack(np.broadcast_arrays(np.cos(a)*np.sin(b),np.sin(a),np.cos(a)*np.cos(b)),2).astype(F)
 return surf(p,p)
def ball(o,s,c,mat=0,n=20,rot=None):
 if np.isscalar(s):s=(s,s,s)
 m=trans(*o)
 if rot is not None:m=m@rot
 emit(sphere(n),c,m@sc(*s),mat)
def rings(profile,c,mat=0,n=28,origin=(0,0,0),rot=None):
 a=np.arange(n)*2*pi/n;p=[]
 for row in profile:
  y,r=row[:2];z=row[2] if len(row)>2 else r;dz=row[3] if len(row)>3 else 0;dx=row[4] if len(row)>4 else 0
  p.append(np.stack([np.sin(a)*r+dx,np.full(n,y),np.cos(a)*z+dz],1))
 emit(surf(np.array(p,F)),c,trans(*origin)@(rot if rot is not None else trans()),mat)
@lru_cache(None)
def tube(n,r):
 a=np.arange(n)*2*pi/n
 x=np.sin(a);z=np.cos(a)
 p=np.array([np.stack([x*k,x*0+y,z*k],1) for y,k in [(0,.001),(0,1),(0,1),(1,r),(1,r),(1,.001)]],F)
 norm=p*0;norm[:2,:,1]=-1;norm[-2:,:,1]=1;norm[2:4,:,0]=x;norm[2:4,:,2]=z;norm[2:4,:,1]=1-r
 return surf(p,norm)
def stick(a,b,r,c,mat=0,r2=None,n=12):
 d=v(*b)-v(*a);h=np.linalg.norm(d)
 if h<.00001:return
 emit(tube(n,1. if r2 is None else r2/r),c,segment(a,b)@sc(r,h,r),mat)
def spline(lines,steps):
 q=np.array(lines,F)
 if steps<=1:return q
 q=np.concatenate([q[:1],q,q[-1:]],0)
 a,b,c,d=[q[i:len(q)-3+i,None] for i in range(4)]
 t=np.arange(steps)[None,:,None]/steps
 pts=.5*(2*b+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t**3)
 return np.concatenate((pts.reshape(-1,q.shape[-1]),q[-1:]),0)
def path(line,r,c,mat=0,n=8,steps=4,flat=1.,normal=(0,0,1)):
 if np.isscalar(r):r=[r]*len(line)
 q=spline([(*p,w) for p,w in zip(line,r)],steps)
 pts=q[:,:3];w=np.maximum(q[:,3:],.00012)
 z=np.gradient(pts,axis=0);z/=np.maximum(.00001,np.linalg.norm(z,axis=1)[:,None])
 x=np.cross(z,normal);bad=np.linalg.norm(x,axis=1)<.01;x[bad]=np.cross(z[bad],(0,1,0));x/=np.maximum(.00001,np.linalg.norm(x,axis=1)[:,None])
 y=np.cross(x,z);theta=(np.arange(n)*2*pi/n)[None,:,None]
 a=x[:,None]*np.sin(theta);b=y[:,None]*np.cos(theta)
 p=pts[:,None]+w[:,None]*(a+b*flat)
 emit(surf(np.array(p,F),np.array(a+b/flat,F)),c,None,mat)
@lru_cache(None)
def cube():
 verts=[];norm=[];faces=[]
 for ax in range(3):
  for sign in [-1,1]:
   i=len(verts)
   for x,y in [(-1,-1),(1,-1),(1,1),(-1,1)]:
    verts.append(np.roll([sign,x,y],ax));norm.append(np.roll([sign,0,0],ax))
   faces.extend([i,i+1,i+2,i,i+2,i+3])
 return np.array(verts,F)*.5,np.array(norm,F),np.array(faces,'i')
def box(o,s,c,mat=0,rot=None):
 m=trans(*o)
 if rot is not None:m=m@rot
 emit(cube(),c,m@sc(*s),mat)
def hoop(o,r,th,c,mat=1,rot=None,n=32,ratio=1):
 a=np.arange(n+1)*2*pi/n;b=np.arange(8)*pi/4
 p=np.stack(np.broadcast_arrays(np.sin(a[:,None])*(r+th*np.cos(b)),th*np.sin(b),np.cos(a[:,None])*(r*ratio+th*np.cos(b))),2)
 norm=np.stack(np.broadcast_arrays(np.sin(a[:,None])*np.cos(b),np.sin(b),np.cos(a[:,None])*np.cos(b)),2)
 emit(surf(p,norm),c,trans(*o)@(rot if rot is not None else trans()),mat)
node('world')
