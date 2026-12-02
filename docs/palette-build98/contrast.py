import field as F
from field import rgb, under, cr, hsb
T=dict(surfacePaper=(0xEFF1F4,0x0D0F13),surfacePage=(0xFCFCFE,0x15171C),surfaceSunk=(0xDEE0E4,0x000000),
 ink=(0x21242C,0xE9EBF0),inkMuted=(0x656972,0xA3A7B2),inkFaint=(0xA9ADB6,0x666A74),
 penBlack=(0x1A1C22,0xE7E9EE),penViolet=(0x75679C,0xA99ED1),penRed=(0xB55A4B,0xD9765F),signalKept=(0xB55A4B,0xD07E6C),
 stack3=(0xD3D6DD,0x2B2F38))
glass=((0xFCFDFF,.55),(0xFFFFFF,.08))
def t(n,d): return rgb(T[n][d])
rows=[]
def add(text,surf,d,c,note=''):
    rows.append((text,surf,'dark' if d else 'light',c,note))
cool=[hsb(0.56+h/10*0.12*0.999,0.08+s/10*0.12,0.55+v/10*0.2) for h in range(11) for s in range(11) for v in range(11)]
for d in (0,1):
    paper,page=t('surfacePaper',d),t('surfacePage',d)
    card=page if not d else paper
    surfaces={'surface-paper (floor)':paper,'surface-page (page, row, board note)':page,
              'card (page by day, paper at night)':card,
              'glass over surface-paper':under(paper,rgb(glass[d][0]),glass[d][1]),
              'glass over surface-page':under(page,rgb(glass[d][0]),glass[d][1]),
              }
    if d: surfaces['backdrop veil (sunk 78%) over a white photo']=under((1,1,1),t('surfaceSunk',1),.78)
    else: surfaces['backdrop veil (card 95%) over a black photo']=under((0,0,0),card,.95)
    g=.30 if d else .09
    for txt in ('ink','inkMuted','inkFaint'):
        for sn,s in surfaces.items(): add(txt,sn,d,cr(t(txt,d),s),'exception' if txt=='inkFaint' else '')
        add(txt,'cover glow (journal colour %.0f%% over card), worst'%(g*100),d,min(cr(t(txt,d),under(card,c,g)) for c in cool),'exception' if txt=='inkFaint' else '')
    for p in ('penBlack','penViolet','penRed'): add(p,'surface-page',d,cr(t(p,d),page))
    worst=min((cr(under(t('inkMuted',d),t('signalKept',d),k/20),paper),k/20) for k in range(21))
    add('countdown (ink-muted→signal-kept)','surface-paper',d,worst[0],'worst at warmth %.2f'%worst[1])
    add('signal-kept (countdown at full)','surface-paper',d,cr(t('signalKept',d),paper))
    # cream/notes: always the light ink on paper, lamplit stack-3 at night
    add('ink (light) on Cream / note','surface-page' if not d else 'stack-3 light (lamp)',d,cr(t('ink',0),page if not d else rgb(T['stack3'][0])))
    # cover fields
    F.HUE=(0.56,0.12);F.SAT=(0.08,0.12);F.VAL=(0.55,0.2)
    tit=[];lab=[]
    for f in cool:
        k=F.ink(f,bool(d))
        inkc=F.nearBlack if k=='dark' else F.offWhite
        tit.append(F.worst(f,bool(d),inkc,F.title,k=='light'))
        lab.append(F.worst(f,bool(d),inkc,F.labels,k=='light',.85))
    add('cover title (chosen ink)','generated cover field, worst',d,min(tit),'large text: 3:1 bar')
    add('cover labels (chosen ink 85%)','generated cover field, worst',d,min(lab))
for r in rows:
    bar=3.0 if 'large' in r[4] else 4.5
    st='pass' if r[3]>=bar else ('exception' if r[4]=='exception' else 'FAIL')
    print(f"{r[2]:5} | {r[0]:36} | {r[1]:52} | {r[3]:5.2f} | {st} {r[4] if r[4]!='exception' else ''}")
