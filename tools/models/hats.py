"""Hüte der achtzehn Orte und zwei besondere. Alle sitzen auf dem Kopf des Läufers."""
import math
from mk import *
import robot as rb
OLD={'straw':'stroh','bobble':'muetze','top':'zylinder','cone':'kegel','propeller':'propeller','cap':'kappe'}
ALL=['straw','bobble','top','lantern','flowers','cone','sunflower','propeller','wrap','captain','bucket','mill','feather','beehive','acorn','wizard','tricorn','stars','crown','halo']
WH='paint:#efe9dc'; NV='cloth:#27364f'; GD='brass:#d9a63c'
def ring(z,r,n,f):
    for i in range(n):
        a=math.tau*i/n
        with at((math.cos(a)*r,math.sin(a)*r,z),(0,0,math.degrees(a))): f(i)
def put(kind,A,k):
    with at(k=k):
        if kind in OLD: rb.hat(OLD[kind],A,.285); return
        with at((0,.0,.285),(6,0,0),1.06): SHAPES[kind](A)
def lantern(A):
    loft([(-.03,.2,.2),(-.01,.205,.205)],rb.DK,10,bevel=.005); cyl(.085,.17,'glow:#ffb347:3.2',(0,0,.09),n=8)
    ring(.09,.1,6,lambda i:box((.014,.014,.19),rb.DK,bevel=0)); loft([(.18,.14,.14),(.25,.05,.05),(.275,.02,.02)],A,8,bevel=.005)
def flowers(A):
    C=['#f2c230','#e86a8a','#f2efe6','#8a6ad0']
    def one(i):
        box((.06,.04,.03),'cloth:#4f7a3c',(-.01,0,-.01),(0,0,20),bevel=.006)
        for q in range(5):
            b=math.tau*q/5; ball(.024,'cloth:'+C[i%4],(.012+.03*math.cos(b),.03*math.sin(b),.03),n=5)
        ball(.018,'cloth:#c8842d',(.012,0,.045),n=5)
    loft([(-.025,.185,.19),(.0,.19,.195)],'cloth:#4f7a3c',12,bevel=.006); ring(-.0,.185,9,one)
def sunflower(A):
    ring(.03,.17,14,lambda i:box((.17,.075,.014),'cloth:#f2b82e',(.02,0,0),(0,-22,0),bevel=.004)); loft([(.0,.15,.15),(.05,.14,.14),(.075,.08,.08)],'cloth:#5a3a22',12,bevel=.008)
    box((.05,.09,.012),'cloth:#4f7a3c',(.17,-.1,-.03),(0,20,-30),bevel=.004)
def wrap(A):
    for i in range(4): loft([(-.05+i*.04,.2-i*.022,.205-i*.022),(-.01+i*.04,.205-i*.022,.21-i*.022),(.01+i*.04,.18-i*.022,.185-i*.022)],'cloth:#e6d3ae' if i%2 else 'cloth:#d9bd8c',10,bevel=.008)
    ball(.035,A,(0,-.17,.05),n=7); box((.12,.02,.26),'cloth:#d9bd8c',(.1,.19,-.12),(8,0,-14),bevel=.005)
def captain(A):
    loft([(-.04,.185,.19),(.03,.19,.195)],NV,12,bevel=.006); loft([(.03,.2,.205),(.07,.25,.255),(.1,.235,.24),(.115,.1,.1)],WH,12,bevel=.01); box((.27,.16,.02),'paint:#1c1c22',(0,-.23,-.025),(16,0,0),bevel=.006)
    ball(.035,GD,(0,-.2,.03),n=6); loft([(-.045,.189,.194),(-.03,.191,.196)],GD,12,bevel=.002)
def bucket(A):
    loft([(-.05,.215,.22),(.17,.16,.165),(.18,.155,.16)],'steel:#aeb6bc',12,bevel=.005); loft([(-.055,.225,.23),(-.035,.225,.23)],'steel:#8d969c',12,bevel=.003); loft([(.06,.196,.201),(.09,.19,.195)],A,12,bevel=.002)
    for i in range(9):
        a=math.pi*i/8; ball(.012,'steel:#8d969c',(math.cos(a)*.21,-.05-.16*math.sin(a),-.03-.05*math.sin(a)),n=5)
def mill(A):
    loft([(-.03,.18,.185),(.0,.17,.175),(.2,.1,.1)],'plaster:#eadfc8',8,bevel=.008); loft([(.2,.12,.12),(.29,.02,.02)],A,8,bevel=.006); box((.05,.02,.09),'wood:#7a4a28',(0,-.155,.05),(-20,0,0),bevel=.003)
    with at((0,-.13,.19),(90,0,20)):
        cyl(.02,.03,rb.DK,(0,0,0),n=6)
        for i in range(4):
            with at((0,0,.015),(0,0,90*i)): box((.012,.2,.01),'wood:#7a4a28',(0,.1,0),bevel=0); box((.055,.14,.006),'cloth:#f2efe6',(.03,.12,0),bevel=0)
