"""第一幕小编制配乐。运行 python tools/audio/lamps.py 即按小节渲染。"""
import sys
import random
import numpy as np

from chamber import Bus, note, unit, band, SR, envelope, take, seconds, colour, skin

# 低音、内声、高声、延留音，按实际 MIDI 音高。
CHORDS = {
    'D': (38,45,53,64), 'Bb': (34,41,50,57), 'G': (31,38,46,57),
    'A': (33,40,49,58), 'As': (33,40,50,55), 'Am': (33,40,48,55),
    'C': (36,43,52,62), 'Es': (39,46,55,62), 'F': (41,48,57,64),
    'D9': (38,45,52,60), 'Dm': (38,41,48,57), 'D6': (38,45,53,59),
    'E': (40,47,55,62), 'Bb6': (34,41,50,55),
}
# 第一个音多留一拍，接着短叩两次。间奏和尾声只回答最后两个音。
PIANO = 'meta_piano_c4'
KEYS = {
 'menu':  (71, 8, 'Dm Bb6 F As G D9 Bb As D9 C Bb6 F G Am As Dm', 3.38),
 'tutorial': (62, 6, 'Dm D9 Bb6 G G Bb D9 As D C Bb6 G Dm C As Am Bb6 F G As D9 Am Dm D9', 4.13),
 'floor1': (67, 8, 'D Es Bb6 As G Dm Es Am Bb C G Am D9 Es G As', 3.5),
 'floor2': (80, 6, 'F Am Bb6 C Dm Bb6 G C F Am Bb C G Dm G As D9 C Bb F G Bb6 C As', 2.06),
 'floor3': (94, 10, 'Dm Dm Es C Bb6 G D9 As D9 Es Bb Am G Es A As', 2.23),
 'combat': (125, 8, 'D Es D Am G Es D As Dm Bb Es A G Bb C As D9 Am Bb G Es Bb Am A', 1.72),
 'warden': (118, 8, 'Dm Es A D Dm Bb G As D9 Es Bb Am Es G As A Dm C Bb G D9 Es Am As', 2.46),
 'ending': (59, 6, 'Dm Bb6 F C G As D9 Am G Bb Dm D9', 4.0),
}

# 上井的歌以父亲敲门的一长两短为起点。竖线是小节，短横是整小节留白。
# 曲名独立于磁盘上的轨名，便于沿用已有的导入资源和播放设置。
LINES = {
 'menu': '69 74 77|76 74|72 69 65|64|67 70 74|69 64|62 65|61 64 69|81 77 76|79 76 72|74 70|69 65 60|62 67 69|64 60|61 64|62',
 'tutorial': '62|-|65 69|67|-|58 62 65|64|-|69 74 77|76 72|70 69|67|65 62|60 64|-|57|58 62|65 69 72|70 67|64 61|62|-|57|-',
 'floor1': '57 62 65|63 62|58|-|55 58|57 53|51 55 58|-|70 74 77|76 72|67 70|69 64|62 69|67 63|62 58|57',
 'floor2': '69 72 77|76 72|74 77 81|79|77 74 69|70 74|67 65 62|64 67|69 72 77|81 79 76|77 74|72 67|70 67 65|69 65 62|67 62|61|62 65 69|67 64|65 62|60 65|67 70 74|72 70|67 64|-',
 'floor3': '50 57 62|53 57|51 55 58|-|58 62 65|55 58|57 62 64|61|62 69 74|75 70 67|65 62|60 57|58 62 67|63 58|57 61 64|-',
 'ending': '69 74 77|76 74|72 69|67|65 67 70|69 64|62 65 69|72 69|67 65 62|58 62|57 53|50',
}
# 换段时让大提琴接过主旋律。段落自成乐句，尾拍回到原调。
BRIDGES={
 'menu': ('G Bb F Am G Dm C As', '67 70 74|77 74|72 69|64|62 67 70|69 65|64 60|61 57'),
 'floor1': ('Es Bb Am As', '55 58|62 65|64 60|57'),
 'floor2': ('Bb C F Am G Bb C As', '58 62 65|67 64|65 69 72|76 72|70 67|65 62|60 64|61'),
 'floor3': ('Bb G Es As', '70 65|62 67 70|67 63|64 61'),
 'combat': ('Bb6 G Dm Es F C Es A', ''),
 'warden': ('Es D9 Es Am Bb6 Es Dm A', ''),
 'ending': ('F C Bb6 G Dm F G Bb As D9', '69 72 77|76|-|70 67|65 69|72|70 67|65 62|61 57|62'),
}
for area,(extra,tune) in BRIDGES.items():
    bpm,count,changes,space=KEYS[area]
    bars=changes.split()
    pivot=len(bars)-4
    bars[pivot:pivot]=extra.split()
    KEYS[area]=bpm,count,' '.join(bars),space
    if tune:
        parts=LINES[area].split('|')
        parts[pivot:pivot]=tune.split('|')
        LINES[area]='|'.join(parts)
