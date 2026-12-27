from kit import *
DK='steel:#3a3d44'; JT='steel:#70757c'; RB='rubber:#1c1c20'; BR='brass:#c9964a'
def sun_core(r=.075):
    """Sonnenkern: leuchtende Linse mit kurzen Strahlen aus Messing. Zeigt zugleich die Energie."""
    cyl(r*1.3,.045,DK,r=(90,0,0),n=16); ring(r*1.12,r*.13,BR,(0,-.024,0),(90,0,0),16,6)
    ball(r*.92,'glow:#ffad3d:3.2',(0,-.016,0),12,(1,.38,1),smooth=True)
    for i in range(8):
        with at((0,-.028,0),(0,i*45,0)): box((r*.16,.02,r*.34),BR,(0,0,r*1.32),top=(.4,1),bevel=.002)
def shoe(P,A,k=1.0):
    loft([(0,.115*k,.215*k,0,-.055),(.035,.12*k,.22*k,0,-.055),(.045,.11*k,.205*k,0,-.05)],RB,8,bevel=.008,sq=.7)
    loft([(.045,.108*k,.2*k,0,-.05),(.10,.105*k,.19*k,0,-.04),(.155,.085*k,.12*k,0,.0),(.20,.078*k,.09*k,0,.02)],P,8,bevel=.012,sq=.7)
    box((.17*k,.09,.035),A,(0,-.17*k,.098*k),(18,0,0)); box((.19*k,.05,.05),DK,(0,.075,.10))
def hand(P,s,grip=0.0):
    box((.10,.12,.10),DK,(0,0,-.05)); box((.045,.128,.085),P,(s*.045,0,-.045))
    for i in range(3):
        with at((0,(i-1)*.041,-.10),(0,s*(18+grip*55),0)):
            box((.045,.034,.07),JT,(0,0,-.03)); 
            with at((0,0,-.066),(0,s*(20+grip*50),0)): box((.04,.032,.055),DK,(0,0,-.02))
    with at((-s*.02,-.065,-.045),(35,s*10,0)): box((.04,.04,.085),JT,(0,0,-.03))
def limb_leg(P,A,hip,knee,foot,style,side):
    with at(r=(hip,side*4,0)):
        ball(.065,DK,n=8); L=.27 if style!='kessel' else .19
        loft([(-.03,.05,.055),(-L*.55,.062,.066),(-L+.02,.045,.05)],JT if style=='kurier' else P,6,bevel=.008)
        if style=='kurier': box((.085,.03,L*.62),P,(0,-.055,-L*.5),bevel=.01)
        with at((0,0,-L),(knee,0,0)):
            cyl(.052,.115,BR if style=='kessel' else DK,r=(0,90,0),n=10); box((.075,.035,.085),A,(0,-.055,0),bevel=.01)
            S=.27 if style!='kessel' else .17
            loft([(-.045,.052,.056),(-.10,.082,.09,0,.008),(-S*.75,.075,.078),(-S,.05,.054)],P,8,bevel=.012,sq=.4)
            box((.05,.015,S*.45),DK,(0,-.083,-S*.5),bevel=.004)
            with at((0,0,-S-.17),(foot,0,0)): shoe(P if style!='kurier' else 'paint:#ece7dc',A,1.2 if style!='laeufer' else 1.05)
def limb_arm(P,A,side,sh,sp,el,style,grip,tw=0):
    with at(r=(sh,side*-sp,0)):
        ball(.075,DK,n=8)
        loft([(-.045,.085,.09),(.02,.10,.10),(.075,.075,.08),(.10,.03,.035)],P,6,(side*.02,0,.0),bevel=.014)
        cyl(.036,.2,JT,(0,0,-.13),n=8); cyl(.05,.05,RB,(0,0,-.11),n=8)
        with at((0,0,-.235),(el,0,tw)):
            cyl(.047,.10,DK,r=(0,90,0),n=8)
            k=1.2 if style=='kessel' else 1.08
            loft([(-.03,.045,.048),(-.075,.07*k,.075*k),(-.2,.092*k,.095*k),(-.225,.08*k,.085*k)],P,8,bevel=.012,sq=.5)
            loft([(-.165,.1*k,.103*k),(-.195,.102*k,.105*k)],A,8,bevel=.005,sq=.5)
            with at((0,0,-.225),k=1.35*k): hand(P,side,grip)
