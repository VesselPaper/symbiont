"""实时反馈的音效分层。素材清单和署名见同目录 audio_sources.json。"""
from zlib import crc32
import numpy as np
from scipy import signal

from chamber import SR, Bus, note, unit, band, seconds, colour, skin, envelope, take

HARP='vsco_harp_c5'
BELL='vsco_bell_g4'
PIANO='meta_piano_c4'
CELLO='vsco_cello_a2'


class Cue(Bus):
    def __init__(self, key, length, level=-18., wet=.17, cap=.78):
        super().__init__(length)
        self.key=key
        self.level=level
        self.wet=wet
        self.cap=cap
        self.seed=crc32(key.encode('ascii'))
        self.rng=np.random.default_rng(self.seed)

    def air(self,at,dur,level,low,high,rise=.27,pan=0.):
        self.seed+=1
        t=seconds(dur)/dur
        x=colour(dur,self.seed,low,high)
        phase=np.minimum(t/rise,(1.-t)/(1.-rise))
        self.add(at,x*np.sin(np.clip(phase,0,1)*np.pi/2)**2,level,pan)

    def pitch(self,at,source,midi,gain,length=None,pan=.0,attack=.002):
        span=self.length-at if length is None else length
        self.add(at,note(source,midi,span,attack=attack,release=min(.26,span*.49)),gain,pan)

    def thump(self,at,tone=58,gain=.69,span=.088):
        self.add(at,skin(min(self.length-at,span*7),tone*3.71,tone,.017,span),gain)

    def scatter(self,at,total,num,key='ceramic',value=.31,speed=1.):
        for i in range(num):
            when=at+self.rng.uniform(0,total*.98)
            self.sample(key,when,value*(1-(when-at)/total*.66),self.rng.uniform(.57,1.72)*speed,.0,.174,self.rng.uniform(-.86,.86),release=.095)

    def out(self):
        self.bounce('sfx_'+self.key,self.level,self.cap,self.wet,
                    min(1.92,max(.29,self.length*1.02)),rate=32000,mono=self.length<.33)


def sword():
    for key,duration,ratio,shape in [('swing',.31,1.03,0),('rising_cut',.41,1.32,1),('thrust',.42,1.14,2),('plunge',.51,.69,3)]:
        c=Cue(key,duration,-16.8,.095,.88)
        c.air(0,duration*.77,.74,301,6700,.25,-.3)
        c.air(.035,duration*.83,1.,65,871,.35,.27)
        c.sample('swing',.016,.67,ratio,0,.22,.04,filt=(228,10573))
        c.sample('swoosh',.0,.84,ratio*1.48,.037,duration*.87,-.18)
        if shape==1:
            x=take('swordscrape',1.78,.184,.18,True)
            c.add(.053,envelope(unit(band(x,871,7830)),.06,.042),.34,.48)
        elif shape==2:
            c.sample('swordscrape',.027,.4,1.36,.155,.173,.29)
            c.thump(.054,84,.55,.057)
            c.pitch(.087,HARP,87,.13,.248,.39)
        elif shape==3:
            c.sample('bagclose',0.,.24,1.21,.31,.21,-.45)
            c.thump(.078,63,.57,.136)
        c.out()
    for key,source,speed,hz in [
        ('hit_flesh','hit',.94,78),('hit_wood','woodclose',1.12,106),
        ('hit_metal','anvil',.94,115),('hit','land',1.68,63),('finisher','hit',.62,54)]:
        last=key=='finisher'
        c=Cue(key,.57 if last else .32,-15.1,.18,.91)
        c.sample(source,.002,1.,speed,0.,.293,.12,filt=(63,9600))
        c.sample('woodconfirm',.003,.5,.81,0,.147,-.27)
        c.thump(.002,hz,.93,.108 if last else .066)
        c.air(.004,.101,.57,541,8400,.05)
        if key=='hit_flesh':c.sample('squish',.009,.4,1.82,.034,.216,.32)
        if key=='hit_metal':c.sample('swordscrape',.021,.41,1.24,.29,.18)
        if key=='hit_wood':c.scatter(.034,.19,3,'woodconfirm',.17)
        if last:c.sample('vsco_gong',.014,.33,1.36,0,.54,-.22)
        c.out()
    for key,tone,up in [('parry',79,1.23),('pogo',74,.81),('boss_break',67,.59)]:
        c=Cue(key,.88 if key=='pogo' else .71,-16.,.27,.87)
        c.sample('anvil',.003,.58,up)
        c.thump(.003,71,.95,.125)
        c.sample('hit',.0,.7,1.6,.0,.15)
        c.sample('chimes',.07,.18,up,13.13,.52,.44,filt=(1300,9800))
        c.scatter(.03,.32,7,'metaldrop',.14,up*1.33)
        c.pitch(.014,BELL,tone,.27,.62,-.22)
        c.air(.014,.34,.48,703,7210,.09,.29)
        if key=='pogo':
            c.air(.086,.49,.72,140,987,.32)
            c.pitch(.145,HARP,81,.24,.66,.29)
        c.out()
    c=Cue('hurt',.59,-15.4,.11,.89)
    c.sample('hit',.0,.88,.74)
    c.sample('bagclose',.013,.43,1.58,.32,.18,.33)
    c.sample('squish',.03,.47,.92,0,.33,-.21)
    c.sample('strings_sting',.01,.43,1.44,.43,.51,0,.014,.34)
    c.thump(.005,59,1.1,.14)
    c.out()
    c=Cue('death',2.25,-19.,.4)
    c.sample('vsco_gong',0,.74,.7)
    c.sample('land',.31,.82,.77)
    c.sample('metaldrop',.37,.47,.62)
    c.sample('underwater',.32,.35,1.33,4.,1.93,.0,.24,.9)
    c.pitch(.021,BELL,58,.35,1.8)
    c.out()
    c=Cue('drum',.54,-16.)
    c.sample('vsco_timpani',.0,.7,.84)
    c.thump(0.,55,1.,.134)
    c.out()


