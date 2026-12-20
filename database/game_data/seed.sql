-- ============================================================
-- 共生之缚 Symbiont —— 游戏内容库初始数据（M0 占位，M1 起按 GDD 扩充）
-- 注: 所有 JSON 列必须是合法 JSON 字符串。
-- ============================================================

-- ---------- 物品 ----------
INSERT INTO items (id, name, type, desc, icon, stats, obtain, flags) VALUES
  ('iron_sword',   '铁剑',     'weapon',   '地牢守尸人留下的制式铁剑。', '', '{"atk": 10}', 'map_pickup', '{}'),
  ('wood_shield',  '木盾',     'shield',   '能格挡正面攻击的木盾。',       '', '{"def": 3}',  'map_pickup', '{}'),
  ('grappling_hook','钩锁',    'upgrade',  '可抓取金属锚点的钩锁，大幅扩展移动范围。', '', '{}', 'map_pickup', '{"movement": "hookshot"}'),
  ('steam_boots',  '蒸汽靴',   'upgrade',  '工程师的蒸汽动力靴，跳跃可二段。', '', '{}', 'faction_engineer', '{"movement": "double_jump", "faction": "engineer"}'),
  ('tainted_leg',  '污化之腿', 'upgrade',  '献祭改造的腿部，长按可大跳。', '', '{}', 'sacrifice', '{"movement": "big_jump", "faction": "heretic"}'),
  ('monster_limb', '怪物肢体', 'quest',    '沾染邪神气息的怪物残肢，可献祭。', '', '{}', 'enemy_drop', '{}');

-- ---------- 敌人 ----------
INSERT INTO enemies (id, name, hp, speed, behavior, attack_damage, drops, desc) VALUES
  ('patrol_slime',  '巡逻史莱姆', 8,  40, 'patrol', 1, '{"sacrifice_part": "monster_limb"}', '第一层最常见的敌人，直线巡逻。'),
  ('spore_shooter', '孢子射手',   6,  20, 'ranged', 1, '{"sacrifice_part": "monster_limb"}', '远程吐孢子弹，近距离无力。'),
  ('dive_fly',      '俯冲飞虫',   5,  120, 'dive',   1, '{"sacrifice_part": "monster_limb"}', '空中巡游，发现玩家后俯冲。'),
  ('gatekeeper_boss','守门 Boss', 24,  60, 'boss',   2, '{"soul": 50}', '第三层把守出路，结局结算的关键；上一任走到这里的容器。');

-- ---------- NPC ----------
INSERT INTO npc (id, name, faction, location, desc) VALUES
  ('heretic_priest',  '异教徒祭司', 'heretic',  '第二层东侧祭坛', '提供献祭路线：腿部改造与手臂攻击。'),
  ('engineer_master', '工程师',     'engineer', '第二层西侧工坊', '提供探索路线：蒸汽靴二段跳与武器升级。'),
  ('watchman',        '守钟人',     '',         '第一层钟厅',     '上一批失败的容器，割断钟绳后被锁在钟下；重复给钟厅机关提示。');