def head(P,A,face,style):
    cyl(.05,.1,RB,(0,0,-.02),n=10); cyl(.062,.02,JT,(0,0,0),n=10)
    if style=='kessel':
        loft([(.02,.13,.12),(.05,.19,.175),(.2,.2,.185),(.3,.165,.15),(.345,.08,.075)],P,10,bevel=.016); fy=-.178; fz=.155; w=.25; h=.2
        for z in (.06,.235): loft([(z-.008,.197,.183),(z+.008,.197,.183)],BR,10,bevel=.003)
        cyl(.03,.06,BR,(0,0,.365),n=8)
    elif style=='laeufer':
        loft([(.02,.085,.10,0,-.01),(.07,.13,.16,0,-.02),(.17,.15,.19,0,-.005),(.25,.125,.165,0,.02),(.3,.06,.09,0,.05)],P,8,bevel=.014,sq=.3); fy=-.196; fz=.135; w=.23; h=.17
        for s in (-1,1):
            with at((s*.13,.06,.2),(-38,s*12,0)): box((.018,.07,.24),A,(0,0,.08),top=(1,.35),bevel=.005)
    else:
        loft([(.015,.12,.13),(.05,.17,.18),(.14,.195,.205),(.25,.185,.195),(.33,.135,.145),(.365,.06,.07)],P,8,bevel=.018,sq=.45); fy=-.206; fz=.155; w=.27; h=.2
        box((.075,.36,.035),A,(0,.015,.335),bevel=.012); box((.075,.035,.2),A,(0,.2,.21),(-8,0,0),bevel=.012)
        with at((-.2,.03,.23),(-25,-16,0)): cyl(.012,.3,JT,(0,0,.12),n=6); ball(.03,'glow:%s:2.5'%A.split(':')[1],(0,0,.28),n=8)
    # Gesichtsplatte: eine matte Fläche, auf die man malt
    loft([(-.02,w*.56,h*.6),(.0,w*.6,h*.64),(.016,w*.53,h*.57)],'paint:#24262c' if face[1]=='d' else 'paint:#efe9dc',8,(0,fy+.006,fz),(90,0,0),bevel=.006,sq=.6)
    quad(w*1.06,w*1.06*.8,'decal:'+face,(0,fy-.0135,fz))
    for s in (-1,1):
        x={'kessel':.2,'laeufer':.142}.get(style,.195)
        cyl(.055,.04,A,(s*x,.02,.15),(0,90,0),n=10); cyl(.03,.055,DK,(s*x,.02,.15),(0,90,0),n=8)
def hat(kind,A,z):
    with at((0,-.005,z),(6,0,0),1.06):
        if kind=='kappe':
            loft([(-.04,.185,.19),(.03,.18,.185),(.085,.12,.13),(.1,.03,.03)],A,10,bevel=.008); box((.27,.22,.022),'paint:#c8372d',(0,-.27,-.02),(8,0,0),bevel=.006); ball(.018,'paint:#efe9dc',(0,0,.105),n=6)
        elif kind=='stroh':
            loft([(-.03,.36,.36),(-.015,.365,.365)],'straw:#d9b25f',14,bevel=.004); loft([(-.02,.175,.18),(.08,.155,.16),(.1,.11,.115)],'straw:#e2bf70',10,bevel=.01); loft([(-.012,.18,.185),(.025,.176,.181)],A,10,bevel=.003)
        elif kind=='kegel':
            box((.33,.33,.025),'paint:#e8602c',(0,0,-.035)); loft([(-.02,.13,.13),(.34,.032,.032)],'paint:#e8602c',10,bevel=.006); loft([(.09,.102,.102),(.17,.082,.082)],'paint:#f2efe6',10,bevel=.002)
        elif kind=='zylinder':
            loft([(-.03,.25,.25),(-.01,.25,.25)],'cloth:#26232b',14,bevel=.005); loft([(-.01,.15,.155),(.24,.17,.175)],'cloth:#26232b',12,bevel=.008); loft([(.0,.155,.16),(.045,.158,.163)],A,12,bevel=.003)
        elif kind=='propeller':
            for i in range(4):
                pass
            loft([(-.05,.17,.175),(.02,.165,.17),(.07,.11,.115),(.085,.03,.03)],A,10,bevel=.008); cyl(.01,.07,JT,(0,0,.11),n=6)
            for s in (-1,1): box((.17,.045,.008),'paint:#f2c230',(s*.085,0,.145),(s*18,0,20),bevel=.002)
        elif kind=='muetze':
            loft([(-.07,.19,.195),(-.01,.195,.2)],'cloth:#e9e2d2',12,bevel=.012); loft([(-.02,.183,.188),(.06,.16,.165),(.13,.07,.075)],'cloth:'+A.split(':')[1],12,bevel=.008); ball(.045,'cloth:#e9e2d2',(0,0,.155),n=8)
        elif kind=='krone':
            pass
