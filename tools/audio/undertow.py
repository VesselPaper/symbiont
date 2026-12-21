"""第一幕现场和战斗分轨。所有原始采样复用 audio_sources.json 的本地条目。"""
import numpy as np
from chamber import Bus, colour, seconds, skin
from foley import Cue, HARP, BELL, PIANO, murmur


def metal():
    # 越过头盔的短促鸣音和落脚压地是地面上劈独有的两个声部。
    for key,ratio,root,delay in [('crown',.86,67,.03),('swing',1.25,78,.02),
                                ('rising_cut',1.1,72,.034),('thrust',.95,55,.052),
                                ('plunge',.67,50,.077)]:
        c=Cue(key,.42 if root>=66 else .57,-17.2,.116,.87)
        c.air(0,.226,.73,110,1054,.38,-.25)
        c.sample('swoosh',0,.74,ratio*1.49,.06,.255,.12)
        c.sample('swing',delay,.61,ratio*1.36,0,.207,.28,filt=(100,6130))
        c.air(.024,.195,.41,979,6724,.25,.39)
        if key=='crown':
            c.sample('step',0,.42,.86,0,.16,-.31)
            c.sample('swordscrape',.019,.29,1.54,.17,.19,.22,.04,.04,True,(585,5221))
            c.pitch(.084,HARP,86,.235,.268,.26)
        elif key=='rising_cut':
            c.pitch(.071,HARP,81,.166,.291,.27)
        elif key in ('plunge','thrust'):
            c.sample('swordscrape',.013,.28,ratio*1.49,.22,.18,-.27)
        c.thump(delay,root,.59,.06)
        c.out()
    for key,material,k in [('dash','machine',1.45),('leap','squish',1.03),('pogo','metaldrop',1.76)]:
        c=Cue(key,.67,-16.9,.165,.89)
        c.thump(.006,73 if key=='pogo' else 56,.92,.08)
        c.sample(material,0,.53,k,.06,.33,-.32,filt=(126,6044))
        c.air(.0,.23,.82,160,4130,.11,-.32)
        c.air(.046,.39,.55,344,5060,.24,.37)
        if key=='pogo':
            c.sample('anvil',.002,.63,.8,0,.37,.12)
            c.scatter(.055,.287,6,'ceramic',.17,1.41)
            c.pitch(.069,HARP,81,.32,.51,.36)
        elif key=='leap':
            c.sample('woodclose',.021,.43,.87,0,.26)
            c.pitch(.115,HARP,70,.33,.47,.26)
            c.pitch(.185,HARP,77,.28,.46,-.35)
        else:
            c.sample('swing',.009,.4,.76,0,.29,.28)
            c.scatter(.065,.24,3,'metaldrop',.13,.94)
        c.out()
    for key in ('hurt','hurt_heavy'):
        heavy=key=='hurt_heavy'
        c=Cue(key,.91 if heavy else .58,-16.1,.23,.92)
        c.sample('hit',.0,.94,.68 if heavy else .88,0,.31)
        c.thump(.003,48 if heavy else 66,.92,.108)
        c.sample('bagclose',.002,.58,.84,.021,.26,.12)
        c.sample('metaldrop',.043,.29,.82,0,.19,-.25)
        c.air(.04,.246,.25,1103,5743,.14)
        if heavy:
            c.thump(.124,47,.53,.175)
            c.sample('vsco_gong',.024,.42,1.06,0,.78,.31,release=.27,filt=(78,1550))
        c.out()
    for key,material,tone in [('air_tell','metaldrop',66),
                               ('pick_raise','swordscrape',52),('slime_takeoff','squish',95),
                               ('spore_charge','creature',58),('wings','grasswalk',80),
                               ('burrow','woodclose',44)]:
        c=Cue(key,.48,-19.,.16,.79)
        for i in range(3 if key=='wings' else 2):
            at=i*(.115 if key=='wings' else .126)
            c.sample(material,at,.71-i*.1,1.09+i*.32,.077,.185,.17 if i else -.28)
            c.air(at,.164,.32,434+i*167,4310,.39)
            c.thump(at+.01,tone*(1+.21*i),.45,.049)
        if key=='air_tell':
            c.pitch(.007,BELL,69,.34,.375,-.21)
            c.pitch(.123,BELL,76,.31,.328,.23)
        if key=='slime_takeoff':c.add(.026,skin(.23,79,401,.079,.082),.41,.21)
        c.out()


