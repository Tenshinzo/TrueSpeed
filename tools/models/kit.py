"""Baukasten: kantige Modelle mit Fasen, Material steckt im Namen (art:farbe:extra)."""
import bpy, math, random
from mathutils import Matrix, Vector, Euler, noise
import numpy as np
stack=[Matrix()]
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True); stack[:]=[Matrix()]
class at:
    def __init__(s,p=(0,0,0),r=(0,0,0),k=1.0):
        s.m=Matrix.Translation(p)@Euler([math.radians(a) for a in r]).to_matrix().to_4x4()@Matrix.Diagonal((k,k,k,1) if not hasattr(k,'__len__') else (*k,1))
    def __enter__(s): stack.append(stack[-1]@s.m)
    def __exit__(s,*a): stack.pop()
def mat(n): return bpy.data.materials.get(n) or bpy.data.materials.new(n)
def edge_of(m):
    k=m.split(':')
    return {'paint':'edge:'+k[1],'steel':'steel:#a9adb2','brass':'brass:#f0c680','concrete':m,'rust':m}.get(k[0],m) if len(k)>1 else m
def obj(V,F,m,bevel=0.0,smooth=False,seg=1,ang=30,uv=None):
    me=bpy.data.meshes.new('m'); me.from_pydata([tuple(v) for v in V],[],F); me.validate()
    o=bpy.data.objects.new('o',me); bpy.context.scene.collection.objects.link(o)
    me.materials.append(mat(m)); me.materials.append(mat(edge_of(m)))
    if uv:
        l=me.uv_layers.new(name='UVMap')
        for p in me.polygons:
            for li in p.loop_indices: l.data[li].uv=uv[me.loops[li].vertex_index]
    import bmesh
    b=bmesh.new(); b.from_mesh(me); bmesh.ops.remove_doubles(b,verts=b.verts,dist=1e-5)
    if len(F)>2 and uv is None and not smooth=='open': bmesh.ops.recalc_face_normals(b,faces=b.faces)
    b.to_mesh(me); b.free()
    for p in me.polygons: p.use_smooth=bool(smooth)
    o.matrix_world=stack[-1].copy()
    if bevel>0:
        d=o.modifiers.new('b','BEVEL'); d.width=bevel; d.segments=seg; d.limit_method='ANGLE'; d.angle_limit=math.radians(ang); d.material=1; d.harden_normals=False
    return o
