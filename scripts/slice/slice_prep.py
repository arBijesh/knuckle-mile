import bpy, numpy as np, json, sys, math, os
M='/Users/biju/KnuckleMile/_incoming/models/'; OUT=sys.argv[sys.argv.index('--')+1]; ONLY=sys.argv[sys.argv.index('--')+2:]
rng=np.random.default_rng(7)
def load(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=M+path)
    out={}
    for o in bpy.context.scene.objects:
        if o.type!='MESH': continue
        me=o.data; me.calc_loop_triangles()
        nt=len(me.loop_triangles); L=np.empty(nt*3,np.int32); me.loop_triangles.foreach_get('loops',L)
        mi=np.empty(nt,np.int32); me.loop_triangles.foreach_get('material_index',mi)
        vi=np.empty(len(me.loops),np.int32); me.loops.foreach_get('vertex_index',vi)
        co=np.empty(len(me.vertices)*3,np.float32); me.vertices.foreach_get('co',co); co=co.reshape(-1,3)
        n=np.empty(len(me.loops)*3,np.float32); me.corner_normals.foreach_get('vector',n); n=n.reshape(-1,3)
        uv=np.zeros(len(me.loops)*2,np.float32); me.uv_layers[0].uv.foreach_get('vector',uv); uv=uv.reshape(-1,2)
        W=np.array(o.matrix_world); p=co@W[:3,:3].T+W[:3,3]; R=W[:3,:3]; nn=n@np.linalg.inv(R); nn/=np.linalg.norm(nn,axis=1,keepdims=True)+1e-9
        c=vi[L]
        yup=lambda a: np.stack([a[:,0],a[:,2],-a[:,1]],1)
        P=yup(p[c]).reshape(-1,3,3); N=yup(nn[L]).reshape(-1,3,3); U=uv[L].copy(); U[:,1]=1-U[:,1]; U=U.reshape(-1,3,2)
        names=[m.material.name if m.material else '' for m in o.material_slots]
        # islands by position-welded connectivity
        key=np.round(p*20000).astype(np.int64); _,wid=np.unique(key,axis=0,return_inverse=True); wid=wid.reshape(-1)
        t=wid[c].reshape(-1,3); lab=np.arange(wid.max()+1)
        while True:
            m=np.minimum(np.minimum(lab[t[:,0]],lab[t[:,1]]),lab[t[:,2]]); old=lab.copy()
            for k in range(3): np.minimum.at(lab,t[:,k],m)
            lab=lab[lab]
            if (lab==old).all(): break
        _,isl=np.unique(lab[t[:,0]],return_inverse=True)
        out[o.name]=dict(P=P,N=N,U=U,mat=mi,names=names,isl=isl.reshape(-1))
    return out