def movement():
    for j in range(4):
        key='step' if not j else 'step'+str(j+1)
        c=Cue(key,.21+j*.018,-17.5,.09)
        c.sample('step2' if j%2 else 'step',0,.61,.95+j*.08,0.,.206)
        c.sample('grasswalk',.013,.42,.82+j*.15,.015,.203,.21)
        c.thump(.015,79+j*8,.45,.036)
        c.out()
    c=Cue('jump',.344,-18.,.08)
    c.sample('grasswalk',.0,.63,1.48,.019,.155)
    c.sample('bagclose',.028,.32,1.42,.34,.22,-.26)
    c.air(.015,.3,.62,208,2110,.22,.29)
    c.thump(.003,97,.42,.037)
    c.out()
    c=Cue('land',.38,-16.,.14)
    c.sample('land',0,.92,1.2)
    c.sample('step',.017,.53,.79)
    c.thump(.021,69,.65,.085)
    c.out()
    for key,vel in [('double_jump',1.32),('dash',1.09),('leap',.79)]:
        c=Cue(key,.712,-16.8,.19,.83)
        c.sample('swoosh',.0,.74,vel,.041,.52,-.22)
        c.air(.01,.47,.86,111,1897,.14,.33)
        c.thump(.032,68,.7,.068)
        if key=='leap':
            c.sample('squish',.04,.45,1.14,.14,.44,.25)
            c.sample('creature',.07,.19,1.29,.41,.36,-.33)
            c.pitch(.025,HARP,57,.32)
            c.pitch(.08,HARP,69,.22)
        else:
            c.air(.025,.49,.54,1483,7400,.12)
            c.sample('anvil',0,.47,1.62)
            c.sample('metaldrop',.17,.22,1.24,0,.23,.23)
        c.out()
    c=Cue('heal',1.03,-19.,.31)
    c.sample('squish',.03,.24,1.61,.14,.31)
    for j,midi in enumerate([62,69,74,76]):
        c.pitch(j*.096,HARP,midi,.45-.044*j,.64,-.4+j*.23)
    c.air(.01,.84,.27,1070,5710,.53)
    c.out()