-- ---------- 对话 ----------
INSERT INTO dialogues (id, npc_id, title, lines, next_id, branch) VALUES
  ('intro_parasite_1', '', '有了躯体',
   '[{"speaker": "寄生体", "text": "想要眼睛，想要腿……"}, {"speaker": "寄生体", "text": "想要一对眼睛吗？到前面去，拿东西来换。"}, {"speaker": "寄生体", "text": "往前走。顺便提一句，你身上残留的血，已经所剩无几。"}]',
   'intro_parasite_2', ''),
  ('intro_parasite_2', '', '第一句指引',
   '[{"speaker": "", "text": "晕眩散去，你仍觉得自己浮在虚无里。"}, {"speaker": "", "text": "你试着伸手，真切地摸到自己的手和脚；再往上，摸到自己的脸——眼眶是空的。"}]',
   '', ''),
  ('refuse_die', '', '拒绝',
   '[{"speaker": "寄生体", "text": "你拒绝了。那就慢慢看着自己散掉，剩下的我收下。"}]',
   '', 'ending:refuse_die'),
  ('tutorial_beast', '', '前面有活的东西',
   '[{"speaker": "寄生体", "text": "前面那东西一直在这儿等着，不是刚掉下来的。"}, {"speaker": "寄生体", "text": "它会自己扑上来，你现在这点血挨一下就知道疼了。"}, {"speaker": "寄生体", "text": "挨完就退回火边，火能给你补回一颗心。"}]',
   '', ''),
  ('tutorial_colossus', '', '凿到一半的石像',
   '[{"speaker": "寄生体", "text": "这尊石像比地牢还老，脸被人凿平了，只剩下肩膀还撑着上面那层岩壁。"}, {"speaker": "寄生体", "text": "他们凿到一半就停了，像是下面压着的东西忽然动了一下。"}]',
   '', ''),
  ('tutorial_cage', '', '吊笼',
   '[{"speaker": "寄生体", "text": "铁笼挂在过道上方，离地半个人高，里面那团东西一直没动过。"}, {"speaker": "寄生体", "text": "你走近的时候它动了一下，链条跟着响了几声，然后又沉回去，像什么都没发生。"}]',
   '', ''),
  ('tutorial_chasm', '', '过河之前',
   '[{"speaker": "寄生体", "text": "几块石台是后来才有人摆上去的，铁链还钉在崖壁上，锈得看不出原来是什么样子。"}, {"speaker": "寄生体", "text": "走的时候别往下看。那下面是空的，掉下去连回声都传不回来。"}]',
   '', ''),
  ('heretic_offer', 'heretic_priest', '异教徒的提议',
   '[{"speaker": "祭司", "text": "成为我们的一员，接受神的赐福。你的肢体将化作武器。"}]',
   '', ''),
  ('engineer_offer', 'engineer_master', '工程师的提议',
   '[{"speaker": "工程师", "text": "别听那帮疯子。帮我修好蒸汽机，我给你蒸汽靴和更好的剑。"}]',
   '', '');

-- ---------- 对话 · 第一层 锈钟回廊（M2 剧情） ----------
-- 结构：进入时播 floor1_enter；钟厅 floor1_bell；祭坛 floor1_altar；
-- 扩建段断桥 floor1_bridge、遗物廊 floor1_relic；层门 floor1_gate。
INSERT INTO dialogues (id, npc_id, title, lines, next_id, branch) VALUES
  ('floor1_enter', '', '锈钟回廊',
   '[{"speaker": "寄生体", "text": "往下，一直往下。钟早就停了，可你听——还有东西在敲。"}, {"speaker": "寄生体", "text": "这里死过很多人。他们的骨头还热着，够你走很远。"}]',
   '', ''),
  ('floor1_bell', '', '断绳',
   '[{"speaker": "寄生体", "text": "那口钟是异教徒挂上去的。钟声能压住下面的东西，可惜绳子断了。"}, {"speaker": "寄生体", "text": "听见了吗？钟底下有东西在啃同类的骨头。"}, {"speaker": "寄生体", "text": "钟绳不是自己断的。有人从上面割断了它。"}]',
   '', ''),
  ('floor1_altar', '', '第二座祭坛',
   '[{"speaker": "寄生体", "text": "又一座祭坛。把手伸进去，我给你新的力量。"}, {"speaker": "寄生体", "text": "别怕疼。疼是活着的人才有的东西。"}]',
   '', ''),
  ('floor1_bridge', '', '断桥',
   '[{"speaker": "寄生体", "text": "桥是给朝圣者走的。钟响之前，这里每天有人排队。"}, {"speaker": "寄生体", "text": "后来他们发现，走到桥中央的人不会再回来。"}, {"speaker": "寄生体", "text": "你看桥板下面的抓痕——它们是从下面往上抓的。"}]',
   '', ''),
  ('floor1_relic', '', '遗物廊',
   '[{"speaker": "寄生体", "text": "这些龛里放的不是死人。是还没死透的容器。"}, {"speaker": "寄生体", "text": "教会把失败的祭品摆在这里，等它们自己长回去。"}, {"speaker": "寄生体", "text": "别碰石棺。里面的东西认得你的味道。"}]',
   '', ''),
  ('floor1_gate', '', '通往上一层',
   '[{"speaker": "寄生体", "text": "上去就是第二层。别急着走——先把这里吃干净。"}, {"speaker": "寄生体", "text": "你越强，我越像你。"}]',
   '', ''),
  ('floor1_watchman', 'watchman', '守钟人',
   '[{"speaker": "守钟人", "text": "别碰那根绳子。钟一响，下面的东西就知道有人来了。"}, {"speaker": "守钟人", "text": "我割断过它一次。后来他们把我锁在钟下，让我听它空响。"}, {"speaker": "守钟人", "text": "你要过去，就拉绳。骨门只认钟声，不认人。"}]',
   '', ''),
  ('floor1_watchman_after', 'watchman', '钟响之后',
   '[{"speaker": "守钟人", "text": "听见了吗？它在钟肚子里翻身。"}, {"speaker": "守钟人", "text": "骨门开了。你欠下面的东西一笔债，记得还。"}]',
   '', ''),
  ('floor1_bell_ring', '', '锈钟',
   '[{"speaker": "寄生体", "text": "好孩子。再响一点，让它记住你的味道。"}]',
   '', ''),
  ('floor1_soul_boss', '', '灵魂聚合体',
   '[{"speaker": "寄生体", "text": "门厅里有东西。不是一个人，是很多人的魂挤在一起。"}, {"speaker": "寄生体", "text": "献祭没成的都在这儿。教会把它们倒进一口钟里，等着炼成什么。"}, {"speaker": "寄生体", "text": "它认得你身上的味道 —— 和你一样，它也想长回去。"}]',
   '', ''),
  ('sacrifice_after_1', '', '第一道馈赠',
   '[{"speaker": "", "text": "你把捡来的东西放进祭坛的一瞬间，一阵撕心裂肺的疼痛袭来……"}, {"speaker": "", "text": "视野忽然铺开了。石缝里的苔、脚下的灰，第一次有了颜色——你第一次体会到「看见」。"}, {"speaker": "寄生体", "text": "这是一道馈赠。感受到了吗？付出得越多，获取得越多。继续前行吧。"}]',
   '', ''),
  ('sacrifice_after_2', '', '第二道馈赠',
   '[{"speaker": "寄生体", "text": "第二道。它已经学会用你的眼睛看路了。"}, {"speaker": "寄生体", "text": "再喂下去，你就分不清是谁在走路。"}]',
   '', '');

