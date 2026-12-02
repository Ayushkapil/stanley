import math, itertools
def rgb(h): return ((h>>16&255)/255,(h>>8&255)/255,(h&255)/255)
def under(c,o,a): return tuple(c[i]+(o[i]-c[i])*a for i in range(3))
def lum(c):
    f=lambda x: x/12.92 if x<=0.04045 else ((x+0.055)/1.055)**2.4
    return 0.2126*f(c[0])+0.7152*f(c[1])+0.0722*f(c[2])
def cr(a,b):
    la,lb=lum(a),lum(b); return (max(la,lb)+0.05)/(min(la,lb)+0.05)
def hsb(h,s,v):
    h=(h-math.floor(h))*6; i=int(h)%6; f=h-math.floor(h)
    p,q,t=v*(1-s),v*(1-s*f),v*(1-s*(1-f))
    return [(v,t,p),(q,v,p),(p,v,t),(p,q,v),(t,p,v),(v,p,q)][i]
W,H=290.,416.
P=dict(groundL=0x4E5668,groundD=0x5A6176,washL=.18,washD=.22,light=0xE4E9F2,lightAL=.55,lightAD=.22,deep=0x1A1E28,deepAL=.3,deepAD=.35)
offWhite=rgb(0xE9EBF0); nearBlack=rgb(0x21242C)
def colour(warm,dark,x,y,scr,p=P):
    c=under(rgb(p['groundD' if dark else 'groundL']),warm,p['washD' if dark else 'washL'])
    along=(x*W*W+y*H*H)/(W*W+H*H)
    c=under(c,rgb(p['light']),p['lightAD' if dark else 'lightAL']*(1-min(max(along,0),1)))
    if y>0.5: c=under(c,rgb(p['deep']),p['deepAD' if dark else 'deepAL']*(y-.5)/.5)
    if scr:
        if y<.42: c=under(c,(0,0,0),.38*(1-y/.42))
        if y>1-.26: c=under(c,(0,0,0),.5*(y-(1-.26))/.26)
    c=under(c,(1,1,1),p.get('slabD',.08) if dark else p.get('slabL',.2))
    sx,sy=.45*W,.35*H; s=(x*W*sx+y*H*sy)/(sx*sx+sy*sy)
    if s<1: c=under(c,offWhite,p.get('sheen',.4)*(1-max(s,0)))
    return c
title=[(x,y) for x in [.09,.3,.5,.7,.9] for y in [.12,.2,.3,.4]]
labels=[(x,.07) for x in [.09,.2,.35,.5]]+[(x,.93) for x in [.09,.25,.75,.91]]
def ink(warm,dark,p=P):
    m=lambda s: sum(lum(colour(warm,dark,x,y,s,p)) for x,y in title)/len(title)
    uo,un=m(True),m(False)
    return 'dark' if (un+.05)/(lum(nearBlack)+.05) > (lum(offWhite)+.05)/(uo+.05) else 'light'
def worst(warm,dark,inkc,area,scr,alpha=1,p=P):
    return min(cr(colour(warm,dark,x,y,scr,p),under(colour(warm,dark,x,y,scr,p),inkc,alpha)) for x,y in area)
HUE=(0.55,0.20); SAT=(0.10,0.12); VAL=(0.55,0.20)
def fields():
    st=[i/10 for i in range(11)]
    return [hsb(HUE[0]+h*HUE[1]*0.999,SAT[0]+s*SAT[1],VAL[0]+v*VAL[1]) for h in st for s in st for v in st]
if __name__=='__main__':
    for dark in (False,True):
        res={}
        for f in fields():
            k=ink(f,dark)
            if k=='dark': w=(worst(f,dark,nearBlack,title,False), worst(f,dark,nearBlack,labels,False,.85))
            else: w=(worst(f,dark,offWhite,title,True),)
            res.setdefault(k,[]).append(w)
        for k,v in res.items():
            print('dark' if dark else 'light', k, len(v), 'min title', round(min(x[0] for x in v),2), 'min label', round(min(x[1] for x in v),2) if len(v[0])>1 else '')