THEME={}
for area,line in LINES.items():
    _,count,changes,_=KEYS[area]
    onsets={6:(0.,3.15,4.35),8:(0.,4.,5.5),10:(0.,5.,7.)}[count]
    THEME[area]=[]
    for bar,phrase in enumerate(line.split('|')):
        if phrase=='-':
            THEME[area].append([])
            continue
        timing=onsets if bar%4==0 else (.42,2.9,4.36) if bar%4==2 else (0.,count*.63,count*.8)
        THEME[area].append(list(zip(timing,map(int,phrase.split()))))
    assert len(THEME[area])==len(changes.split())


class Ensemble:
    def __init__(self, key, beats, bpm, bars):
        self.key = key
        self.unit = 30/bpm
        self.beats = beats
        self.bus = Bus(self.unit*beats*bars,True)
        self.r = random.Random(1187 + sum(map(ord,key)))
        self.bar = 0

    def put(self, timbre, beat, pitch, value, span, pan, delay=0):
        choices = {
            'felt':(PIANO,.004, .42, .0, 6500),
            'harp':('vsco_harp_c5' if pitch>=66 else 'vsco_harp_c3',.001,.27,.0,11300),
            'bass':('vsco_contrabass',.165,.46,.03,2450),
            'cello':('vsco_cello' if pitch>=56 else 'vsco_cello_a2',.125,.29,.045,4000),
            'violin':('vsco_violin' if pitch>=68 else 'vsco_violin_c4',.24,.39,.045,5000),
            'bell':('vsco_bell_g4' if pitch>=64 else 'vsco_bell_c4',.005,.75,.0,7900),
            'drum':('vsco_timpani',.002,.14,.0,3420),
            'bow':('vsco_cello_a2',.027,.062,.126,3650),
        }
        kind, attack, release, start, hi = choices[timbre]
        offset = self.r.uniform(-.016,.016) + delay
        x = note(kind,pitch,span*self.unit,start,attack,release)
        if timbre in ['bass','cello','violin']:
            x = unit(band(x,41 if pitch>=40 else 32,hi))
        else:
            x = band(x,38,hi)
        self.bus.add((self.bar*self.beats+beat)*self.unit+offset,x,
                     value * self.r.uniform(.9,1.05),pan+self.r.uniform(-.055,.055))

    def foundation(self, tones):
        i=self.bar
        n=self.beats
        a,b,c,d=tones
        k=self.key
        soft=k in ['ending','tutorial']
        # 在乐句尾空出完整一拍，给脚步、落水和回声留出位置。
        if not (soft and i%4==3):
            self.put('bass',-.17,a,.26 if soft else .38,n+.44,-.06)
        if k=='floor2' and i%4==3:
            self.put('cello',1,b,.25,2.7,.24)
        if k in ('floor1','floor3') and i%4 in (1,3):
            self.put('bell',n-.92,b+12,.119,4.75,-.39)
        if k=='menu' and 7<=i<=11:
            self.put('cello',2,b+12,.26,4.3,.26)
        if i%4!=3 or k=='floor1':
            self.put('cello',-.19,c,.22 if soft else .27,n*.88+.58,.18)
        if i%4 in [0,1]:
            self.put('violin',.15,d,.13 if soft else .18,n-.14,-.35)
        if i%8 in [3,6]:
            self.put('violin',n*.51,b+12,.117,n*.66,.27)
        if k=='menu':
            pat=[(0,a+12,.46),(2,b+12,.28),(3,c+12,.2),(5.25,d,.23),(7,b+12,.135)]
        elif k=='tutorial':
            pat=[(0,a+12,.25),(3,b+12,.12)] if i%3==0 else [(2,d,.14)] if i%4==0 else []
        elif k=='floor2':
            pat=[(0,a+12,.46),(2,c+12,.31),(3,b+12,.22),(4,d,.31),(5,c+12,.12)]
        elif k=='floor1':
            pat=[(0,a+12,.28),(5,b+12,.15),(7,d,.11)] if i%2==0 else [(3,c,.23)]
        elif k=='floor3':
            pat=[(0,a+12,.37),(3,b+12,.24),(6,d,.28),(8,c,.25)]
        else:pat=[(.1,a+12,.31),(3,b+12,.21)]
        for j,(beat,pitch,gain) in enumerate(pat):
            self.put('harp' if k in ['floor2','tutorial','ending'] or j%2 else 'felt',beat,pitch,gain,4.3,(-1)**j*.32)
        if k=='floor3':
            for j, pos in enumerate((0,3,6,8)):
                self.put('bow',pos,a+12 if j<2 else b+12,.24,1.47,.17)
                self.put('drum',pos,35+(j%2)*3,.28 if j==0 else .12,2.6,.08)
            if i%2==1:
                self.bus.sample('anvil',(i*n+8)*self.unit,.053,.67,0,.47,.5,filt=(260,5200))

    def lead(self):
        k=self.key
        i=self.bar
        line=THEME[k][i]
        for j,(beat,midi) in enumerate(line):
            volume=[.66,.51,.39][j]
            if k in ['tutorial','ending']:volume*=.80
            if k=='floor3':volume*=.68
            voice='felt' if k in ['ending','tutorial','menu','floor1'] else 'harp'
            if k=='floor1' and i<8:voice='harp'
            if k=='floor3' and i>=8:voice='felt'
            if k in BRIDGES and len(THEME[k])-4-len(BRIDGES[k][0].split())<=i<len(THEME[k])-4:
                if j==0:self.put('cello',beat-.19,midi-12,.27,4.65,.23)
                voice='harp' if k in ['floor1','ending','menu'] else 'felt'
                volume*=.79
            self.put(voice,beat,midi,volume,5.78,.082)
            if j==0 and k in ['floor2','menu','ending'] and i%4==2:
                self.put('violin',beat+1.15,midi-12,.19,4.24,-.28)
            if k=='tutorial' and j==0 and i>=8 and i<14:
                self.put('cello',beat+.4,midi-12,.185,5.23,.25)
            if k in ['menu','tutorial','ending'] or k=='floor1' and i<7:
                self.put('harp',beat,midi+12,volume*.22,3.2,-.46,.24*self.unit)
            if j==0 and i in [0,8,16] and k not in ['floor2','ending']:
                self.put('bell',beat,midi-12,.142,8.4,.41)
            if k in ['floor2','menu','ending'] and 8<=i<=14 and j==0:
                self.put('cello',beat-.1,midi-12,.33,4.1,.15)