-- ---------- 对话 · 第二层 铸炉与圣坛（M3 剧情） ----------
-- 两个 NPC 各有一套 offer（第一次听）/ confirm（第二次按 K 确认）/ after（选完再聊）。
-- 选择结果由 floor2.gd 写 GameManager.faction，台词不写死在代码里。
INSERT INTO dialogues (id, npc_id, title, lines, next_id, branch) VALUES
  ('floor2_enter', '', '铸炉与圣坛',
   '[{"speaker": "寄生体", "text": "上面有人在烧炉子，也有人点着骨头。两边都觉得自己在救你。"}, {"speaker": "寄生体", "text": "别急着信。先听他们把话说完，再决定把哪条腿交出去。"}]',
   '', ''),
  ('floor2_engineer_offer', 'engineer_master', '工程师的提议',
   '[{"speaker": "工程师", "text": "站住。你从下面爬上来的？那口钟响的时候，整座工坊都在震。"}, {"speaker": "工程师", "text": "我修了一辈子蒸汽机，现在只差一个人帮我压住第三根管子。"}, {"speaker": "工程师", "text": "帮我，我给你一双蒸汽靴。跳得一样高，可你能在半空中再借一次力。"}]',
   '', ''),
  ('floor2_engineer_confirm', 'engineer_master', '把命押在蒸汽上',
   '[{"speaker": "工程师", "text": "想清楚了？靴子一旦上脚，就再也拆不下来。"}, {"speaker": "工程师", "text": "行。记住：蒸汽只认活人。你死了，它就把你当废铁吐出来。"}]',
   '', ''),
  ('floor2_engineer_after', 'engineer_master', '工坊里的规矩',
   '[{"speaker": "工程师", "text": "别把炉门关死。留一条缝，压力才有地方去。"}, {"speaker": "工程师", "text": "上面那扇门后是守门的东西。它不怕火，也不怕蒸汽。"}]',
   '', ''),
  ('floor2_heretic_offer', 'heretic_priest', '祭司的提议',
   '[{"speaker": "祭司", "text": "孩子，你身上有神的味道。不是香水，是血里长出来的那种。"}, {"speaker": "祭司", "text": "工程师给你铁，我给你肉。铁会锈，肉会记得怎么长回来。"}, {"speaker": "祭司", "text": "让我把你的腿接上神性。跳得一样高，可你会听见落地时骨头在唱歌。"}]',
   '', ''),
  ('floor2_heretic_confirm', 'heretic_priest', '把命押在骨头上',
   '[{"speaker": "祭司", "text": "别怕。第一刀下去会疼，第二刀开始就是恩典。"}, {"speaker": "祭司", "text": "你的腿会先学会走路，再学会自己找路。到那时，你最好还认得自己。"}]',
   '', ''),
  ('floor2_heretic_after', 'heretic_priest', '圣坛上的规矩',
   '[{"speaker": "祭司", "text": "神不说话。祂只在你献上东西时，轻轻动一下。"}, {"speaker": "祭司", "text": "上面的人把门守得很紧。他们怕的不是你，是你身后那位。"}]',
   '', ''),
  ('floor2_gate', '', '封印门之后',
   '[{"speaker": "寄生体", "text": "第二层到头了。门上的齿轮和骨环都亮了，只认你选的那一边。"}, {"speaker": "寄生体", "text": "再往上就是守门的东西。它闻得出你身上有几个人。"}]',
   '', '');