def foes():
    for key,dur,rate,start in [('enemy_hit',.16,1.42,1.06),('enemy_die',.56,.92,.85),
                         ('boss_hit',.27,.72,.71),('boss_roar',1.66,.62,.36),('slime_voice',.46,1.7,.67),('spore_voice',.32,1.95,1.64)]:
        c=Cue(key,dur,-19.,.21)
        c.sample('creature',.003,.67,rate,start,dur*.94,.06,.009,min(.09,dur*.33),filt=(87,4010))
        if key.startswith('boss'):
            c.sample('vsco_gong',.0,.48,1.13)
            c.thump(.021,53,.72,.174)
        if key in ['enemy_die','slime_voice','spore_voice']:
            c.sample('squish',.024,.52,rate*.86,.05,dur*.75,.26)
        if key.endswith('_hit'):c.sample('hit',0,.56,rate)
        c.out()
    c=Cue('boss_down',2.89,-17.,.29)
    c.sample('vsco_gong',.0,.82,.89)
    c.sample('vsco_timpani',.041,.53,.72)
    c.sample('creature',.03,.52,.54,1.11,2.36,.21,release=1.1,filt=(61,1830))
    c.scatter(.14,1.48,14,'ceramic',.36,.72)
    c.thump(.03,48,.93,.32)
    c.out()
    for key,source,ratio in [('pick_raise','swordscrape',.73),('pick_cut','swing',.72),
                        ('carapace','metaldrop',.61),('burrow','land',.71),('boss_charge','creature',.83)]:
        c=Cue(key,.61,-17.2,.22)
        c.sample(source,.0,.74,ratio,.65 if key=='boss_charge' else .13 if key=='pick_raise' else .0,.54)
        if key in ['pick_cut','burrow']:
            c.air(.0,.373,.72,120,4330,.2)
            c.thump(.037,71,.78)
            c.sample('woodclose',.021,.45,.78)
        elif key=='boss_charge':
            c.sample('strings_sting',.0,.38,.78,.14,.59,.17,.37,.06,reverse=True)
            c.air(.0,.56,.67,169,3150,.78)
        else:
            c.scatter(.043,.183,4,'metaldrop',.26,ratio)
            c.pitch(.027,BELL,58 if key=='carapace' else 66,.2)
        c.out()
    for key,rate in [('boss_slam',.74),('shockwave',1.16),('crumble',1.66),('furnace',.89)]:
        c=Cue(key,.88 if key=='shockwave' else 1.27,-16.6,.28,.87)
        c.sample('vsco_timpani',0,.79,rate)
        c.thump(.01,51+rate*9,.98,.22)
        c.sample('land',.014,.54,rate,.0,.55,-.24)
        c.air(.02,.56,.74,96,1047,.24,.25)
        if key in ('crumble','boss_slam'):
            c.scatter(.012,.57,11,'ceramic',.48,rate)
            c.sample('anvil',.016,.48,rate)
        if key=='furnace':
            c.air(.03,.97,.82,360,4590,.23)
            c.scatter(.18,.89,15,'woodconfirm',.18,1.68)
        c.out()
    for key,num,space in [('wing_dive',3,.065),('wings',5,.095)]:
        c=Cue(key,.67,-19.,.09)
        for i in range(num):
            c.air(i*space,.101,.48,349,6530,.45,(.0 if i%2 else -.23))
            c.sample('bagopen',i*space,.26,1.64,.51,.096,.23)
        if key=='wing_dive':
            c.sample('swoosh',0,.69,1.18,.04,.54)
            c.air(.11,.43,.53,156,1049,.46)
        c.out()
    for key in ['spore_charge','spore_fire']:
        c=Cue(key,.57,-18.,.19)
        if key=='spore_fire':
            c.sample('squish',.0,.56,1.91,.063,.194)
            c.sample('swing',.013,.52,1.27)
            c.thump(.003,97,.57,.05)
        else:
            c.sample('squish',.0,.59,.96,.38,.505,.03,.18,.046,reverse=True)
            c.air(.02,.42,.58,262,2670,.78)
            c.sample('creature',.19,.26,1.23,1.11,.28,.26,.15,.08)
        c.out()