# 首领共享三音动机。撞角的重拍在一、四、七拍，守卫有持续齿轮切分。
    def duel(self, tones):
        a,b,c,d=tones
        i=self.bar
        heavy=self.key=='warden'
        loud=.66 if 20<=i<24 else .83 if 8<=i<14 else 1.
        if 20<=i<28:
            self.put('cello',-.12,c+12,.4,4.,.19)
            self.put('felt',4.1,b+12,.55,3.4,-.32)
            if i>=24:self.put('violin',5.3,d+12,.3,3.,.14)
        self.put('bass',-.14,a,.57,8.52,-.07)
        self.put('violin',.0,d,.235*loud,7.91,-.38)
        if i%4!=3:self.put('cello',.11,c,.28,6.85,.37)
        pattern=[0,2,3.5,5.,7] if heavy else [0,3,6]
        if i%8==3:pattern=[0,4.5,6.] if heavy else [0,5]
        if i%8==6:pattern=[0,1.5,3.,5.,6.5] if heavy else [0,2.,4.,7.]
        if heavy:
            # 与第三声钟的警示分离，谱面上只留毡音钢琴和低弓。
            if i%4==0:
                for t,midi,level in [(0,c+12,.48),(4,b+12,.36),(5.5,a+12,.33)]:
                    self.put('felt',t,midi,level,3.85,-.34)
            if i in (9,10,11,12):
                self.put('cello',1.,b+12,.31,6.14,.24)
        elif i%4 in (1,2):
            for t,midi in [(1.5,b+12),(4,c+12),(6.15,b+12)]:
                self.put('violin',t,midi,.32,2.53,.18)
        for j,beat in enumerate(pattern):
            self.put('bow',beat,a+12 if j%2==0 else b+12,.52*loud,1.24,.29)
            if beat!=5.:
                self.put('drum',beat,38 if j%2==0 else 33,(.71 if j==0 else .37)*loud,3.45,-.16)
            if heavy and (j%2==1 or j==4) and i%4!=2:
                self.bus.sample('anvil',(i*8+beat)*self.unit,.13,.49+.18*j,0,.27,.43,filt=(350,6800))
        if i%4==0:
            self.bus.sample('vsco_gong',i*8*self.unit,.29 if heavy else .21,.87,0,3.15,-.25)
            self.put('felt' if heavy else 'bell',0,a+12,.37,8.3,.34)
        if i%8 in [0,1,4,5,6]:
            self.put('violin',-.17,c+12,.38,5.51,.15)
            self.put('violin',5.,b+12,.29,3.1,.2)
        if i%2==0:
            self.put('harp',.1,a+24,.54,3.82,-.2)
            self.put('harp',4.,c+12,.34,3.66,-.06)
            self.put('harp',6.,d+12,.28,2.9,.16)
        if i%8==7:
            for j,pos in enumerate((4,5.,5.75,6.5,7,7.5)):
                self.put('drum',pos,38+j%2*5,.17+j*.064,1.5,-.23 if j%2 else .19)