def torso(P,A,style):
    if style=='kessel':
        loft([(-.03,.11,.10),(.03,.2,.18),(.18,.245,.22),(.33,.225,.2),(.42,.14,.13)],P,10,bevel=.018)
        for z in (.05,.31): loft([(z-.012,.237 if z>.2 else .215,.212 if z>.2 else .193),(z+.012,.237 if z>.2 else .222,.212 if z>.2 else .2)],BR,10,bevel=.004)
        with at((0,-.225,.18)): sun_core(.085)
        for s in (-1,1): tube([(s*.09,.17,.1),(s*.09,.25,.13),(s*.09,.27,.25),(s*.1,.27,.5)],.03,BR,8); cyl(.042,.04,DK,(s*.1,.27,.5),n=8)
        return .44,.25,.33
    if style=='laeufer':
        loft([(-.04,.085,.075),(.05,.10,.09),(.18,.15,.12),(.32,.185,.125),(.38,.10,.09)],P,8,bevel=.014,sq=.35)
        box((.05,.05,.3),A,(0,.115,.2),bevel=.01); 
        with at((0,-.128,.26)): sun_core(.055)
        for s in (-1,1): box((.06,.02,.12),DK,(s*.075,-.1,.13),(0,s*-14,0),bevel=.005)
        return .39,.2,.33
    loft([(-.03,.125,.10),(.05,.15,.12),(.2,.205,.15),(.33,.215,.15),(.385,.13,.11)],P,8,bevel=.018,sq=.5)
    # offene Weste aus Leder erinnert an die Jacke des Kuriers
    for s in (-1,1):
        box((.12,.03,.32),'leather:#2a2328',(s*.135,-.142,.2),(0,s*-6,0),bevel=.01); box((.03,.036,.3),A,(s*.072,-.146,.21),(0,s*-9,0),bevel=.006)
        box((.05,.13,.055),'leather:#2a2328',(s*.13,-.02,.385),(0,s*22,0),bevel=.012)
    box((.36,.03,.33),'leather:#2a2328',(0,.15,.2),bevel=.012)
    with at((0,.17,.21)): quad(.22,.24,'decal:bolt',r=(0,0,180))
    with at((0,-.15,.22)): sun_core(.05)
    return .395,.235,.32
POSES={
 'lässig':dict(lean=0,hipL=-4,kneeL=4,hipR=8,kneeR=10,shL=-12,elL=-28,spL=10,shR=14,elR=-20,spR=16,head=(4,0,-10),turn=0),
 'stolz':dict(lean=-3,hipL=0,kneeL=0,hipR=0,kneeR=0,shL=10,elL=-75,spL=34,shR=10,elR=-75,spR=34,head=(-4,0,8),turn=0),
 'winkt':dict(lean=0,hipL=2,kneeL=2,hipR=-6,kneeR=8,shL=0,elL=-15,spL=12,shR=-12,elR=-25,spR=150,head=(0,8,0),turn=0),
 'board':dict(lean=16,hipL=-48,kneeL=62,hipR=-22,kneeR=60,shL=-52,elL=-30,spL=30,shR=36,elR=-42,spR=42,head=(-14,0,0),turn=0),
 'sitzt':dict(lean=0,hipL=-82,kneeL=70,hipR=-78,kneeR=84,shL=16,elL=-14,spL=14,shR=-30,elR=-40,spR=8,head=(-6,6,14),turn=0),
 'bike':dict(lean=38,hipL=-66,kneeL=92,hipR=-66,kneeR=92,shL=-88,elL=-18,spL=16,shR=-88,elR=-18,spR=16,head=(-32,0,0),turn=0)}
