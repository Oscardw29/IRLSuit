import numpy as np, sys
from PIL import Image, ImageFilter
def noise(n,cells,g):
    p=g.random((cells,cells)); x=np.linspace(0,cells,n,endpoint=False); i=x.astype(int); f=x-i; f=f*f*f*(f*(f*6-15)+10)
    a=p[i%cells][:,i%cells]; b=p[(i+1)%cells][:,i%cells]; c=p[i%cells][:,(i+1)%cells]; d=p[(i+1)%cells][:,(i+1)%cells]
    fy=f[:,None]; fx=f[None]; return (a*(1-fy)+b*fy)*(1-fx)+(c*(1-fy)+d*fy)*fx
def fbm(n,cells,g,octs,ridge=False,gain=.5):
    s=np.zeros((n,n)); amp=1; tot=0; w=1
    for o in range(octs):
        v=noise(n,min(cells*2**o,n//2),g)
        if ridge: v=(1-np.abs(v*2-1))**2*w; w=np.clip(v*1.6,0,1)
        s+=v*amp; tot+=amp; amp*=gain
    return s/tot
def render(kind,seed,W=1290,H=860):
    g=np.random.default_rng(seed); n=1024
    if kind=='dunas':
        h=fbm(n,3,g,3,True,.34)*190+fbm(n,2,g,2)*70; rip=np.sin((np.arange(n)[:,None]*.9+fbm(n,8,g,3)*60))*.35; h+=rip
        sun=np.array([-.78,.42,.34]); lit=np.array([214,104,52.]); dark=np.array([52,15,16.]); sky=[(96,104,150),(226,166,142)]; fog=np.array([196,128,110.]); eye=285; hor=.40
    elif kind=='nieve':
        h=fbm(n,3,g,8,True,.5)*430; sun=np.array([-.7,.5,.3]); lit=np.array([236,238,246.]); dark=np.array([44,62,98.]); sky=[(10,62,118),(64,142,190)]; fog=np.array([92,146,186.]); eye=400; hor=.46
    else:
        h=fbm(n,3,g,6,False,.42)*330; sun=np.array([-.6,.6,.4]); lit=np.array([128,146,70.]); dark=np.array([22,40,26.]); sky=[(108,134,156),(196,208,206)]; fog=np.array([150,168,164.]); eye=330; hor=.42
    gy,gx=np.gradient(h); N=np.stack([-gx,np.full_like(h,1.15 if kind!='nieve' else 1.5),-gy],-1); N/=np.linalg.norm(N,axis=-1,keepdims=True)
    sh=np.clip((N*(sun/np.linalg.norm(sun))).sum(-1),0,1)
    k=np.clip(sh*1.25,0,1)[...,None]**1.15; col=dark+(lit-dark)*k
    if kind=='nieve':
        rock=(N[...,1]<.60)[...,None]; col=np.where(rock,col*.52+np.array([18,22,34.]),col)
    col*=(.9+.2*fbm(n,64,g,3))[...,None]
    Y=np.linspace(0,1,H)[:,None,None]; t=np.clip(Y/(hor+.05),0,1)**1.4; img=np.ones((H,W,1))*(np.array(sky[0])*(1-t)+np.array(sky[1])*t)
    yb=np.full(W,H); xs=np.arange(W); z=26.; ang=g.random()*6.28; ca,sa=np.cos(ang),np.sin(ang); ox,oy=g.random(2)*n
    while z<1500:
        u=(xs/W-.5)*z*1.25; X=(ox+ca*z-sa*u); Yy=(oy+sa*z+ca*u); i=Yy.astype(int)%n; j=X.astype(int)%n; fx=X-np.floor(X); fy=Yy-np.floor(Yy)
        hh=(h[i,j]*(1-fx)+h[i,(j+1)%n]*fx)*(1-fy)+(h[(i+1)%n,j]*(1-fx)+h[(i+1)%n,(j+1)%n]*fx)*fy
        cc=col[i,j]*((1-fx)*(1-fy))[:,None]+col[i,(j+1)%n]*(fx*(1-fy))[:,None]+col[(i+1)%n,j]*((1-fx)*fy)[:,None]+col[(i+1)%n,(j+1)%n]*(fx*fy)[:,None]
        y=np.clip(((eye-hh)/z*H*.72+H*hor),0,H).astype(int); f=1-np.exp(-(z/900)**1.7); c=cc*(1-f)+fog*f
        for x in np.nonzero(y<yb)[0]: img[y[x]:yb[x],x]=c[x]
        yb=np.minimum(yb,y); z*=1.0042; z+=.25
    img=Image.fromarray(np.clip(img,0,255).astype('uint8')).filter(ImageFilter.GaussianBlur(.9)); a=np.asarray(img,float)
    vy=np.linspace(0,1,H)[:,None,None]; a*=1-.34*np.clip((vy-.5)/.5,0,1)**1.5; a+=np.random.default_rng(1).normal(0,3,(H,W,1)); return Image.fromarray(np.clip(a,0,255).astype('uint8'))
if __name__=='__main__':
    k,s=sys.argv[1],int(sys.argv[2]); render(k,s,645,430).save(f'{k}-{s}.png')