def mine():
    for key in ['chain','gate','steam','helm','paper','cloth','transition','chest_open']:
        lengths={'chain':.85,'gate':1.92,'steam':1.43,'helm':.75,'paper':.59,'cloth':.66,'transition':.52,'chest_open':.89}
        c=Cue(key,lengths[key],-19.,.15)
        if key in ('chain','gate'):
            c.sample('machine',0,.47,.68,1.25,pan=-.14,attack=.061,release=.33,filt=(71,2160))
            c.scatter(.0,.69,10,'metaldrop',.37,.71)
            c.sample('woodclose',.003,.56,.71)
            if key=='gate':
                c.thump(1.34,57,.78,.18)
                c.sample('land',1.37,.82,.64)
                c.sample('swordscrape',.22,.45,.37,.035,.95)
        elif key=='steam':
            c.air(.0,1.32,.77,681,7600,.057)
            c.air(.015,.7,.81,114,2520,.12,-.27)
            c.sample('panel',.0,.45,1.31,.38,.41)
        elif key=='helm':
            c.sample('woodconfirm',0,.58,.64)
            c.sample('metaldrop',.042,.46,.77,0,.28,.08)
            c.sample('bagclose',.011,.41,.91,.32,.34,-.17)
            c.pitch(.046,BELL,62,.154)
        elif key in ('cloth','paper'):
            c.sample('bagopen',0,.5,1.2,.102 if key=='paper' else .52,.45,.27)
            c.sample('grasswalk',.048,.46,.86,.01,.43,-.26,filt=(1610,8800))
            c.air(.04,.44,.28,956,9110,.41)
        elif key=='transition':
            c.air(.002,.477,.72,155,1410,.41)
            c.sample('swoosh',0,.34,.92,0,.44,pan=-.18)
        else:
            c.sample('woodclose',0,.67,.67)
            c.sample('bagopen',.06,.36,.94,.4,.58)
            c.scatter(.12,.31,3,'metaldrop',.19)
            c.pitch(.17,HARP,69,.31)
        c.out()
    c=Cue('checkpoint',2.82,-18.4,.29,.8)
    c.sample('woodclose',.0,.63,.85)
    c.sample('swoosh',.022,.61,.67)
    c.air(.039,1.29,.58,84,930,.18)
    c.scatter(.0,1.9,24,'woodconfirm',.13,2.26)
    for i,n in enumerate([50,57,62,65,69]):
        c.pitch(.18+i*.106,'vsco_harp_c3' if i<3 else HARP,n,.34-i*.036,1.88,-.39+i*.18)
    c.pitch(.36,BELL,69,.135)
    c.out()
    for key,midi,speed in [('coins',76,1.46),('pickup',67,1.27),('limb_pickup',62,.93),
                           ('weapon_pickup',69,.93),('boots_pickup',74,1.14),('relic_pickup',77,.77)]:
        rare=key in ('weapon_pickup','relic_pickup','boots_pickup')
        c=Cue(key,1.16 if rare else .427,-18.2,.16)
        if rare:
            c.sample('swordscrape' if key=='weapon_pickup' else 'metaldrop',.0,.32,speed,.179 if key=='weapon_pickup' else 0,.45)
            c.pitch(.1,BELL,midi-12,.28)
            c.pitch(.19,HARP,midi,.34)
        else:
            c.sample('squish' if key=='limb_pickup' else 'coin',.0,.41,speed,.007,.24)
            c.pitch(.04,HARP,midi,.39)
            if key=='coins':c.sample('coin',.083,.26,1.68,0,.24,.28)
        c.out()

def murmur(c,at,dur,hz,shape,pan=0.,gain=.42):
    # 无语言的拟声，不模拟实际人物。软起音的谐波经两到三个共振峰后与气息混合。
    t=seconds(dur)
    contour=1.+.057*np.sin((t/dur+.1)*np.pi*1.56)+.008*np.sin(31*t)
    angle=np.cumsum(contour)*hz*np.pi*2/SR
    wave=sum(np.sin(angle*k)*np.exp(-.21*k) for k in range(1,17))
    voice=0.
    for i,center in enumerate(shape):
        voice=voice+unit(band(wave,center*.84,center*1.14))*[1.,.42,.16][i]
    y=voice+.49*colour(dur,c.seed,389,4720)
    c.add(at,envelope(unit(y),dur*.27,dur*.44),gain,pan)