-- ---------- 对话 · 第三层 守门者之厅（M3 剧情） ----------
-- 守门者是上一任容器；Boss 死后的低语把“你也是容器”挑明。
INSERT INTO dialogues (id, npc_id, title, lines, next_id, branch) VALUES
  ('floor3_enter', '', '守门者之厅',
   '[{"speaker": "寄生体", "text": "别出声。它在这里守了很久，久到忘了自己原来也是人。"}, {"speaker": "寄生体", "text": "门就在它背后。想出去，就得先让它躺下。"}]',
   '', ''),
  ('floor3_boss_intro', 'gatekeeper_boss', '上一任容器',
   '[{"speaker": "守门者", "text": "又来了一个。你身上有它的味道，比我当年还重。"}, {"speaker": "守门者", "text": "我数过。走到这里的每一个人，都以为自己能出去。"}, {"speaker": "守门者", "text": "门归我守。你要过去，就把我剩下的这点东西也拿走吧。"}]',
   '', ''),
  ('floor3_after_boss', '', '门开了',
   '[{"speaker": "寄生体", "text": "看，它倒下了。和你一样，都是被喂出来的东西。"}, {"speaker": "寄生体", "text": "现在门开了。你身上带走了多少，门外的人就会看见多少。"}]',
   '', ''),
  ('true_he_return', '', '回到起点',
   '[{"speaker": "寄生体", "text": "你真的回来了。旧货梯还能动，说明这地方也记得你。"}, {"speaker": "寄生体", "text": "上一次你在这里献出第一块骨头。手从那天起就没干净过。"}, {"speaker": "寄生体", "text": "石碗还在。把留下的那块放回去，别交给我。"}]',
   '', ''),
  ('true_he_relic_pickup', '', '第一块骨头',
   '[{"speaker": "寄生体", "text": "一块发白的旧骨片，没被消化干净——留好，回去要用。"}, {"speaker": "寄生体", "text": "那是你第一次献出去的东西。拿回祭坛，放回碗里。这一次，别求它收下。"}]',
   '', '');