def write(name,surfs,extra=None):
    """surfs: list of (surface name, P,N,U,C)"""
    meta={'surfaces':[]}; buf=b''
    for sn,P,N,U,C in surfs:
        if len(P)==0: continue
        a=np.concatenate([P.reshape(-1,3),N.reshape(-1,3),U.reshape(-1,2),C.reshape(-1,4)],1).astype(np.float32)
        q=np.round(a*4096).astype(np.int32); _,i,inv=np.unique(q,axis=0,return_index=True,return_inverse=True); inv=inv.reshape(-1); a=a[i]
        idx=inv.reshape(-1,3)[:,::-1].reshape(-1).astype(np.int32)  # Godot is clockwise
        s={'name':sn,'verts':len(a),'idx':len(idx),'off':len(buf)}
        for part in (a[:,0:3],a[:,3:6],a[:,6:8],a[:,8:12]): buf+=np.ascontiguousarray(part).tobytes()
        buf+=idx.tobytes(); meta['surfaces'].append(s)
        print('  ',name,sn,len(idx)//3,'tris',len(a),'verts','size',np.round(np.ptp(a[:,:3],axis=0),2),'min',np.round(a[:,:3].min(0),2))
    h=json.dumps(meta).encode(); open(f'{OUT}/{name}.raw','wb').write(np.array([len(h)],np.int32).tobytes()+h+buf)
def sel(d,m): return dict(P=d['P'][m],N=d['N'][m],U=d['U'][m],isl=d['isl'][m],mat=d['mat'][m],names=d['names'])
def split(d,gap=0.03):
    """plants laid out in a row -> list of plants standing on the origin"""
    P=d['P']; ext=np.ptp(P.reshape(-1,3),axis=0); ax=0 if ext[0]>ext[2] else 2
    ni=d['isl'].max()+1; lo=np.full(ni,1e9); hi=np.full(ni,-1e9)
    for k in range(3): np.minimum.at(lo,d['isl'],P[:,k,ax]); np.maximum.at(hi,d['isl'],P[:,k,ax])
    o=np.argsort(lo); grp=np.zeros(ni,int); g=0; end=-1e9
    for i in o:
        if lo[i]>end+gap: g+=1
        grp[i]=g; end=max(end,hi[i])
    out=[]
    for k in range(1,g+1):
        e=sel(d,grp[d['isl']]==k)
        if len(e['P'])<150: continue
        out.append(ground(e))
    return out
def ground(e):
    q=e['P'].reshape(-1,3); y0=q[:,1].min(); base=q[q[:,1]<y0+0.06*np.ptp(q[:,1])+0.01].mean(0)
    e['P']=(e['P']-np.array([base[0],y0,base[2]],np.float32)).astype(np.float32); return e
def rot(ax,ang):
    ax=np.array(ax,float); ax/=np.linalg.norm(ax); K=np.array([[0,-ax[2],ax[1]],[ax[2],0,-ax[0]],[-ax[1],ax[0],0]]); return np.eye(3)+math.sin(ang)*K+(1-math.cos(ang))*K@K
def place(e,R,s,t,off):
    return dict(P=(e['P']@R.T*s+t),N=e['N']@R.T,U=e['U'],isl=e['isl']+off,mat=e['mat'],names=e['names'])
def cat(L): return dict(P=np.concatenate([e['P'] for e in L]),N=np.concatenate([e['N'] for e in L]),U=np.concatenate([e['U'] for e in L]),isl=np.concatenate([e['isl'] for e in L]),mat=np.concatenate([e['mat'] for e in L]),names=L[0]['names'])
def reid(d): _,i=np.unique(d['isl'],return_inverse=True); d['isl']=i.reshape(-1); return d
def thin(d,frac,big=None,grow=1.0):
    """drop whole leaves at random and enlarge the rest so cover and colour stay the same"""
    reid(d); ni=d['isl'].max()+1; cnt=np.bincount(d['isl'],minlength=ni)
    keep=rng.random(ni)<frac
    if big is not None: keep|=cnt>=big
    small=np.ones(ni,bool) if big is None else cnt<big
    c=np.zeros((ni,3)); m=d['P'].mean(1)
    for k in range(3): c[:,k]=np.bincount(d['isl'],m[:,k],ni)/np.maximum(cnt,1)
    s=np.where(small,grow/math.sqrt(max(frac,1e-3)),1.0)
    P=(d['P']-c[d['isl']][:,None])*s[d['isl']][:,None,None]+c[d['isl']][:,None]
    e=dict(d); e['P']=P; return sel(e,keep[d['isl']])
def shade(d,bend=0.55,centre=0.35,seed=3):
    """vertex colour: r ambient occlusion, g per-leaf random, b sway, a unused; normals bent outward"""
    reid(d); P=d['P'].astype(float); q=P.reshape(-1,3); h=q[:,1].max(); c=np.array([np.median(q[:,0]),h*centre,np.median(q[:,2])])
    r=np.percentile(np.linalg.norm(q-c,axis=1),92); v=(P-c); L=np.linalg.norm(v,axis=2)
    ao=np.clip(0.18+0.82*np.clip(L/r,0,1)**1.6*(0.45+0.55*np.clip(P[:,:,1]/h*1.4,0,1)),0,1)
    o=v/(L[:,:,None]+1e-6); o[:,:,1]=o[:,:,1]*0.8+0.35
    N=d['N']; N=np.where((N*o).sum(2,keepdims=True)<0,-N,N); N=N*(1-bend)+o*bend; N/=np.linalg.norm(N,axis=2,keepdims=True)+1e-9
    rr=np.random.default_rng(seed).random(d['isl'].max()+1)[d['isl']]
    C=np.stack([ao,np.repeat(rr[:,None],3,1),np.clip(P[:,:,1]/max(h,0.01),0,1)**1.5,np.ones_like(ao)],2)
    return P,N,d['U'],C
def bush(plants,n,rad,hmin,hmax,tilt,seed,layers=1):
    r=np.random.default_rng(seed); L=[]; off=0
    for i in range(n):
        e=plants[r.integers(len(plants))]; h=np.ptp(e['P'][:,:,1]); a=r.random()*math.tau; q=math.sqrt(r.random())*rad
        lean=tilt*(q/rad)*(0.6+0.6*r.random()); R=rot([math.sin(a),0,-math.cos(a)],-lean)@rot([0,1,0],r.random()*math.tau)
        s=(hmin+(hmax-hmin)*r.random())*(1.0-0.35*(q/rad)**2)/h; y=0.0
        L.append(place(e,R,s,np.array([math.cos(a)*q,y-0.03,math.sin(a)*q]),off)); off+=e['isl'].max()+1
    return cat(L)
def dec(d,ratio):
    """edge-collapse decimation that keeps UVs; welds per island and UV"""
    if ratio>=1 or len(d['P'])<40: return d
    P=d['P'].reshape(-1,3); U=d['U'].reshape(-1,2)
    _,i,inv=np.unique(np.round(np.concatenate([P*20000,np.repeat(d['isl'],3)[:,None]],1)).astype(np.int64),axis=0,return_index=True,return_inverse=True); inv=inv.reshape(-1)
    f=inv.reshape(-1,3); ok=(f[:,0]!=f[:,1])&(f[:,1]!=f[:,2])&(f[:,0]!=f[:,2]); f=f[ok]; U3=d['U'][ok]
    me=bpy.data.meshes.new('t'); me.vertices.add(len(i)); me.vertices.foreach_set('co',P[i].astype(np.float32).ravel())
    me.loops.add(len(f)*3); me.loops.foreach_set('vertex_index',f.ravel().astype(np.int32)); me.polygons.add(len(f)); me.polygons.foreach_set('loop_start',np.arange(0,len(f)*3,3,dtype=np.int32))
    uvl=me.uv_layers.new(name='uv'); uvl.uv.foreach_set('vector',U3.astype(np.float32).ravel()); me.update(); me.validate()
    o=bpy.data.objects.new('t',me); bpy.context.scene.collection.objects.link(o); m=o.modifiers.new('d','DECIMATE'); m.ratio=ratio
    ev=o.evaluated_get(bpy.context.evaluated_depsgraph_get()); q=ev.to_mesh(); q.calc_loop_triangles(); nt=len(q.loop_triangles)
    L=np.empty(nt*3,np.int32); q.loop_triangles.foreach_get('loops',L); vi=np.empty(len(q.loops),np.int32); q.loops.foreach_get('vertex_index',vi)
    co=np.empty(len(q.vertices)*3,np.float32); q.vertices.foreach_get('co',co); vn=np.empty(len(q.vertices)*3,np.float32); q.vertices.foreach_get('normal',vn); uv=np.empty(len(q.loops)*2,np.float32); q.uv_layers[0].uv.foreach_get('vector',uv)
    c=vi[L]; P2=co.reshape(-1,3)[c].reshape(-1,3,3); N2=vn.reshape(-1,3)[c].reshape(-1,3,3); U2=uv.reshape(-1,2)[L].reshape(-1,3,2)
    t=c.reshape(-1,3); lab=np.arange(len(q.vertices))
    while True:
        mn=lab[t].min(1); old=lab.copy()
        for k in range(3): np.minimum.at(lab,t[:,k],mn)
        lab=lab[lab]
        if (lab==old).all(): break
    _,isl=np.unique(lab[t[:,0]],return_inverse=True)
    bpy.data.objects.remove(o); return dict(P=P2,N=N2,U=U2,isl=isl.reshape(-1),mat=np.zeros(nt,int),names=d['names'])
def lods(name,d,fr,big,bend=0.55,centre=0.35):
    """fr: per LOD (share of leaves, leaf decimation, stem decimation); stems are islands above `big` triangles"""
    reid(d); cnt=np.bincount(d['isl']); st=cnt[d['isl']]>=big; stem,leaf=sel(d,st),sel(d,~st)
    for i,(f,rl,rs) in enumerate(fr):
        parts=[dec(reid(thin(leaf,f,None,min(1.0,(2.6 if f>.1 else 3.8)*math.sqrt(f)))) if f<1 else reid(leaf),rl)]
        if rs>0 and len(stem['P']): 
            q=dec(reid(stem),rs); q['isl']=q['isl']+parts[0]['isl'].max()+1; parts.append(q)
        write(f'{name}_l{i}',[('leaf',)+shade(cat(parts),bend,centre)])
F3=[(1,.5,.22),(.36,.35,.08),(.13,.16,.02),(.05,.12,0)]
def want(k): return not ONLY or k in ONLY
if want('shrubs'):
    s4=split(load('ph_shrub_04/shrub_04_2k.gltf')['shrub_04']); print('shrub04 plants',len(s4),[len(e['P']) for e in s4],[round(float(np.ptp(e['P'][:,:,1])),2) for e in s4], [int(e['isl'].max()) for e in s4])
    c=np.bincount(reid(s4[0])['isl']); print(' island sizes',np.sort(c)[::-1][:12],np.median(c))
    sm=[dec(reid(e),.22) for e in s4]; print('sprigs',[len(e['P']) for e in sm])
    def dome(n,rad,hgt,seed):
        """many life-size sprigs over a rounded mass, each facing outward, so leaves stay leaf-sized"""
        r=np.random.default_rng(seed); L=[]; off=0; lump=[(r.random()*6.28,r.uniform(.1,.5)*rad,r.uniform(.5,1.)) for _ in range(5)]
        for i in range(n):
            e=sm[r.integers(len(sm))]; a=r.random()*math.tau; el=math.acos(r.uniform(-.05,1.)); k=r.uniform(.70,1.)
            la,lr,lh=lump[i%5]; d=np.array([math.sin(el)*math.cos(a),math.cos(el),math.sin(el)*math.sin(a)])
            t=np.array([math.cos(la)*lr+d[0]*rad*.68*k,max(.02,d[1]*hgt*lh*k*.86),math.sin(la)*lr+d[2]*rad*.68*k])
            lean=el*r.uniform(.45,.85); R=rot([d[2],0,-d[0]] if abs(d[0])+abs(d[2])>1e-3 else [1,0,0],lean)@rot([0,1,0],r.random()*math.tau)
            L.append(place(e,R,r.uniform(1.25,2.0),t,off)); off+=e['isl'].max()+1
        return cat(L)
    FA=[(.42,.8,.4),(.17,.5,0),(.055,.4,0),(.020,.2,0)]
    for v in range(3): lods(f'bushA{v}',dome(64,.80,[1.05,.80,.95][v],11+v),FA,60,.5,.3)
    d=load('ph_shrub_02/shrub_02_2k.gltf'); s2=[ground(d[k]) for k in d]; print('shrub02',[round(float(np.ptp(e['P'][:,:,1])),2) for e in s2],np.sort(np.bincount(reid(s2[0])['isl']))[::-1][:8])
    for v in range(2): lods(f'bushB{v}',bush(s2,13,0.55,0.55,1.05,0.95,31+v),F3,200)
    d=load('ph_shrub_03/shrub_03_2k.gltf'); s3=[ground(d[k]) for k in d]; print('shrub03',[round(float(np.ptp(e['P'][:,:,1])),2) for e in s3])
    lods('weedA0',bush(s3,7,0.30,0.35,0.70,0.5,51),[(1,1,1),(.6,.4,.2)],150,0.35)
    d=load('ph_weed_plant_02/weed_plant_02_2k.gltf'); w=[ground(d[k]) for k in d]; lods('weedB0',bush(w,3,0.22,0.16,0.26,0.2,61),[(1,1,1),(.6,.3,.1)],5000,0.35)
if want('rooibos'):
    d=load('ph_wild_rooibos_bush/wild_rooibos_bush_2k.gltf')
    for i,k in enumerate(list(d)[:3]):
        e=ground(d[k]); print(k,e['names'],np.bincount(e['mat']),np.ptp(e['P'].reshape(-1,3),axis=0))
        for l,(f,g) in enumerate([(1,1),(0.35,0.95),(0.1,0.85)]):
            S=[]
            for m,nm in enumerate(e['names']):
                x=sel(e,e['mat']==m)
                if len(x['P'])==0: continue
                if f<1 and 'bush' in nm and ('leaves' in nm or 'twigs' in nm): x=thin(x,f,None,g)
                S.append((nm,)+shade(x,0.5))
            write(f'heath{i}_l{l}',S)
if want('tree'):
    z=np.load(OUT+'/tree.npz'); lf,br,tr=[{**{k:z[f'{a}_{k}'] for k in ('P','N','U','isl','mat')},'names':[a]} for a in ('lf','br','tr')]
    def cluster(d,cell):
        """snap vertices to a grid, average each cell, drop collapsed triangles"""
        P=d['P'].reshape(-1,3); _,i,inv=np.unique(np.concatenate([np.floor(P/cell).astype(np.int64),np.repeat(d['isl'],3)[:,None]],1),axis=0,return_index=True,return_inverse=True); inv=inv.reshape(-1); n=np.bincount(inv)
        C=np.stack([np.bincount(inv,P[:,k])/n for k in range(3)],1); NN=np.stack([np.bincount(inv,d['N'].reshape(-1,3)[:,k]) for k in range(3)],1); NN/=np.linalg.norm(NN,axis=1,keepdims=True)+1e-9
        f=inv.reshape(-1,3); ok=(f[:,0]!=f[:,1])&(f[:,1]!=f[:,2])&(f[:,0]!=f[:,2]); g=np.sort(f,1); _,u=np.unique(g,axis=0,return_index=True); m=np.zeros(len(f),bool); m[u]=True; ok&=m
        return dict(P=C[f[ok]],N=NN[f[ok]],U=d['U'][ok],isl=d['isl'][ok],mat=d['mat'][ok],names=d['names'])
    def cards(lf,f,g):
        x=reid(thin(lf,f,None,g)) if f<1 else lf; ni=x['isl'].max()+1; P=x['P'].reshape(-1,3); U=x['U'].reshape(-1,2); I=np.repeat(x['isl'],3); n=np.bincount(I,minlength=ni).astype(float)
        mu=np.stack([np.bincount(I,U[:,k],ni)/n for k in range(2)],1); mp=np.stack([np.bincount(I,P[:,k],ni)/n for k in range(3)],1); u=U-mu[I]; p=P-mp[I]
        a=np.bincount(I,u[:,0]**2,ni); b=np.bincount(I,u[:,0]*u[:,1],ni); c=np.bincount(I,u[:,1]**2,ni); D=np.maximum(a*c-b*b,1e-14)
        X=np.stack([np.bincount(I,u[:,0]*p[:,k],ni) for k in range(3)],1); Y=np.stack([np.bincount(I,u[:,1]*p[:,k],ni) for k in range(3)],1)
        du=(X*c[:,None]-Y*b[:,None])/D[:,None]; dv=(Y*a[:,None]-X*b[:,None])/D[:,None]
        lo=np.full((ni,2),9.); hi=np.full((ni,2),-9.); np.minimum.at(lo,I,U); np.maximum.at(hi,I,U)
        def corner(s,t):
            q=np.stack([np.where(s,hi[:,0],lo[:,0]),np.where(t,hi[:,1],lo[:,1])],1); r=q-mu; return mp+du*r[:,:1]+dv*r[:,1:],q
        k=[corner(0,0),corner(1,0),corner(1,1),corner(0,1)]; nn=np.cross(dv,du); nn/=np.linalg.norm(nn,axis=1,keepdims=True)+1e-9
        T=[(0,1,2),(0,2,3)]; return dict(P=np.concatenate([np.stack([k[z][0] for z in t],1) for t in T]),U=np.concatenate([np.stack([k[z][1] for z in t],1) for t in T]),N=np.concatenate([np.repeat(nn[:,None],3,1)]*2),isl=np.tile(np.arange(ni),2),mat=np.zeros(ni*2,int),names=x['names'])
    cb=np.bincount(br['isl']); order=np.sort(cb)[::-1]
    for i,(f,cap,nb,cell,ct) in enumerate([(.30,2.4,700,.035,.05),(.16,2.8,60,.08,.12),(.035,4.0,10,.22,.30),(.008,7.5,2,.6,.6)]):
        L=cards(lf,f,min(1.0,cap*math.sqrt(f)))
        W=[('trunk',)+shade(cluster(tr,ct),0,.5),('branch',)+shade(cluster(sel(br,cb[br['isl']]>=order[nb]),cell),0,.5)]
        write(f'tree0_l{i}',[('leaf',)+shade(L,.6,.62)]+W)
if want('poles'):
    d=load('ph_modular_electricity_poles/modular_electricity_poles_2k.gltf')
    for i in (1,2,3):
        S={}
        for k,e in d.items():
            if not k.startswith(f'preset_0{i}') or 'fastener' in k: continue
            for m,nm in enumerate(e['names']): S.setdefault(nm,[]).append(sel(e,e['mat']==m))
        allp=np.concatenate([x['P'].reshape(-1,3) for L in S.values() for x in L]); cx=np.array([(-2.5,-4.5,-6.5)[i-1],0,0])
        out=[]
        for nm,L in S.items():
            x=cat(L); P=x['P']-cx; C=np.ones(P.shape[:2]+(4,)); out.append((nm,P,x['N'],x['U'],C))
        write(f'pole{i}',out)
if want('rocks'):
    for nm,p in (('rockA','ph_boulder_01/boulder_01_2k.gltf'),('rockB','ph_namaqualand_boulder_02/namaqualand_boulder_02_2k.gltf'),('cliffA','ph_namaqualand_cliff_01/namaqualand_cliff_01_2k.gltf'),('cliffB','ph_mountainside/mountainside_2k.gltf'),('rockC','ph_rock_09/rock_09_2k.gltf')):
        d=load(p); e=cat(list(d.values())); q=e['P'].reshape(-1,3); c=(q.min(0)+q.max(0))/2; P=e['P']-c; write(nm,[('rock',P,e['N'],e['U'],np.ones(P.shape[:2]+(4,)))])