def whispers():
    for key,hz,shape in [('keeper',149,[425,1412,2500]),('priest',92,[293,1125,2100]),('engineer',199,[556,1652,3310]),('murmur',163,[375,1205,2390])]:
        c=Cue('voice_'+key,.77,-21.,.22)
        murmur(c,.01,.308,hz,shape)
        murmur(c,.253,.274,hz*(.85 if hz<160 else 1.094),shape,.07,.31)
        c.air(0,.59,.127,1133,5140,.34,.23)
        c.out()
    c=Cue('syllable',.103,-21.5,.04,.43)
    murmur(c,0,.096,186,[475,1262,2401])
    c.out()
    for key,ratio in [('whisper',.71),('voice_whisper',.57),('inhale',.93)]:
        c=Cue(key,1.35,-22.,.42)
        c.air(.017,.82,.64,462,2950,.66,-.46)
        c.air(.238,.85,.43,750,6100,.64,.33)
        if key!='inhale':
            murmur(c,.15,.43,90,[360,580,1102],.38,.17)
            c.sample('creature',.16,.18,ratio,.33,.91,.11,.4,.28,True,(310,3810))
        else:
            c.sample('grasswalk',.14,.21,ratio,.0,.45,.23,.14,.14,True,(447,4186))
        c.out()
    for key,kind,tone,time in [('ui','woodconfirm',69,.286),('ui_hover','woodconfirm',76,.123),
                                ('pause','woodclose',50,.461),('dialogue','bagopen',65,.30)]:
        c=Cue(key,time,-20.,.12,.57)
        c.sample(kind,.0,.54,1.85 if key=='ui_hover' else 1.28,.084 if key=='dialogue' else 0,.187,filt=(174,5300))
        c.pitch(.009,HARP if key!='pause' else PIANO,tone,.54)
        c.out()
    for key,hz,last in [('heartbeat',56,False),('last_beat',46,True)]:
        c=Cue(key,2.33 if last else .71,-18.,.14)
        for t,f,vol in [(0,hz,.9),(.19,hz+6,.52)]:
            c.thump(t,f,vol,.084)
            c.air(t,.129,vol*.8,54,195,.14)
        if last:
            c.thump(.893,41,.43,.17)
            c.sample('vsco_gong',.94,.21,.37,0,1.35,0,.03,.85,filt=(51,471))
        c.out()
    for key,midi,loud in [('bell',58,.7),('altar',62,.31),('sacrifice',45,.48),
                          ('first_light',81,.53),('ending',62,.42),('true_he',65,.67)]:
        c=Cue(key,2.84 if key=='bell' else 1.71,-19.2,.42)
        c.pitch(.01,BELL if key not in ['ending','first_light'] else PIANO,midi,loud)
        c.pitch(.09,'vsco_harp_c3',midi+7,.17,pan=-.32)
        if key not in ['bell','sacrifice']:
            c.pitch(.29,HARP,midi+12,.195,pan=.36)
            c.air(.0,.93,.16,570,6900,.51)
        if key=='sacrifice':c.thump(.0,51,.61,.31)
        c.out()
    c=Cue('echo_answer',2.85,-19.,.43)
    for i,t in enumerate([.0,.82,1.133]):
        c.sample('woodclose',t,.71 if not i else .48,.72 if not i else .97,0,.48,-.26+i*.33)
        c.pitch(t+.033,BELL,50 if i==0 else 57,.187,1.51)
    c.out()
    c=Cue('bind_start',1.99,-21.,.29)
    c.sample('strings_sting',0,.38,.88,.29,1.95,0,.54,.054,True,(94,3400))
    c.air(.28,1.68,.46,144,1580,.88)
    c.out()
    for key,pitch,instrument in [('eye_opens',74,'chimes'),('root_binds',62,'squish'),
                             ('heart_opens',57,'ceramic'),('steam_bind',69,'anvil')]:
        c=Cue(key,1.94,-16.6,.33,.87)
        c.thump(.011,57,.83,.169)
        c.pitch(.002,BELL,pitch-12,.46,1.76)
        c.sample(instrument,0,.42,.84,12.95 if instrument=='chimes' else 0.,1.34,.29,release=.5)
        c.air(.0,.83,.56,210,5100,.12,-.23)
        c.scatter(.021,.49,8,'metaldrop' if key=='steam_bind' else 'ceramic',.169)
        if key=='heart_opens':
            c.thump(.184,60,.67,.17)
            c.sample('creature',.11,.23,.62,.764,1.35,-.38,.23,.38)
        if key=='root_binds':c.scatter(.071,.72,8,'woodconfirm',.32,.78)
        if key=='eye_opens':c.pitch(.11,HARP,86,.32,1.24,.42)
        c.out()


if __name__=='__main__':
    sword()
    movement()
    foes()
    mine()
    whispers()