def box(s,m,p=(0,0,0),r=(0,0,0),bevel=None,top=(1,1),shift=(0,0)):
    x,y,z=[a/2 for a in s]; tx,ty=top; sx,sy=shift
    V=[(-x,-y,-z),(x,-y,-z),(x,y,-z),(-x,y,-z),(-x*tx+sx,-y*ty+sy,z),(x*tx+sx,-y*ty+sy,z),(x*tx+sx,y*ty+sy,z),(-x*tx+sx,y*ty+sy,z)]
    F=[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
    with at(p,r): return obj(V,F,m,min(s)*0.09 if bevel is None else bevel)
def loft(R,m,n=8,p=(0,0,0),r=(0,0,0),bevel=0.01,turn=None,smooth=False,ang=20,sq=0.0):
    """Ringe [z, rx, ry, (ox, oy)], n Ecken. sq macht den Querschnitt eckiger."""
    t=math.pi/n if turn is None else turn; V=[];F=[]
    for q in R:
        z,rx,ry=q[:3]; ox,oy=q[3:5] if len(q)>4 else (0,0)
        for i in range(n):
            a=t+math.tau*i/n; c,s=math.cos(a),math.sin(a)
            if sq: 
                k=1/max(abs(c),abs(s)); k=1+(k-1)*sq; c*=k; s*=k
            V.append((c*rx+ox,s*ry+oy,z))
    for j in range(len(R)-1):
        for i in range(n): F.append((j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i))
    F.append(tuple(range(n))[::-1]); F.append(tuple((len(R)-1)*n+i for i in range(n)))
    with at(p,r): return obj(V,F,m,bevel,smooth,ang=ang)
def cyl(rad,h,m,p=(0,0,0),r=(0,0,0),n=12,bevel=None,r2=None):
    r2=rad if r2 is None else r2
    return loft([(-h/2,rad,rad),(h/2,r2,r2)],m,n,p,r,min(rad,h)*0.12 if bevel is None else bevel)
def ball(rad,m,p=(0,0,0),n=10,k=(1,1,1),bevel=0,smooth=False,rows=6,r=(0,0,0)):
    R=[(-math.cos(math.pi*(i+0.35)/(rows+0.7-1))*rad*k[2],math.sin(math.pi*(i+0.35)/(rows+0.7-1))*rad*k[0],math.sin(math.pi*(i+0.35)/(rows+0.7-1))*rad*k[1]) for i in range(rows)]
    return loft(R,m,n,p,r,bevel,smooth=smooth)
def ring(rad,w,m,p=(0,0,0),r=(0,0,0),n=16,k=8,arc=360):
    V=[];F=[];c=n if arc==360 else n+1
    for i in range(c):
        a=math.radians(arc)*i/n
        for j in range(k):
            b=math.tau*j/k; q=rad+w*math.cos(b); V.append((q*math.cos(a),q*math.sin(a),w*math.sin(b)))
    for i in range(n):
        for j in range(k): F.append((i*k+j,((i+1)%c)*k+j,((i+1)%c)*k+(j+1)%k,i*k+(j+1)%k))
    with at(p,r): return obj(V,F,m,0,k>5)
def tube(P,rad,m,n=6,smooth=True,close=True):
    P=[Vector(p) for p in P]; V=[];F=[]; up=Vector((0,0,1))
    for i,p in enumerate(P):
        d=(P[min(i+1,len(P)-1)]-P[max(i-1,0)]).normalized(); u=d.cross(up if abs(d.z)<.95 else Vector((1,0,0))).normalized(); v=d.cross(u)
        q=rad[i] if hasattr(rad,'__len__') else rad
        for j in range(n): a=math.tau*j/n; V.append(p+u*math.cos(a)*q+v*math.sin(a)*q)
    for i in range(len(P)-1):
        for j in range(n): F.append((i*n+j,i*n+(j+1)%n,(i+1)*n+(j+1)%n,(i+1)*n+j))
    if close: F.append(tuple(range(n))); F.append(tuple((len(P)-1)*n+j for j in range(n))[::-1])
    return obj(V,F,m,0,smooth)
def cable(a,b,sag,rad,m,n=12):
    a,b=Vector(a),Vector(b); return tube([a.lerp(b,i/n)-Vector((0,0,sag*4*(i/n)*(1-i/n))) for i in range(n+1)],rad,m,5)
def quad(w,h,m,p=(0,0,0),r=(0,0,0),bend=0.0,n=8):
    """Bildtafel, Vorderseite nach -Y, optional gebogen."""
    V=[];F=[];U=[]
    for j in range(2):
        for i in range(n+1):
            x=(i/n-.5)*w; V.append((x,bend*(2*x/w)**2,(j-.5)*h)); U.append((i/n,j))
    for i in range(n): F.append((i,i+1,n+2+i,n+1+i))
    with at(p,r): return obj(V,F,m,0,'open',uv=U)
def grid(f,x0,x1,y0,y1,nx,ny,m,smooth=True):
    V=[(x,y,f(x,y)) for y in np.linspace(y0,y1,ny) for x in np.linspace(x0,x1,nx)]
    F=[(j*nx+i,j*nx+i+1,(j+1)*nx+i+1,(j+1)*nx+i) for j in range(ny-1) for i in range(nx-1)]
    return obj(V,F,m,0,'open' if smooth else False)
def fbm(x,y,z=0,o=5): return noise.fractal(Vector((x,y,z)),0.9,2.1,o)
def rock(s,m,p,seed=0,n=9,flat=.75,r=(0,0,0)):
    rnd=random.Random(seed); R=[]
    rows=5
    V=[];F=[]
    for j in range(rows):
        t=j/(rows-1); rr=[.92,1.0,.93,.7,.38][j]
        for i in range(n):
            a=math.tau*i/n+j*.2; q=rr*(1+rnd.uniform(-.17,.17)); V.append((math.cos(a)*q*s,math.sin(a)*q*s*.85,(t-.15)*s*flat*1.3+rnd.uniform(-.06,.06)*s))
    for j in range(rows-1):
        for i in range(n): F.append((j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i))
    F.append(tuple(range(n))[::-1]); F.append(tuple((rows-1)*n+i for i in range(n)))
    with at(p,r): return obj(V,F,m,s*.045,ang=12)
def save(name):
    for k,ob in enumerate(list(bpy.data.objects)): ob.name=f'o{k}'
    # Nach Material zusammenfassen hält die Zahl der Zeichenaufrufe klein.
    bpy.context.view_layer.update(); dg=bpy.context.evaluated_depsgraph_get(); groups={}
    for o in bpy.data.objects:
        me=bpy.data.meshes.new_from_object(o.evaluated_get(dg)); me.transform(o.matrix_world)
        if o.matrix_world.determinant()<0: me.flip_normals()
        groups.setdefault('uv' if me.uv_layers else 'all',[]).append(me)
    sc=bpy.context.scene
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    objs=[]
    for k,ms in groups.items():
        for me in ms:
            o=bpy.data.objects.new('x',me); sc.collection.objects.link(o); objs.append((k,o))
    for k in groups:
        sel=[o for g,o in objs if g==k]
        with bpy.context.temp_override(active_object=sel[0],selected_editable_objects=sel,selected_objects=sel): bpy.ops.object.join()
    tri=sum(sum(len(p.vertices)-2 for p in o.data.polygons) for o in bpy.data.objects)
    bpy.ops.export_scene.gltf(filepath=f'/home/user/mood/glb/{name}.glb',export_format='GLB',export_yup=True,export_apply=False,export_materials='EXPORT')
    print(name,'Dreiecke',tri); return tri