-- ---------- 结局 ----------
INSERT INTO endings (id, name, condition, weight, desc) VALUES
  ('refuse_die',   '拒绝献祭（死）', '新手教程中选择拒绝献祭', 1, '隐藏结局：宁死不屈，游戏结束。'),
  ('human',        '人类结局',      '击败守门 Boss 且献祭次数 == 1', 5, '只献出过一次血肉的人，还认得出自己的影子。你凭自己的意志走出了地牢——但寄生物还在暗处，等着下一个容器。'),
  ('transformed',  '异化结局',      '击败守门 Boss 且献祭次数 > 1', 5, '你朝出口走去，献祭留下的畸变开始不受控制地蔓延。身形被缓缓重塑——你成了刚才打倒的那个守门者。心智一点点被抽离，意识沉入黑暗。游戏结束。
可这不是终点：守门者本就被寄生物附身，它借你的每一次献祭完成转移，把你塑成新的容器。你的灵魂坠入更深的深渊，在寄生物本心的禁地里，与它展开最后一场鏖战。'),
  ('true_he',      '真结局 HE',     '击败守门 Boss 后回到起点取得特殊道具并完成反噬', 3, '深渊底部万籁俱寂，只有一颗心脏在缓慢搏动。你闯进了寄生物的本心禁地。
它很诧异。属于你的心智与它的心智在这里殊死相搏。最后赢的是你——畸变一寸寸退去，你重新变回一个普通人。');

-- ---------- 献祭改造 ----------
INSERT INTO sacrifices (id, part, route, desc, effect) VALUES
  ('arm_claw',  'arm', 'heretic', '手臂改造：以肢体为武器，超高攻低防。', '{"attack_mode": "arm_claw"}'),
  ('leg_taint', 'leg', 'heretic', '在工坊献出一截残肢，落地后按 Shift 跃上高台。无法再穿蒸汽靴。', '{"jump": "big_jump"}');

-- 第一幕的独立条目。保留旧关卡的数值，已有存档仍可按旧规则继续。

INSERT INTO enemies (id, name, hp, speed, behavior, attack_damage, drops, desc) VALUES
  ('hollow_sprout', '苔心黏菌', 15, 28, 'hop', 1, '{"coins":3,"limbs":1}', '在湿苔上弹跳。它的残肢能唤醒石眼。'),
  ('hollow_moth', '纸翅蛾', 20, 78, 'dive', 1, '{"coins":6,"limbs":1}', '它先在头顶打个转，再贴地扑来。有时会回身再扑一次。'),
  ('hollow_skeleton', '白骨矿工', 35, 55, 'lunge', 1, '{"coins":8,"limbs":1}', '旧班次结束了，矿工仍在巡道。躲过第一镐，留心它回身补的那一下。'),
  ('hollow_crab', '晶甲虫', 35, 44, 'brace', 1, '{"coins":8,"ore":1}', '蓝光聚在前壳时，试试从头顶下劈。它刹住脚时两侧都会震起石屑。'),
  ('hollow_spitter', '锈孢伞', 25, 0, 'ranged', 1, '{"coins":7,"limbs":1}', '在管道下靠热气生长，一口吐出三颗孢子。用刀迎上去，能把它们打回原处。'),
  ('hollow_ram', '撞角 · 白壳', 120, 87, 'boss', 1, '{"coins":22,"ore":1,"limbs":1}', '石壁上有弯角形的撞痕。它撞上石壁后，先看头顶。角壳开裂时，它会蹬墙再冲一次。'),
  ('hollow_warden', '鸣钟守卫', 300, 93, 'boss', 1, '{"coins":35,"ore":2}', '曾为村庄报时的升井机。第三声钟响让地面震动，炉心变红后会接第二轮。');

INSERT INTO items (id, name, type, desc, icon, stats, obtain, flags) VALUES
  ('hollow_ore', '晶矿', 'upgrade', '矿脉或晶甲虫的凝结物，能在工坊锻刃。', 'ore', '{}', 'map_pickup', '{}'),
  ('hollow_tonic', '灯草药剂', 'consumable', '按 Q 饮用。恢复两点生命，背包至多容纳五瓶。', 'tonic', '{"heal":2,"capacity":5}', 'shop', '{}'),
  ('hollow_wick', '灯芯', 'quest', '守灯人赠予的旧灯芯，可带去工坊配合铜币兑换余烬灯芯。', 'wick', '{}', 'keeper', '{}'),
  ('hollow_badge', '矿工名牌', 'quest', '三个人的名字。记得他们的人还在等。', 'tag', '{}', 'map_pickup', '{}'),
  ('hollow_regulator', '调压器', 'quest', '泵房的浮针停在零刻度。拿给机械师看看。', 'part', '{}', 'cistern', '{}'),
  ('hollow_sky', '天轮齿芯', 'quest', '连接旧吊桥的上行绞盘。', 'fuse', '{}', 'trestle', '{}'),
  ('hollow_deep', '地轮齿芯', 'quest', '供给井底排水缸的下行绞盘。', 'fuse', '{}', 'sump', '{}'),
  ('hollow_dash', '蒸汽靴', 'upgrade', '在地上或空中按 Shift 向前冲刺。落地充能。', 'part', '{}', 'engineer', '{"movement":"dash"}'),
  ('hollow_leap', '跃足', 'body_part', '从地面按 Shift 跃上高台，落地可再次起跳。', 'part', '{}', 'sacrifice', '{"movement":"leap"}'),
  ('hollow_heart', '本心', 'quest', '第三块名牌下，是你自己的名字。你的心跳从未消失。', 'tag', '{}', 'well', '{}');

INSERT INTO npc (id, name, faction, location, desc) VALUES
  ('hollow_keeper', '守灯人 · 岑', '', '守灯街', '每当有人下井，他就把灯芯剪短一点。'),
  ('hollow_engineer', '机械师 · 夏弥', 'engineer', '守灯街', '带着村民从停运的轨道上搬回了半座工坊。'),
  ('hollow_priest', '祭司 · 缄', 'heretic', '缄默礼堂', '在钟声停止之后，学会聆听缝隙里的低语。');

INSERT INTO dialogues (id, npc_id, title, lines, next_id, branch) VALUES
  ('hollow_lamps', 'hollow_keeper', '灯芯', '[{"speaker":"守灯人 · 岑","text":"我每送走一个人，就往灯里添一滴油。现在油快溢出来了，井口还是没动静。"},{"speaker":"守灯人 · 岑","text":"有三个人连名字都没带回来。白骨堆、悬索桥、沉晶井……要是见到铜名牌，帮我拾起来。"}]', '', ''),
  ('hollow_names', 'hollow_keeper', '点名', '[{"speaker":"守灯人 · 岑","text":"白石那块属于抬梁的阿稳。铜扣是修桥的绮。蓝晶这块……背面为什么刻着你的名字？"},{"speaker":"守灯人 · 岑","text":"守卫停下来以后，把三块名牌送回你掉下来的地方。到井底，叫一遍自己的名字。"}]', '', ''),
  ('hollow_trade', 'hollow_engineer', '最后一台泵', '[{"speaker":"机械师 · 夏弥","text":"听见那声咳嗽了吗？是我们的水泵。再停一夜，下面那些屋子就都淹了。"},{"speaker":"机械师 · 夏弥","text":"拿这把钥匙，顺街东的管子爬上高架，往右进泵房。开西边的进水阀，再开东边高台的排气阀，把底下的调压器带回来。"},{"speaker":"机械师 · 夏弥","text":"想过断桥？我有双靴子，也收着一截会跳的东西。等你回来，把两样摆一起，你自己挑。"}]', '', ''),
  ('hollow_fitted', 'hollow_engineer', '点火', '[{"speaker":"机械师 · 夏弥","text":"指针在动了！听，隔壁那台老磨又开始转了。"},{"speaker":"机械师 · 夏弥","text":"这套靴子给你。走到断轨边缘再起跳，到了最高处按 Shift 向前冲。矿车也重新通汽了。"}]', '', ''),
  ('hollow_changed', 'hollow_engineer', '另一双腿', '[{"speaker":"机械师 · 夏弥","text":"你把膝盖也送给井底那东西了？算了，坐下，我给你把外面的布扎紧些。"},{"speaker":"机械师 · 夏弥","text":"靴子穿不上了，照样能帮我们。站在地上按 Shift 跃到高处。矿车也通了，下次记得坐车回来。"}]', '', ''),
  ('hollow_alloy', 'hollow_engineer', '给村子留一盏灯', '[{"speaker":"机械师 · 夏弥","text":"两颗齿芯凑齐，就能把绞盘推到顶。可升降机只肯听守卫的。"},{"speaker":"机械师 · 夏弥","text":"我想把余汽分给村庄。带上这块护心铜片，替大家去敲最后一次钟。"}]', '', ''),
  ('hollow_prior', 'hollow_priest', '一具身躯', '[{"speaker":"祭司 · 缄","text":"你没听见吗？在你的两次心跳之间，还有另一个人敲门。"},{"speaker":"祭司 · 缄","text":"教堂左边的钟绳通往白骨栈道。去矿井找齐两颗齿芯，回来告诉我，你想让谁走出这具身体。"}]', '', ''),
  ('hollow_hunger', 'hollow_priest', '同一口呼吸', '[{"speaker":"祭司 · 缄","text":"我们把枯骨叫怪物，又把缝在身上的东西叫命。你给它起过名字吗？"},{"speaker":"祭司 · 缄","text":"把余汽送进石眼，让它和你一同呼吸。第三击和下劈会借到它的力量，但它也会跟你上去。"}]', '', ''),
  ('hollow_letter', '', '工头留下的纸', '[{"speaker":"工头留下的纸","text":"交班前数三下。第一下，离开吊索。第二下，别碰炉心。第三下，跳起来。"},{"speaker":"工头留下的纸","text":"谁把钟绳割了？后来每到交班，我只能听见它在铁皮里捶。"}]', '', ''),
  ('hollow_voice', '', '背后的人', '[{"speaker":"背后的人","text":"再试着睁眼。远处那盏灯，看清了吗？"},{"speaker":"背后的人","text":"你的眼睛借给我，我把光还给你。\n别怕，闭眼的时候，我也看得见。"}]', '', ''),
  ('hollow_promise', '', '井口的名字', '[{"speaker":"井口的名字","text":"你依次念出阿稳、绮，最后是刻在蓝晶背面的名字。"},{"speaker":"井口的名字","text":"那张靠在你背后的脸慢慢退开。黑暗里，你听见了自己的声音。"}]', '', '');