def feather(A):
    loft([(-.03,.27,.3),(-.015,.275,.305)],'cloth:#4d6b45',12,bevel=.005); loft([(-.02,.17,.18),(.09,.13,.16),(.12,.06,.11)],'cloth:#4d6b45',10,bevel=.01); loft([(-.012,.176,.186),(.02,.17,.18)],'leather:#5a3a22',10,bevel=.003)
    with at((.16,.02,.02),(-24,28,0)):
        box((.05,.012,.3),'cloth:#efe9dc',(0,.02,.17),top=(.4,1),bevel=.004); box((.052,.013,.07),A,(0,.02,.33),top=(.2,1),bevel=.003); cyl(.005,.32,'wood:#d8c9a0',(0,.02,.14),n=5)
def beehive(A):
    for i,r in enumerate((.19,.2,.185,.15,.09)): loft([(-.05+i*.058,r*.93,r*.93),(-.02+i*.058,r,r),(.008+i*.058,r*.93,r*.93)],'straw:#dfa93a',12,bevel=.004)
    cyl(.035,.03,'paint:#24262c',(0,-.19,.03),(90,0,0),n=8)
    for x,y,z in((.2,-.1,.14),(-.17,-.13,.21)): ball(.022,'paint:#f2c230',(x,y,z),n=6); box((.05,.02,.004),'paint:#eef4f8',(x,y+.012,z+.022),(0,0,30),bevel=0)
def acorn(A):
    loft([(-.04,.2,.205),(.0,.215,.22),(.07,.18,.185),(.12,.09,.095)],'wood:#7d5230',12,bevel=.01); ring(.0,.2,14,lambda i:ball(.028,'wood:#6a4226',(0,0,0),n=5)); ring(.055,.185,12,lambda i:ball(.026,'wood:#7d5230',(0,0,0),n=5)); cyl(.018,.09,'wood:#5a3a22',(.0,0,.16),(12,0,0),n=6)
def wizard(A):
    loft([(-.03,.3,.31),(-.015,.305,.315)],'cloth:#4b3a78',14,bevel=.005); loft([(-.02,.18,.185),(.12,.12,.125,.0,.01),(.25,.06,.065,.0,.05),(.33,.02,.02,.0,.12)],'cloth:#4b3a78',10,bevel=.008); loft([(-.012,.185,.19),(.03,.17,.175)],A,10,bevel=.003)
    for a,z in((-1.5,.09),(-.6,.14),(-2.5,.16)): ball(.018,'glow:#ffe28a:2.0',(.14*math.cos(a),.14*math.sin(a),z),n=4)
def tricorn(A):
    loft([(-.03,.17,.175),(.07,.15,.155),(.09,.08,.08)],'leather:#33241c',10,bevel=.01)
    for a in(90,210,330):
        with at((0,0,-.01),(0,0,a)): box((.02,.4,.13),'leather:#3b2a20',(.165,0,.05),(0,24,0),top=(1,.55),bevel=.008); box((.022,.36,.016),GD,(.2,0,.115),(0,24,0),bevel=.002)
    ball(.03,A,(0,-.21,.07),n=6)
def star(r,m):
    V=[((r if i%2==0 else r*.45)*math.sin(i*math.pi/5),0,(r if i%2==0 else r*.45)*math.cos(i*math.pi/5)) for i in range(10)]
    obj([(x,-.012,z) for x,_,z in V]+[(x,.012,z) for x,_,z in V],[tuple(range(10))[::-1],tuple(range(10,20))]+[(i,(i+1)%10,10+(i+1)%10,10+i) for i in range(10)],m,.002)
def stars(A):
    loft([(-.03,.183,.188),(-.005,.186,.191)],A,12,bevel=.004)
    for s in(-1,1):
        with at((s*.09,0,-.0),(0,s*16,0)):
            cyl(.007,.2,'steel:#c8ccd2',(0,0,.1),n=5)
            with at((0,0,.24)): star(.07,'glow:#ffd75a:2.6')
def crown(A):
    loft([(-.03,.18,.185),(.05,.19,.195)],GD,12,bevel=.004); ring(.05,.188,6,lambda i:box((.016,.09,.1),GD,(0,0,.045),top=(1,.1),bevel=.002)); ring(.015,.195,6,lambda i:ball(.02,'crystal:#ffb347:2.4' if i%2 else 'crystal:#5ad0e8:2.0',n=5))
def halo(A):
    ring(.17,.21,20,lambda i:box((.03,.07,.03),'glow:#ffd98a:3.4',bevel=.004)); ring(.17,.27,10,lambda i:box((.07,.012,.012),'glow:#ffb347:2.6',(.02,0,0),bevel=0))
SHAPES=dict(lantern=lantern,flowers=flowers,sunflower=sunflower,wrap=wrap,captain=captain,bucket=bucket,mill=mill,feather=feather,beehive=beehive,acorn=acorn,wizard=wizard,tricorn=tricorn,stars=stars,crown=crown,halo=halo)