def robot(case,accent,face,hatk=None,style='kurier',pose='lässig',grip=.3,**kw):
    P='paint:'+case;A='paint:'+accent; q={**POSES[pose],**kw}
    L=.27+.27+.17 if style!='kessel' else .19+.17+.17
    with at((0,0,L if pose not in('sitzt','bike') else 0)):
        w=.105 if style!='kessel' else .13
        loft([(-.07,.10,.085),(-.01,.15,.115),(.05,.13,.105)],DK,8,bevel=.012,sq=.5); box((.12,.03,.07),A,(0,-.118,-.0),bevel=.008)
        for s,h,k in ((-1,q['hipL'],q['kneeL']),(1,q['hipR'],q['kneeR'])):
            with at((s*w,0,-.02)): limb_leg(P,A,h,k,-(h+k) if pose!='bike' else 10,style,s)
        with at((0,0,.05),(q['lean'],0,q['turn'])):
            for i in range(3): cyl(.09-.004*(i%2),.022,RB,(0,0,.012+i*.026),n=10)
            with at((0,0,.10)):
                t,sx,sz=torso(P,A,style)
                for s,a,e,sp in ((-1,q['shL'],q['elL'],q['spL']),(1,q['shR'],q['elR'],q['spR'])):
                    with at((s*(sx+.03),0,sz)): limb_arm(P,A,s,a,sp,e,style,grip)
                with at((0,-.01,t),q['head'],1.22):
                    head(P,A,face,style)
                    if hatk: hat(hatk,A,{'kessel':.32,'laeufer':.285}.get(style,.355))
def board(kind,P,A):
    P='paint:'+P;A='paint:'+A
    def deck(m,w=.17,l=.62,t=.035,z=0): 
        V=[(math.copysign(abs(math.cos(a))**.75,math.cos(a))*w,math.copysign(abs(math.sin(a))**.8,math.sin(a))*l) for a in [math.tau*(i+.5)/16 for i in range(16)]]
        f=lambda y:max(0,abs(y)-l*.62)**1.4*.5
        obj([(x,y,z+f(y)) for x,y in V]+[(x*.93,y*.97,z+t+f(y)) for x,y in V],[tuple(range(16))[::-1],tuple(range(16,32))]+[(i,(i+1)%16,16+(i+1)%16,16+i) for i in range(16)],m,.008)
    if kind=='planke':
        deck('wood:#b0713c'); 
        for y in(-.2,.2): box((.33,.07,.008),A,(0,y,.036),bevel=0)
        box((.33,.03,.008),'paint:#efe9dc',(0,.27,.036),bevel=0); box((.33,.03,.008),'paint:#efe9dc',(0,-.27,.036),bevel=0)
        for y in(-.36,.36): box((.2,.09,.05),DK,(0,y,-.03)); box((.22,.05,.02),'glow:#69e0ff:4',(0,y,-.06),bevel=0)
    elif kind=='gleiter':
        deck(P,.15,.72); box((.05,.78,.012),A,(0,0,.036),bevel=.003); box((.2,.05,.012),A,(0,-.33,.036),bevel=.003)
        for s in(-1,1): box((.05,.42,.05),A,(s*.17,.2,.0),(0,0,s*-5),top=(.7,.8)); cyl(.032,.12,BR,(s*.17,.43,.0),(90,0,0),n=8); cyl(.024,.02,'glow:#69e0ff:6',(s*.17,.495,0),(90,0,0),n=8)
    elif kind=='kessel':
        deck(BR,.18,.5,.03); deck(P,.15,.44,.02,.028)
        for s in(-1,1): tube([(s*.18,-.4,-.0),(s*.21,0,-.02),(s*.18,.4,.0)],.022,BR,8)
        ring(.09,.016,BR,(0,0,.05)); ball(.075,'glow:#ffad3d:3.2',(0,0,.046),12,(1,1,.3),smooth=True)
    else:
        for s in(-1,1): loft([(-.6,.06,.012),(-.45,.09,.022),(.4,.085,.022),(.55,.05,.012)],P,6,(s*.095,0,0),(90,0,0),bevel=.006); box((.15,.12,.05),A,(s*.095,.18,0),bevel=.004); box((.15,.04,.05),'paint:#efe9dc',(s*.095,.3,0),bevel=.004)
        for y in(-.3,.3): box((.2,.07,.03),DK,(0,y,-.01)); box((.11,.05,.016),'glow:#ff7ad9:4',(0,y,-.034),bevel=0)