def ground():
    for name,key,speed in [('wood','woodconfirm',1.43),('wet','underwater',1.82),('crystal','ceramic',1.36),('iron','metaldrop',.85)]:
        for v in (1,2):
            c=Cue('tread_'+name+str(v),.33,-20.4,.11,.67)
            c.sample('step' if v==1 else 'step2',0,.45,1+.09*v,0,.18)
            c.sample(key,.006,.57,speed+.11*v,0,.23,.09,filt=(85,5750))
            c.thump(.002,81+v*9,.35,.052)
            if name=='wet':
                c.air(.014,.148,.33,604,4449,.15,.16)
                for n in range(3):c.add(.03*n,skin(.125,284+n*76,688,.04,.029),.14,.2*(-1)**n)
            if name=='crystal':c.pitch(.032,BELL,84+v,.085,.28,.3)
            c.out()
    for key,sound,level in [('valve_in','machine',-16.6),('valve_out','anvil',-17.7),('water_fall','underwater',-16.9)]:
        c=Cue(key,1.28,level,.25,.84)
        if key!='water_fall':
            for i in range(4):
                c.sample('woodconfirm',i*.109,.45-i*.059,1.27-i*.127,0,.148,-.21+.09*i)
            c.sample(sound,.032,.48,.72,.01,.67,.32,release=.35)
            c.thump(.352,58,.74,.136)
        c.air(.04 if key=='water_fall' else .32,.93,.68,168 if key!='valve_out' else 916,5560,.09 if key=='water_fall' else .19)
        if key!='valve_out':
            c.sample('underwater',.008,.69,.94,.31,1.15,.23,release=.53)
            for j in range(14):
                freq=c.rng.uniform(250,910)
                c.add(.022+j*.037,skin(.16,freq,freq*2.2,.05,.031),.164,c.rng.uniform(-.7,.7))
        else:
            c.air(.39,.77,.4,335,4225,.142,-.33)
            c.pitch(.378,HARP,69,.34,.87,.19)
        c.out()


def desk():
    for key,src,n,dur,level in [('ui_hover','woodconfirm',81,.115,-24.),('ui','panel',74,.272,-21.),
            ('ink','bagopen',62,.63,-20.5),('pin','woodclose',69,.46,-20.),('unfold','bagclose',65,.87,-19.2)]:
        c=Cue(key,dur,level,.105,.68)
        c.sample(src,.001,.48,1.6 if key.startswith('ui') else .91,0,dur*.81,.07,filt=(219,4920))
        c.pitch(.006,HARP,n,.36,dur*.89,-.18)
        if key in ('pin','ui','unfold'):c.pitch(dur*.26,PIANO,n+7,.29,dur*.71,.31)
        if key=='unfold':
            c.air(.048,.57,.33,271,3788,.15,-.48)
            c.air(.265,.46,.32,201,3175,.46,.47)
        if key=='ink':c.sample('grasswalk',.091,.38,1.35,0,.28,.24,reverse=True)
        c.out()
    for key,pitch,shape,timing in [
        ('engineer',187,[509,1442,2650],[(0,.19,1),(.17,.13,1.18),(.32,.23,1.05)]),
        ('keeper',146,[430,1155,2130],[(0,.32,1),(.29,.34,.86)]),
        ('priest',114,[329,1023,1765],[(0,.26,.81),(.23,.19,.96),(.48,.27,.84)])]:
        c=Cue('voice_'+key,.83,-21.6,.33 if key=='priest' else .14)
        for j,(at,dur,r) in enumerate(timing):
            murmur(c,at,dur,pitch*r,[v*(1-.09*j) for v in shape],-.11+.12*j,.47-.048*j)
        c.air(.008,.68,.091,969,4840,.23,.16)
        c.out()


def rooms():
    for seed,key in enumerate(('pump','quiet','chapel','bridge','smithy','pit')):
        dur=19.2+seed*.74
        b=Bus(dur,True)
        rng=np.random.default_rng(seed+951)
        for i in range(2):
            pan=(-1)**i*.67
            b.sample('roomtone',i*5.3,.32,.82+i*.22,1+i*14,dur,pan,1.,1.,filt=(55,1330))
            wind=colour(dur,574+seed*9+i,99+60*i,681 if key!='bridge' else 2021)
            swell=.54+.27*np.sin(seconds(dur)*np.pi*2*(2+i)/dur+.54)
            b.add(i*4.6,wind*swell,.52 if key=='bridge' else .24,pan)
        if key=='pump':
            for j in range(16):
                at=j*dur/16
                b.sample('machine',at,.34,.64,j*.81,1.64,.28,.32,.38,filt=(72,856))
                b.add(at,skin(.55,192,53,.063,.183),.31,-.18)
                b.sample('woodconfirm',at+.27,.095,.64,0,.21,-.4)
        elif key in ('pit','quiet'):
            b.sample('underwater',.7,.23,.88,3.,dur,.11,1.,1.,filt=(85,1660))
            for j in range(18 if key=='pit' else 30):
                t=rng.uniform(0,dur)
                pitch=rng.uniform(300.,829.)
                b.add(t,skin(.31,pitch,pitch*2.,.046,.078),rng.uniform(.052,.184),rng.uniform(-.83,.83))
        elif key=='chapel':
            for j in (0,6,11,18):
                b.sample('vsco_gong',j,.142,.44+.11*(j%3),.41,4.88,(-1)**j*.38,1.07,1.76,filt=(140,1871))
        elif key=='bridge':
            for j in (2,5,11,14,18):
                b.sample('woodclose',j,.154,.58,0,.43,(-1)**j*.44)
                b.sample('swordscrape',j+.042,.103,.39,.15,.62,(-1)**j*.54,.12,.22,filt=(143,1767))
        else:
            b.sample('machine',2.,.28,.68,7.,dur,-.16,1.,1.,filt=(53,836))
            for j in (2.,2.64,3.4,9.,9.62,16.,16.66,17.31):
                b.sample('anvil',j,.117,.59+rng.uniform(-.06,.08),0,.58,.48,filt=(240,4350))
        b.bounce('amb_'+key,-25.8,.53,.42 if key in ('chapel','pit') else .23,3.8 if key=='chapel' else 1.84)


if __name__=='__main__':
    metal()
    ground()
    desk()
    rooms()