def score(name):
    bpm,beats,bars,room = KEYS[name]
    harmony=bars.split()
    group=Ensemble(name,beats,bpm,len(harmony))
    combat=name in ('combat','warden')
    for n,chord in enumerate(harmony):
        group.bar=n
        if combat:
            group.duel(CHORDS[chord])
        else:
            group.foundation(CHORDS[chord])
            group.lead()
    group.bus.bounce('bgm_'+name,-16.6 if combat else -17.7,.87,.29 if combat else .42,room)


def sting(name, key, tones, dur):
    bus=Bus(dur)
    for i,midi in enumerate(tones):
        first=i==0
        x = note(key if first else 'vsco_harp_c5',midi,dur-.42*i,
                 attack=.004,release=.52)
        bus.add(.37*i,x,.59 if first else .43-.066*i,.29 if i%2 else -.27)
    if name=='sacrifice':
        bus.add(.35,note('vsco_cello_a2',50,3.19,attack=.56,release=.72),.37,-.08)
        bus.add(1.35,note('vsco_violin_c4',57,2.5,attack=.34,release=.71),.21,.31)
    bus.bounce('music_'+name,-19.,.79,.34,2.52)


def landscape(key, duration, seed):
    b=Bus(duration,True)
    rng=np.random.default_rng(seed)
    stone=key in ['floor1','pool','menu']
    # 两条在不同时间起点录制的底噪，按左右石壁叠进来。
    for i in range(2):
        offset=float(rng.uniform(.0,1.))
        pan=.65 if i else -.65
        b.sample('roomtone',offset,.53,.79+i*.14,1.+i*16.,duration,pan,1.,1.,filt=(49,1590))
        if stone:
            b.sample('underwater',offset+2.,.31 if key!='pool' else .57,.83+i*.09,4.+i*7.,duration,pan,1.26,1.13,filt=(79,1800))
        if key in ['floor2','floor3','coals']:
            b.sample('machine',offset,.22 if key!='floor3' else .46,.55+i*.23,3.+i*20.,duration,pan,1.4,1.14,filt=(63,920))
        env=.61+.28*np.sin(2*np.pi*(seconds(duration)/duration*(i+2)+.37))
        b.add(offset,env*colour(duration,seed+i*3,190 if stone else 77,1020 if stone else 602),.26,pan)
    count={'floor1':15,'floor2':24,'floor3':15,'menu':32,'pool':43,'coals':169}[key]
    for j in range(count):
        pan=float(rng.uniform(-.85,.85))
        t=j*duration/count+rng.uniform(0,.17)
        if stone:
            x=skin(.23,rng.uniform(330,780),rng.uniform(880,1920),.021,.038)
            b.add(t,x,rng.uniform(.018,.108) if key!='pool' else rng.uniform(.045,.175),pan)
            b.add(t+.17,x,.038,-pan)
            if j%8==0:b.sample('chimes',t,.069,.39,.64*j,2.25,pan,.75,.56,filt=(421,5400))
        else:
            if key=='coals':
                dur=rng.uniform(.012,.086)
                snap=unit(envelope(colour(dur,j,450,5500),.0007,dur*.89))
                b.add(t,snap,rng.uniform(.054,.34),pan)
                if j%6==1:b.add(t,skin(.068,420,143,.002,.012),.16,pan)
            elif j%3==0:
                b.sample('metaldrop' if key=='floor3' else 'woodclose',t,.075,rng.uniform(.58,.93),.006,.43,pan,filt=(126,5300))
    if key=='floor2':b.sample('chimes',5.84,.155,.9,3.,5.4,.26,1.,1.22,filt=(680,5400))
    if key=='pool':
        for i in range(2):
            b.add(i*duration/2,colour(duration,seed+i*10,840,5400)*(.55+.33*np.sin(6.28*seconds(duration)/duration*4)),.12,.5 if i else -.5)
    b.bounce('amb_'+key,-22. if key=='coals' else -25.2,.55,.42 if stone else .21,2.3 if stone else 1.1)


if __name__=='__main__':
    names=sys.argv[1:] or [*KEYS,'stings','ambience']
    for name in names:
        if name=='stings':
            sting('sacrifice','vsco_bell_c4',[50,69,74,76],4.32)
            sting('death',PIANO,[50,69,65,62],4.76)
            sting('transition','vsco_harp_c3',[57,62,64],2.96)
        elif name=='ambience':
            for n,k in enumerate(['floor1','floor2','floor3','menu','pool','coals']):
                landscape(k,19+n*.83,614+n)
        else:score(name)
