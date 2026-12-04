extends RefCounted
class_name WuxiaCrpgItems

## 《青溪寒刃》武侠 CRPG 深度物品、装备、行囊、NPC 随身持有物与商铺交易系统
## - 50 种江南武侠器物/兵刃/护甲/鞋履/秘卷/丹药/暗器/线索钥匙/杂物
## - 无损基础属性缓存栈（base_stats_cache），装备/卸下 100% 精确还原各项属性与 CRPG 技能
## - 为青溪渡全体 Boss、敌方护院、主线与 32 位活人 NPC 定制专属持有物、可窃取警觉度与商铺货架

const EQUIP_SLOTS: Array[String] = ["weapon", "armor", "boots", "trinket"]

const SLOT_NAMES: Dictionary = {
	"weapon": "兵刃",
	"armor": "衣甲",
	"boots": "鞋履",
	"trinket": "佩饰秘卷",
}

const CATEGORY_NAMES: Dictionary = {
	"weapon": "兵刃",
	"armor": "衣甲",
	"boots": "鞋履",
	"trinket": "佩饰",
	"consumable": "丹药食补",
	"throwable": "暗器火雷",
	"clue": "线索钥匙",
	"tool": "器物工具",
	"misc": "珍玩杂物",
}

const RARITY_NAMES: Dictionary = {
	"common": "凡品",
	"uncommon": "良品",
	"rare": "名器",
	"quest": "秘物",
}

const RARITY_COLORS: Dictionary = {
	"common": Color(0.86, 0.90, 0.91),
	"uncommon": Color(0.34, 0.88, 0.72),
	"rare": Color(0.96, 0.82, 0.44),
	"quest": Color(0.96, 0.56, 0.42),
}

const SKILL_KEYS: Array[String] = ["qiaoshou", "jianshi", "neicha", "jibian", "weishi"]

const SKILL_NAMES: Dictionary = {
	"qiaoshou": "巧手",
	"jianshi": "鉴识",
	"neicha": "内察",
	"jibian": "机变",
	"weishi": "威势",
}

const ITEM_ICON_BASE_PATH: String = "res://assets/ui/item_icons/"

const ITEM_ICON_KEYS: Array[String] = [
	"blade", "sword", "heavy_blade", "dagger", "armor", "boots", "trinket", "manual",
	"medicine", "pill", "wine", "bomb", "caltrops", "smoke", "lockpick", "key",
	"clue", "silver", "herb", "food", "token", "tea", "fabric", "misc",
]

const ITEM_ICON_MAP: Dictionary = {
	# Weapons
	"wpn_coroner_blade": "blade",
	"wpn_silver_needle_case": "dagger",
	"wpn_broken_greatsword": "sword",
	"wpn_ghost_saber": "heavy_blade",
	"wpn_iron_crossbow": "dagger",
	"wpn_willow_blade": "blade",
	"wpn_bamboo_staff": "sword",
	"wpn_fish_fillet_knife": "dagger",
	"wpn_iron_fan": "dagger",
	"wpn_blood_twin_daggers": "dagger",
	# Armors
	"arm_coroner_cloak": "armor",
	"arm_herb_robe": "armor",
	"arm_snow_mantle": "armor",
	"arm_chain_vest": "armor",
	"arm_cloth_tunic": "armor",
	"arm_salt_leather": "armor",
	"arm_silk_gown": "armor",
	# Boots
	"boot_cloud_step": "boots",
	"boot_straw_sandal": "boots",
	"boot_river_greaves": "boots",
	"boot_wuguan_cloth": "boots",
	# Trinkets & Manuals
	"trk_hanya_scroll": "manual",
	"trk_herb_tome": "manual",
	"trk_jade_pendant": "trinket",
	"trk_coroner_lantern": "trinket",
	"trk_silver_compass": "trinket",
	"trk_iron_ring": "trinket",
	# Consumables
	"con_jinchuang": "medicine",
	"con_yulu_pill": "pill",
	"con_soup_bun": "food",
	"con_osmanthus_cake": "food",
	"con_qingxi_noodle": "food",
	"con_antidote_powder": "herb",
	"con_songluo_tea": "tea",
	"con_aged_wine": "wine",
	# Throwables
	"con_huadiao": "wine",
	"con_thunder_bomb": "bomb",
	"con_poison_dart": "caltrops",
	"con_smoke_bomb": "smoke",
	# Tools
	"tool_lockpick": "lockpick",
	# Keys & Clues
	"key_salt_cellar": "key",
	"key_herb_cellar": "key",
	"clue_salt_ledger": "clue",
	"clue_spy_edict": "clue",
	"clue_shen_token": "token",
	"clue_wharf_manifest": "clue",
	"clue_salt_permit": "clue",
	"clue_sleep_herb": "herb",
	"clue_cao_blood_letter": "clue",
	"clue_qian_will_ledger": "clue",
	"clue_innkeeper_ledger": "clue",
	"clue_chen_notes": "clue",
	"clue_zhou_will": "clue",
	"clue_hua_notebook": "clue",
	"clue_boatman_log": "clue",
	"key_pawnshop_vault": "key",
	"key_watergate_sluice": "key",
	"clue_blood_contract": "clue",
	"clue_cheng_pawn_ticket": "clue",
	"clue_duanmai_rubbing_1": "manual",
	"clue_mohist_sluice_map": "manual",
	"clue_liu_letter": "clue",
	"clue_hu_ledger": "clue",
	"clue_liqi_token": "token",
	"clue_yan_edict": "clue",
	"clue_yin_dagger_notes": "manual",
	# Misc
	"misc_silver_ingot": "silver",
	"misc_jade_hairpin": "trinket",
	"misc_abacus": "misc",
	"misc_tea_brick": "tea",
	"misc_fresh_carp": "food",
	"misc_silk_bolt": "fabric",
}

const ITEMS: Dictionary = {
	# ======================== 兵刃 WEAPONS (8) ========================
	"wpn_coroner_blade": {
		"id": "wpn_coroner_blade",
		"name": "断脉验尸直刀",
		"category": "weapon",
		"rarity": "rare",
		"value": 68,
		"weight_alert": 5,
		"desc": "沈倦贴身淬寒窄锋直刀，脊厚刃薄，验骨拆招皆能直切经脉关窍。",
		"stats": {"base_dmg": 4, "jianshi": 1, "neicha": 1},
		"combat_effect": {},
		"book_text": "",
	},
	"wpn_silver_needle_case": {
		"id": "wpn_silver_needle_case",
		"name": "药王银针匣",
		"category": "weapon",
		"rarity": "rare",
		"value": 72,
		"weight_alert": 4,
		"desc": "药王谷紫檀机簧暗匣，内藏七十二枚冰蚕丝淬毒银针，出手无声。",
		"stats": {"base_dmg": 3, "qiaoshou": 2, "jianshi": 1},
		"combat_effect": {},
		"book_text": "",
	},
	"wpn_broken_greatsword": {
		"id": "wpn_broken_greatsword",
		"name": "裹布断重剑",
		"category": "weapon",
		"rarity": "rare",
		"value": 76,
		"weight_alert": 6,
		"desc": "断剑庄残存玄铁阔剑，白麻布缠柄藏锋，势大力沉，劈斩极易崩裂护体架势。",
		"stats": {"base_dmg": 5, "max_poise": 6, "weishi": 1},
		"combat_effect": {},
		"book_text": "",
	},
	"wpn_ghost_saber": {
		"id": "wpn_ghost_saber",
		"name": "鬼头大环刀",
		"category": "weapon",
		"rarity": "rare",
		"value": 98,
		"weight_alert": 6,
		"desc": "黑面曹惯用的九环厚背大砍刀，刀背九枚精钢响环震人心魄，势若狂澜。",
		"stats": {"base_dmg": 8, "max_poise": 10, "weishi": 2, "move_per_ap": -0.2},
		"combat_effect": {},
		"book_text": "",
	},
	"wpn_iron_crossbow": {
		"id": "wpn_iron_crossbow",
		"name": "提刑司袖弩",
		"category": "weapon",
		"rarity": "rare",
		"value": 92,
		"weight_alert": 5,
		"desc": "金陵提刑司暗卫制式三连发折叠臂弩，机括精密，百步穿杨。",
		"stats": {"base_dmg": 6, "qiaoshou": 2, "neicha": 1},
		"combat_effect": {},
		"book_text": "",
	},
	"wpn_willow_blade": {
		"id": "wpn_willow_blade",
		"name": "青溪柳叶刀",
		"category": "weapon",
		"rarity": "uncommon",
		"value": 38,
		"weight_alert": 4,
		"desc": "青溪铁坊锻造的江南轻便单刀，弧刃轻灵，适合快步抢攻。",
		"stats": {"base_dmg": 3, "move_per_ap": 0.2},
		"combat_effect": {},
		"book_text": "",
	},
	"wpn_bamboo_staff": {
		"id": "wpn_bamboo_staff",
		"name": "清风演武齐眉棍",
		"category": "weapon",
		"rarity": "common",
		"value": 24,
		"weight_alert": 4,
		"desc": "清风武馆以老白蜡木烤制而成的演武长棍，坚韧沉实，守势稳健。",
		"stats": {"base_dmg": 2, "max_poise": 5},
		"combat_effect": {},
		"book_text": "",
	},
	"wpn_fish_fillet_knife": {
		"id": "wpn_fish_fillet_knife",
		"name": "剔骨短刃",
		"category": "weapon",
		"rarity": "common",
		"value": 18,
		"weight_alert": 2,
		"desc": "河岸鱼贩与暗桩常藏于袖中的锋利短刀，轻巧易藏，近身偷袭颇为趁手。",
		"stats": {"base_dmg": 2, "qiaoshou": 1},
		"combat_effect": {},
		"book_text": "",
	},
	"wpn_iron_fan": {
		"id": "wpn_iron_fan",
		"name": "玄铁机关折扇",
		"category": "weapon",
		"rarity": "rare",
		"value": 78,
		"weight_alert": 4,
		"desc": "花三爷随身玄铁骨折扇，扇骨暗藏簧槽飞蝗镖与拨锁微钩，远射拆锁两不误。",
		"stats": {"base_dmg": 4, "qiaoshou": 2, "jibian": 1, "move_per_ap": 0.2},
		"combat_effect": {},
		"book_text": "",
	},
	"wpn_blood_twin_daggers": {
		"id": "wpn_blood_twin_daggers",
		"name": "血衣寒毒双匕",
		"category": "weapon",
		"rarity": "rare",
		"value": 86,
		"weight_alert": 5,
		"desc": "血衣楼甲等暗刺制式乌钢双匕，刃槽浸淬寒毒，轻盈贴手，背身急刺尤显凶戾。",
		"stats": {"base_dmg": 5, "qiaoshou": 2, "neicha": 2, "move_per_ap": 0.2},
		"combat_effect": {},
		"book_text": "",
	},

	# ======================== 衣甲 ARMORS (7) ========================
	"arm_coroner_cloak": {
		"id": "arm_coroner_cloak",
		"name": "墨黑朱里残披风",
		"category": "armor",
		"rarity": "uncommon",
		"value": 54,
		"weight_alert": 5,
		"desc": "沈倦常年夜行披挂的厚实墨染斗篷，内衬朱砂防水油绸，避雨藏影俱佳。",
		"stats": {"max_hp": 12, "max_poise": 5, "qiaoshou": 1},
		"combat_effect": {},
		"book_text": "",
	},
	"arm_herb_robe": {
		"id": "arm_herb_robe",
		"name": "药王青罗衫",
		"category": "armor",
		"rarity": "uncommon",
		"value": 56,
		"weight_alert": 4,
		"desc": "以百草汁浸染的青色蚕丝长衫，袖袋暗藏药囊，既护经脉又免毒瘴侵体。",
		"stats": {"max_hp": 10, "max_poise": 4, "jianshi": 1, "neicha": 1},
		"combat_effect": {},
		"book_text": "",
	},
	"arm_snow_mantle": {
		"id": "arm_snow_mantle",
		"name": "霜白断剑鹤氅",
		"category": "armor",
		"rarity": "rare",
		"value": 68,
		"weight_alert": 5,
		"desc": "断剑庄剑客旧式霜白外氅，肩部衬有细钢片，飘逸而不失防护。",
		"stats": {"max_hp": 14, "max_poise": 6, "move_per_ap": 0.2, "weishi": 1},
		"combat_effect": {},
		"book_text": "",
	},
	"arm_chain_vest": {
		"id": "arm_chain_vest",
		"name": "细鳞软甲",
		"category": "armor",
		"rarity": "rare",
		"value": 88,
		"weight_alert": 6,
		"desc": "百炼钢环密织的内衬软甲，可卸刀箭锐气，江湖豪客千金难求。",
		"stats": {"max_hp": 24, "max_poise": 12},
		"combat_effect": {},
		"book_text": "",
	},
	"arm_cloth_tunic": {
		"id": "arm_cloth_tunic",
		"name": "江南青布劲装",
		"category": "armor",
		"rarity": "common",
		"value": 24,
		"weight_alert": 3,
		"desc": "青溪镇武人常穿的靛蓝棉麻短打，利落耐刮，便于长途奔袭。",
		"stats": {"max_hp": 8, "max_poise": 3},
		"combat_effect": {},
		"book_text": "",
	},
	"arm_salt_leather": {
		"id": "arm_salt_leather",
		"name": "盐帮牛皮护胸",
		"category": "armor",
		"rarity": "uncommon",
		"value": 44,
		"weight_alert": 5,
		"desc": "九幽盐帮以桐油硝制的厚牛皮甲，缀有铜钉，极耐刀砍棍击。",
		"stats": {"max_hp": 16, "max_poise": 8, "weishi": 1},
		"combat_effect": {},
		"book_text": "",
	},
	"arm_silk_gown": {
		"id": "arm_silk_gown",
		"name": "苏杭云锦长衫",
		"category": "armor",
		"rarity": "uncommon",
		"value": 50,
		"weight_alert": 4,
		"desc": "锦绣绸庄上等云锦裁成的贵气长衫，穿戴后颇具名门风范，谈吐更具分量。",
		"stats": {"max_hp": 6, "jibian": 2, "weishi": 1},
		"combat_effect": {},
		"book_text": "",
	},

	# ======================== 鞋履 BOOTS (4) ========================
	"boot_cloud_step": {
		"id": "boot_cloud_step",
		"name": "踏雪无痕软靴",
		"category": "boots",
		"rarity": "rare",
		"value": 78,
		"weight_alert": 4,
		"desc": "鹿皮缝制的轻功软底靴，踏瓦无声、行步如风，实乃潜行探囊之绝配。",
		"stats": {"move_per_ap": 0.5, "qiaoshou": 2},
		"combat_effect": {},
		"book_text": "",
	},
	"boot_straw_sandal": {
		"id": "boot_straw_sandal",
		"name": "盐帮草鞋",
		"category": "boots",
		"rarity": "common",
		"value": 10,
		"weight_alert": 2,
		"desc": "码头苦力与盐帮外围常穿的粗麻草鞋，涉水不滑，轻便耐磨。",
		"stats": {"move_per_ap": 0.2},
		"combat_effect": {},
		"book_text": "",
	},
	"boot_river_greaves": {
		"id": "boot_river_greaves",
		"name": "涉水防滑绑腿靴",
		"category": "boots",
		"rarity": "uncommon",
		"value": 36,
		"weight_alert": 3,
		"desc": "青溪渡口老匠人以牛筋刻纹的雨靴，湿滑青石桥面亦能稳扎下盘。",
		"stats": {"move_per_ap": 0.3, "max_poise": 4},
		"combat_effect": {},
		"book_text": "",
	},
	"boot_wuguan_cloth": {
		"id": "boot_wuguan_cloth",
		"name": "清风千层底武靴",
		"category": "boots",
		"rarity": "uncommon",
		"value": 40,
		"weight_alert": 3,
		"desc": "清风武馆弟子定做的手工千层底布靴，轻弹护踝，起落迅捷。",
		"stats": {"move_per_ap": 0.35, "max_poise": 3, "qiaoshou": 1},
		"combat_effect": {},
		"book_text": "",
	},

	# ======================== 佩饰秘卷 TRINKETS (6) ========================
	"trk_hanya_scroll": {
		"id": "trk_hanya_scroll",
		"name": "沈家残卷·寒鸦步",
		"category": "trinket",
		"rarity": "rare",
		"value": 115,
		"weight_alert": 4,
		"desc": "十五年前寒鸦谷大火中幸存的沈氏身法秘录残页，佩身参悟可令步法凌厉。",
		"stats": {"move_per_ap": 0.4, "base_dmg": 2, "neicha": 1},
		"combat_effect": {},
		"book_text": "【沈家残卷·寒鸦步】\n\n寒鸦掠雪，唯快不破；借势欺身，先断其脉。\n凡敌持重刃而露背，当收息贴影，一击贯其肩井、天突二穴，使护体真气立溃。\n\n卷末焦痕处留有朱批小字：\n「嘉靖三十一年腊月，程氏借漕运私引诱我沈氏镖队入谷，官匪合围……」",
	},
	"trk_herb_tome": {
		"id": "trk_herb_tome",
		"name": "药王百草毒经",
		"category": "trinket",
		"rarity": "rare",
		"value": 108,
		"weight_alert": 4,
		"desc": "苏半夏秘藏的药王谷手抄孤本，详载江南毒草相克与火酒引爆之理。",
		"stats": {"jianshi": 2, "qiaoshou": 1, "max_hp": 8},
		"combat_effect": {},
		"book_text": "【药王百草毒经 · 江南卷】\n\n一、烈酒泼地，见阳炎火劲则化炽焰火海，炙灼筋骨；\n二、千毒瘴雾遇明火立起毒爆，伤及肺腑并碎护体架势；\n三、湿身涉水者寒脉大开，遭寒蝉冰针点穴必滑倒失势。\n\n夹页另附一纸验毒笔记：「青溪夜尸指甲发靛，乃水银混鸩羽所杀，非寻常溺毙。」",
	},
	"trk_jade_pendant": {
		"id": "trk_jade_pendant",
		"name": "避毒青玉佩",
		"category": "trinket",
		"rarity": "uncommon",
		"value": 64,
		"weight_alert": 2,
		"desc": "温润通透的古青玉佩，贴身佩戴可宁神定气，略御瘴疠毒雾。",
		"stats": {"max_hp": 10, "max_poise": 6, "neicha": 1},
		"combat_effect": {},
		"book_text": "",
	},
	"trk_coroner_lantern": {
		"id": "trk_coroner_lantern",
		"name": "验尸铜暖灯",
		"category": "trinket",
		"rarity": "uncommon",
		"value": 46,
		"weight_alert": 3,
		"desc": "黄铜镂花袖珍提灯，火光映照之下暗伤、血渍与袖藏密器皆无所遁形。",
		"stats": {"neicha": 2, "jianshi": 1},
		"combat_effect": {},
		"book_text": "",
	},
	"trk_silver_compass": {
		"id": "trk_silver_compass",
		"name": "漕运罗盘坠",
		"category": "trinket",
		"rarity": "uncommon",
		"value": 44,
		"weight_alert": 2,
		"desc": "老漕帮账房佩戴的嵌银小罗盘，通晓九渡水道暗语，遇事极善周旋。",
		"stats": {"jibian": 2, "neicha": 1},
		"combat_effect": {},
		"book_text": "",
	},
	"trk_iron_ring": {
		"id": "trk_iron_ring",
		"name": "铁血扳指",
		"category": "trinket",
		"rarity": "uncommon",
		"value": 50,
		"weight_alert": 2,
		"desc": "玄铁磨制的武林名宿扳指，戴于拇指既助发劲，亦显江湖煞气。",
		"stats": {"base_dmg": 3, "weishi": 2},
		"combat_effect": {},
		"book_text": "",
	},

	# ======================== 丹药食补 CONSUMABLES (8) ========================
	"con_jinchuang": {
		"id": "con_jinchuang",
		"name": "金疮散",
		"category": "consumable",
		"rarity": "common",
		"value": 12,
		"weight_alert": 1,
		"desc": "江南武林常备止血伤药，敷于创口立可恢复 32 点气血。",
		"stats": {},
		"combat_effect": {"heal": 32, "range": 3.6, "ap_cost": 1},
		"book_text": "",
	},
	"con_yulu_pill": {
		"id": "con_yulu_pill",
		"name": "九花玉露丸",
		"category": "consumable",
		"rarity": "rare",
		"value": 38,
		"weight_alert": 2,
		"desc": "以九种奇花晨露炼成的上乘灵丹，吞服恢复 55 点气血并提振 25 点真气。",
		"stats": {},
		"combat_effect": {"heal": 55, "qi_gain": 25, "range": 3.6, "ap_cost": 1},
		"book_text": "",
	},
	"con_soup_bun": {
		"id": "con_soup_bun",
		"name": "蟹粉汤包",
		"category": "consumable",
		"rarity": "common",
		"value": 6,
		"weight_alert": 1,
		"desc": "青溪西市刚出笼的热腾腾蟹粉汤包，鲜香暖胃，恢复 20 点气血。",
		"stats": {},
		"combat_effect": {"heal": 20, "range": 1.8, "ap_cost": 1},
		"book_text": "",
	},
	"con_osmanthus_cake": {
		"id": "con_osmanthus_cake",
		"name": "桂花糕",
		"category": "consumable",
		"rarity": "common",
		"value": 7,
		"weight_alert": 1,
		"desc": "软糯清甜的江南桂花米糕，食用恢复 15 点气血与 15 点真气。",
		"stats": {},
		"combat_effect": {"heal": 15, "qi_gain": 15, "range": 1.8, "ap_cost": 1},
		"book_text": "",
	},
	"con_qingxi_noodle": {
		"id": "con_qingxi_noodle",
		"name": "青溪阳春面",
		"category": "consumable",
		"rarity": "common",
		"value": 8,
		"weight_alert": 1,
		"desc": "东岸面棚现煮葱油阳春面，热汤落肚恢复 24 点气血与 8 点架势。",
		"stats": {},
		"combat_effect": {"heal": 24, "poise_restore": 8, "range": 1.8, "ap_cost": 1},
		"book_text": "",
	},
	"con_antidote_powder": {
		"id": "con_antidote_powder",
		"name": "雄黄解毒散",
		"category": "consumable",
		"rarity": "uncommon",
		"value": 16,
		"weight_alert": 1,
		"desc": "济世药铺秘制解毒散剂，立刻涤除【中毒】并恢复 14 气血与 12 架势。",
		"stats": {},
		"combat_effect": {"heal": 14, "poise_restore": 12, "cure_poison": true, "range": 3.6, "ap_cost": 1},
		"book_text": "",
	},
	"con_songluo_tea": {
		"id": "con_songluo_tea",
		"name": "徽州松萝清茶",
		"category": "consumable",
		"rarity": "common",
		"value": 10,
		"weight_alert": 1,
		"desc": "回甘清冽的徽州明前茶，饮后宁神聚气，回复 22 点真气与 10 点架势。",
		"stats": {},
		"combat_effect": {"qi_gain": 22, "poise_restore": 10, "range": 1.8, "ap_cost": 1},
		"book_text": "",
	},
	"con_aged_wine": {
		"id": "con_aged_wine",
		"name": "醉月陈年花雕",
		"category": "consumable",
		"rarity": "uncommon",
		"value": 18,
		"weight_alert": 2,
		"desc": "醉月楼窖藏十年的陈酿花雕，豪饮一口激荡内息，回复 30 真气与 14 架势。",
		"stats": {},
		"combat_effect": {"qi_gain": 30, "poise_restore": 14, "range": 1.8, "ap_cost": 1},
		"book_text": "",
	},

	# ======================== 暗器火雷 THROWABLES (4) ========================
	"con_huadiao": {
		"id": "con_huadiao",
		"name": "烧刀子烈酒囊",
		"category": "throwable",
		"rarity": "common",
		"value": 10,
		"weight_alert": 2,
		"desc": "装满烈性烧刀子的皮酒囊，战中掷出铺设半径 2.5m【烈酒】地表，遇火立成烈火海。",
		"stats": {},
		"combat_effect": {
			"dmg": 6,
			"poise_dmg": 6,
			"surface": "alcohol",
			"surface_radius": 2.5,
			"range": 7.2,
			"ap_cost": 1,
		},
		"book_text": "",
	},
	"con_thunder_bomb": {
		"id": "con_thunder_bomb",
		"name": "霹雳火雷",
		"category": "throwable",
		"rarity": "rare",
		"value": 34,
		"weight_alert": 3,
		"desc": "黑火药铁壳霹雳弹，掷向敌阵炸裂 26 点火焰伤害并点燃半径 2.4m 火海，可引爆酒海与毒瘴！",
		"stats": {},
		"combat_effect": {
			"dmg": 26,
			"poise_dmg": 18,
			"element": "fire",
			"surface": "fire",
			"surface_radius": 2.4,
			"range": 7.5,
			"ap_cost": 2,
		},
		"book_text": "",
	},
	"con_poison_dart": {
		"id": "con_poison_dart",
		"name": "淬毒铁蒺藜",
		"category": "throwable",
		"rarity": "uncommon",
		"value": 22,
		"weight_alert": 2,
		"desc": "浸过断肠草汁的菱刺暗器，投掷造成 16 点伤害并在半径 2.4m 弥散【毒瘴】。",
		"stats": {},
		"combat_effect": {
			"dmg": 16,
			"poise_dmg": 10,
			"element": "poison",
			"surface": "poison",
			"surface_radius": 2.4,
			"range": 7.8,
			"ap_cost": 1,
		},
		"book_text": "",
	},
	"con_smoke_bomb": {
		"id": "con_smoke_bomb",
		"name": "迷烟弹",
		"category": "throwable",
		"rarity": "uncommon",
		"value": 24,
		"weight_alert": 3,
		"desc": "轻掷脚下瞬间炸开青白浓烟，恢复 18 点护体架势并立即遁入【潜行】暗影！",
		"stats": {},
		"combat_effect": {
			"poise_restore": 18,
			"stealth_grant": true,
			"range": 0.0,
			"ap_cost": 1,
		},
		"book_text": "",
	},

	# ======================== 工具 TOOLS (1) ========================
	"tool_lockpick": {
		"id": "tool_lockpick",
		"name": "万能铁丝撬锁器",
		"category": "tool",
		"rarity": "common",
		"value": 9,
		"weight_alert": 1,
		"desc": "百炼细钢丝弯制的江湖开锁暗器。开启上锁箱匣时消耗 1 枚，配合高【巧手】无声启锁。",
		"stats": {},
		"combat_effect": {},
		"book_text": "",
	},

	# ======================== 线索与钥匙 CLUES / KEYS (6) ========================
	"key_salt_cellar": {
		"id": "key_salt_cellar",
		"name": "黑面曹的盐窖铁钥",
		"category": "clue",
		"rarity": "quest",
		"value": 0,
		"weight_alert": 5,
		"desc": "沉重乌黑的精铁长匙，齿口沾有粗盐结晶，可开启盐帮暗箱与济世药铺地下私盐秘匣。",
		"stats": {},
		"combat_effect": {},
		"book_text": "【黑面曹的盐窖铁钥】\n\n匙柄阴刻「九幽·癸字」三字。\n可免撬锁直接开启拱桥盐帮暗箱、码头走私盐货箱、东岸盐栈重锁货匣及药铺地下私盐秘匣。",
	},
	"clue_salt_ledger": {
		"id": "clue_salt_ledger",
		"name": "私盐密账残页",
		"category": "clue",
		"rarity": "quest",
		"value": 0,
		"weight_alert": 4,
		"desc": "自黑面曹怀中得来的油布账纸，记满青溪私盐夹带与幕后分红明细，可研读。",
		"stats": {},
		"combat_effect": {},
		"book_text": "【九幽盐帮 · 青溪私盐密账残页】\n\n十月初九，子时三刻，无灯乌篷船三艘入青溪水门，卸私盐三百六十石于药铺地窖。\n—— 程氏别院抽成四成，实付官银八百两；\n—— 提刑司金陵密使「寒铁」抽成二成，另嘱：河中浮尸既带沈家旧牌，务必尽斩青溪知情者，绝留后患！\n\n页脚押着一枚鲜红「程」字私印。",
	},
	"clue_spy_edict": {
		"id": "clue_spy_edict",
		"name": "提刑司绝密手谕",
		"category": "clue",
		"rarity": "quest",
		"value": 0,
		"weight_alert": 5,
		"desc": "提刑司暗卫弩手贴身藏匿的火漆密信，盖有金陵督察朱印，可研读。",
		"stats": {},
		"combat_effect": {},
		"book_text": "【金陵提刑司 · 绝密手谕】\n\n密令暗卫丙组：\n青溪渡验尸仵作沈倦，乃十五年前寒鸦谷沈氏镖局遗孤。\n今夜若其查明上游夜尸实为当年押镖证人，着即就地格杀，勿令其北上递状。\n盐帮黑面曹不过弃子，事成之后一并灭口，毁盐窖密账！",
	},
	"clue_shen_token": {
		"id": "clue_shen_token",
		"name": "沈家焦黑旧镖牌",
		"category": "clue",
		"rarity": "quest",
		"value": 0,
		"weight_alert": 3,
		"desc": "从青溪夜尸死死攥紧的指缝中掰出的半块焦黑黄铜镖牌，正是沈倦灭门旧物。",
		"stats": {},
		"combat_effect": {},
		"book_text": "【沈家焦黑旧镖牌】\n\n正面残存「沧州沈记威远镖局」篆文，背面被烈火灼出裂纹，却隐约可见新刻的两道指甲血痕：\n「药铺地窖」「程」\n\n十五年前寒鸦谷一夜火起，沈氏满门殉难，此牌为何会重新现身青溪渡口？",
	},
	"key_herb_cellar": {
		"id": "key_herb_cellar",
		"name": "药铺地窖铜钥",
		"category": "clue",
		"rarity": "quest",
		"value": 0,
		"weight_alert": 4,
		"desc": "系着干艾草结的青铜钥匙，用于开启济世药铺百草药柜及后院地窖暗门。",
		"stats": {},
		"combat_effect": {},
		"book_text": "【药铺地窖铜钥】\n\n青铜钥身泛着淡淡药香，牌签写着「济世堂·地字库」。\n陈老掌柜一向紧锁后院地窖，连药童也不许靠近半步。",
	},
	"clue_wharf_manifest": {
		"id": "clue_wharf_manifest",
		"name": "漕运黑船货单",
		"category": "clue",
		"rarity": "quest",
		"value": 0,
		"weight_alert": 3,
		"desc": "字迹潦草的码头夜航货单，记录着青溪水门暗渡黑船的暗号与时辰。",
		"stats": {},
		"combat_effect": {},
		"book_text": "【青溪渡口 · 夜航黑船货单】\n\n暗号：「青溪雾起，白帆不亮」。\n货目：官盐包二百袋（内夹精钢弩箭三十箱、火油十坛）。\n装船时辰：今晚子时整，由西码头水门暗道直出沧州大河。",
	},
	"clue_salt_permit": {
		"id": "clue_salt_permit",
		"name": "徽州盐引密契",
		"category": "clue",
		"rarity": "quest",
		"value": 0,
		"weight_alert": 5,
		"desc": "自醉月客栈二楼东厢房缴获的盖印盐引密契，直指徽州聚银庄与当年寒鸦沉银旧账。",
		"stats": {},
		"combat_effect": {},
		"book_text": "【徽州程氏 · 沧州盐引密契】\n\n立契双方：徽州聚银商坊大管事沈仲平、九幽盐帮黑水总舵。\n条文：癸字号官盐引三千道，折白银十二万两，分批经青溪水门暗度沧州九渡。\n夹页附批：十五年前寒鸦谷旧银已全数改铸入暗库，青溪余孽一律格杀勿论！",
	},
	"clue_sleep_herb": {
		"id": "clue_sleep_herb",
		"name": "醉仙草药包",
		"category": "clue",
		"rarity": "quest",
		"value": 0,
		"weight_alert": 2,
		"desc": "济世药铺陈老掌柜私赠的无色迷药粉，只迷人不伤命，可在醉月客栈后厨混入二楼烫酒。",
		"stats": {},
		"combat_effect": {},
		"book_text": "【药王谷偏方 · 醉仙草】\n\n遇温热花雕酒即化作无色无味清汤，饮下半盏便令内家高手四肢酸软、护体架势尽散。\n可前往醉月客栈一楼后厨炉灶处寻找店小二施计下药。",
	},
	"clue_cao_blood_letter": {
		"id": "clue_cao_blood_letter",
		"name": "黑面曹血染密函",
		"category": "clue",
		"rarity": "quest",
		"value": 0,
		"weight_alert": 5,
		"desc": "自黑面曹贴身护心镜后翻出的沾血密信，记明地下盐窖与客栈东厢的暗线暗号，可研读。",
		"stats": {},
		"combat_effect": {},
		"book_text": "【九幽盐帮 · 黑面曹血染密函】\n\n疤面洪亲启：\n今夜子时前务守药铺地下盐窖铁箍密箱，勿令外人窥见程氏洗银账。二楼钱算盘若与提刑司暗卫谈妥《徽州盐引密契》，即刻经西码头水门装船北出沧州！\n（批注：信末朱圈标明了盐窖暗道与醉月二楼东厢接头暗号。）",
	},
	"clue_qian_will_ledger": {
		"id": "clue_qian_will_ledger",
		"name": "钱算盘染血私账",
		"category": "clue",
		"rarity": "quest",
		"value": 0,
		"weight_alert": 5,
		"desc": "钱算盘倒地后自袖袋滑落的油纸私账，逐笔载明寒鸦沉银改铸流向与离渡暗号，可研读。",
		"stats": {},
		"combat_effect": {},
		"book_text": "【盐行账房 · 钱算盘染血私账】\n\n徽州程氏三批暗银皆汇入沧州聚银庄，盐引密契盖有双朱印，凭证一在东厢书案，一随身贴藏。\n账尾附注：南岸乌篷老船夫熟知沧州水路暗礁，不论威逼利诱皆须今夜开船！\n（批注：此册与双朱印盐引互为佐证，已足以直赴沧州对质。）",
	},
	"clue_innkeeper_ledger": {
		"id": "clue_innkeeper_ledger",
		"name": "醉月客栈暗房账簿",
		"category": "clue",
		"rarity": "quest",
		"value": 0,
		"weight_alert": 4,
		"desc": "孙掌柜随身私记的客栈留宿暗簿，详录二楼东厢贵客癖好与窗角灰道奇人行踪，可研读。",
		"stats": {},
		"combat_effect": {},
		"book_text": "【醉月客栈 · 孙掌柜暗房账簿】\n\n十月十一日夜：二楼东厢房由九幽盐帮钱账房包场，同行戴斗笠客腰悬金陵提刑司铜牌；二人点名只饮后厨温热的陈年花雕。\n另记：一楼西南窗角穿酱褐马甲的灰道客「花三爷」已连坐三日，似在专盯二楼动静。\n（批注：账页夹纸记明了后厨温酒时辰与花三爷落座暗记。）",
	},
	"clue_chen_notes": {
		"id": "clue_chen_notes",
		"name": "陈掌柜药房密记",
		"category": "clue",
		"rarity": "quest",
		"value": 0,
		"weight_alert": 4,
		"desc": "济世药铺陈老掌柜贴身藏匿的药方手札，写明醉仙草用法与屋后石梯地下盐窖暗门，可研读。",
		"stats": {},
		"combat_effect": {},
		"book_text": "【济世堂 · 陈掌柜药房密记】\n\n百子柜底格常备药王谷偏方「醉仙草」，溶入温热花雕无色无味，可令内家高手护体架势尽散。\n另记：盐帮近日强占屋后石梯下的前朝旧盐窖囤藏铁箍密箱，暗道东口直通青溪水门，切记谨慎！\n（批注：手札详录了醉仙草下药分寸与地下盐窖石梯方位。）",
	},
	"clue_zhou_will": {
		"id": "clue_zhou_will",
		"name": "周镇山绝笔书信",
		"category": "clue",
		"rarity": "quest",
		"value": 0,
		"weight_alert": 4,
		"desc": "清风武馆馆主周镇山怀中遗留的未寄书信，交代盐帮在客栈与盐窖的布防破绽，可研读。",
		"stats": {},
		"combat_effect": {},
		"book_text": "【清风武馆 · 周镇山绝笔书信】\n\n老夫岔气暗伤未愈，倘若遭逢不测，望后继侠士代剿青溪盐帮：\n一、醉月客栈二楼东厢外紧内松，先制暗卫弩手则钱算盘必溃；\n二、药铺地下盐窖管事疤面洪嗜酒骄狂，切防东侧水门暗哨夹击！\n（批注：信中已将清风武馆探得的盐帮布防破绽尽数托付。）",
	},
	"clue_hua_notebook": {
		"id": "clue_hua_notebook",
		"name": "花三爷江湖袖珍密录",
		"category": "clue",
		"rarity": "quest",
		"value": 0,
		"weight_alert": 4,
		"desc": "花三爷贴身袖袋中掉落的细字密录，详绘青溪暗锁机关与程氏耳目密报，可研读。",
		"stats": {},
		"combat_effect": {},
		"book_text": "【灰道百晓生 · 花三爷袖珍密录】\n\n一、醉月二楼东厢书案底格系三簧铜扣，铁丝轻挑即开，内藏《徽州盐引密契》副本；\n二、药铺地下盐窖铁箍密箱配双齿锁，借黑面曹铁钥或铁丝撬锁器皆可开启；\n三、北横街程氏别院与提刑司暗卫早有勾结，切莫单凭官府名头轻信他人。\n（批注：密录详绘客栈暗格与盐窖双齿锁机括，可独行破锁。）",
	},
	"clue_boatman_log": {
		"id": "clue_boatman_log",
		"name": "青溪老船夫水路遗册",
		"category": "clue",
		"rarity": "quest",
		"value": 0,
		"weight_alert": 3,
		"desc": "老船夫贴身油布包裹的水路图册，标注青溪至沧州九渡全线暗礁、水门与系船解缆法，可研读。",
		"stats": {},
		"combat_effect": {},
		"book_text": "【青溪渡 · 老船夫水路遗册】\n\n顺青溪向东过三里芦苇荡即入沧州大河，左避乱石滩、右随白杨灯标，亥时退潮后单人撑篙亦能安抵沧州九渡！\n另注：徽州程氏无灯黑船常从西岸药铺地下暗窖的水门悄然出货。\n（批注：凭此水路图册，可于南岸系缆乌篷船自行解缆北上沧州。）",
	},
	"key_pawnshop_vault": {
		"id": "key_pawnshop_vault",
		"name": "无影当行暗格铜匙",
		"category": "clue",
		"rarity": "quest",
		"value": 0,
		"weight_alert": 5,
		"desc": "刻着暗云回纹的双齿青铜钥匙，可免撬锁直接启开西水街无影当行内堂暗格铁匣。",
		"stats": {},
		"combat_effect": {},
		"book_text": "【无影当行 · 暗格铜匙】\n\n匙柄刻有「无影·死当」小篆，系掌柜胡半仙贴身掌管，专启后堂屏风暗格内存放程氏黑票与血衣楼卖身契的铁匣。",
	},
	"key_watergate_sluice": {
		"id": "key_watergate_sluice",
		"name": "九渡水闸机括铜钥",
		"category": "clue",
		"rarity": "quest",
		"value": 0,
		"weight_alert": 5,
		"desc": "沉重精巧的墨家六角铜钥，可插入九渡总闸房主齿轮锁芯，直接启动泄洪开道。",
		"stats": {},
		"combat_effect": {},
		"book_text": "【九渡总闸 · 墨家机括铜钥】\n\n六棱错齿铜钥，与前朝墨家铁闸绞盘严丝合缝。插入主轮右转三圈即可脱锁泄洪，令封江铁闸破水而起。",
	},
	"clue_blood_contract": {
		"id": "clue_blood_contract",
		"name": "血衣楼卖身生死契",
		"category": "clue",
		"rarity": "quest",
		"value": 0,
		"weight_alert": 5,
		"desc": "押在无影当行暗格里的朱印红契，按着殷九娘与柳如烟的血指印，焚毁可彻底断绝血衣楼挟制。",
		"stats": {},
		"combat_effect": {},
		"book_text": "【血衣楼 · 卖身生死契】\n\n立契人：甲等暗刺殷九娘、听月花魁柳如烟。\n契文：凡入血衣名册者，生死由楼主无面姑裁断；敢私逃者，株连宗族、悬红追杀至天涯海角。\n（批注：若携此契寻殷九娘或柳如烟当众付之一炬，必可折断血衣楼挟制并赢得死士倾心相投。）",
	},
	"clue_cheng_pawn_ticket": {
		"id": "clue_cheng_pawn_ticket",
		"name": "徽州程氏黑银当票",
		"category": "clue",
		"rarity": "quest",
		"value": 0,
		"weight_alert": 5,
		"desc": "无影当行暗格藏匿的死当巨额银票，印着「寒鸦官银改铸」暗号，直指徽州程氏洗银内幕。",
		"stats": {},
		"combat_effect": {},
		"book_text": "【无影当行 · 徽州程氏黑银当票】\n\n当物：前朝官铸雪花银五万两（已熔改盐引重印）。\n落款：徽州聚银庄大管事沈仲平私印。\n批注：经烟雨画舫渡转运沧州九渡，拨付东南私军军饷。凭此票既可勒索胡半仙分赃，亦可当众曝光重创程氏盐号。",
	},
	"clue_duanmai_rubbing_1": {
		"id": "clue_duanmai_rubbing_1",
		"name": "断脉图谱·初卷残拓",
		"category": "clue",
		"rarity": "quest",
		"value": 0,
		"weight_alert": 6,
		"desc": "自听月画舫二楼绣阁密匣夺回的古碑墨拓残卷，奇经破气口诀背后竟暗藏寒鸦银库墨家阵钥！",
		"stats": {},
		"combat_effect": {},
		"book_text": "【断脉图谱 · 初卷残拓】\n\n正面绘人身十二正经与奇经破气要穴，运刃点脉可碎宗师护体真气；\n背面朱砂暗纹却是前朝墨家八门生克机关密码——「坎水起闸、离火开库」，直指寒鸦谷地下三百万两官银总库！\n（批注：此乃四卷《断脉图谱》之首，血衣楼与徽州程氏正为此物大开杀戒。）",
	},
	"clue_mohist_sluice_map": {
		"id": "clue_mohist_sluice_map",
		"name": "墨家九渡水闸机关图",
		"category": "clue",
		"rarity": "quest",
		"value": 0,
		"weight_alert": 4,
		"desc": "前朝墨家工匠绘制的九渡总闸齿轮拆解图，标明三道生门暗销方位，可免检定直接泄洪破阵。",
		"stats": {},
		"combat_effect": {},
		"book_text": "【墨影机巧坊 · 九渡水闸机关图】\n\n九渡南闸设三道错齿铜销：先按离位退栓、次拨坎位引水、终转主轮三周，则万钧铁闸不费一兵一卒自行升起，激流倒灌闸房可令守军立溃！",
	},
	"clue_liu_letter": {
		"id": "clue_liu_letter",
		"name": "柳如烟血泪密笺",
		"category": "clue",
		"rarity": "quest",
		"value": 0,
		"weight_alert": 4,
		"desc": "花魁柳如烟藏于琵琶夹层的血泪绝笔，详录听月画舫二楼厉七与九渡严铁衣勾连内幕，可研读。",
		"stats": {},
		"combat_effect": {},
		"book_text": "【听月画舫 · 柳如烟血泪密笺】\n\n妾家徽州茶商，因撞破程氏暗运官银惨遭灭门，卖身契与殷九娘同锁西街无影当行暗格。\n血刃厉七携《断脉图谱》初卷残拓蛰伏二楼绣阁，却不知提刑司严铁衣早已在南岸总闸布好过河拆桥之局。\n（批注：即便柳如烟遇害，凭此密笺亦可顺藤摸瓜破除画舫暗桩。）",
	},
	"clue_hu_ledger": {
		"id": "clue_hu_ledger",
		"name": "胡半仙典当密账",
		"category": "clue",
		"rarity": "quest",
		"value": 0,
		"weight_alert": 5,
		"desc": "无影当行掌柜胡半仙贴身藏匿的流水黑账，逐笔记录程氏洗银黑票与血衣楼寄押契约，可研读。",
		"stats": {},
		"combat_effect": {},
		"book_text": "【无影当行 · 胡半仙典当密账】\n\n丙字暗格：寄押血衣楼甲等暗刺殷九娘、花魁柳如烟生死契两纸；\n丁字暗格：徽州程氏死当改铸官银黑票六张，合银五万两，经烟雨运河转入九渡总闸。\n（批注：此密账已足以彻底坐实无影当行洗银罪证，独行亦可结案。）",
	},
	"clue_liqi_token": {
		"id": "clue_liqi_token",
		"name": "血刃厉七执事铁令",
		"category": "clue",
		"rarity": "quest",
		"value": 0,
		"weight_alert": 5,
		"desc": "血衣楼暗堂执事厉七贴身佩带的猩红漆铁腰牌，背面刻有血衣楼收受程氏买命银的密押。",
		"stats": {},
		"combat_effect": {},
		"book_text": "【血衣楼 · 执事铁令】\n\n正面阴刻血鸦衔刃徽记，背面密押：「受徽州程氏重金，于烟雨画舫截杀青溪余孽沈倦，务保《断脉图谱》初卷残拓不失」。\n（批注：携此铁令可证血刃厉七已伏诛，殷九娘亦再无血衣追杀之忧。）",
	},
	"clue_yan_edict": {
		"id": "clue_yan_edict",
		"name": "严铁衣提刑密札",
		"category": "clue",
		"rarity": "quest",
		"value": 0,
		"weight_alert": 5,
		"desc": "提刑司水闸暗探严铁衣怀中密令，盖有指挥使严九龄私印，揭露封锁九渡总闸与清洗盐帮弃子之计。",
		"stats": {},
		"combat_effect": {},
		"book_text": "【金陵提刑司 · 严铁衣密札】\n\n严九龄密谕：子时前死守烟雨九渡南闸，待血衣楼与沈倦在听月画舫两败俱伤，即刻借泄洪清场收回《断脉图谱》残拓，一并灭口盐帮知情人！\n（批注：既得此札，即便严铁衣伏诛亦可径直拉动总闸手动扳手通航。）",
	},
	"clue_yin_dagger_notes": {
		"id": "clue_yin_dagger_notes",
		"name": "殷九娘影刃暗杀手记",
		"category": "clue",
		"rarity": "quest",
		"value": 0,
		"weight_alert": 4,
		"desc": "殷九娘随身细绢手记，详录听月画舫暗哨换班、无影当行暗格位置与血衣楼破招诀窍，可研读。",
		"stats": {},
		"combat_effect": {},
		"book_text": "【血衣叛刺 · 殷九娘暗杀手记】\n\n一、听月画舫栈桥酒坛可引火海，运河深水逢寒冰针必破敌势；\n二、西街无影当行北墙暗格藏有生死契与程氏黑票；\n三、血刃厉七惯用踏水掠影切后排，破其架势后封喉一击可定胜负。\n（批注：倘若殷九娘身故，凭此手记亦可补全血衣楼情报独行结案。）",
	},

	# ======================== 珍玩杂物 MISC (6) ========================
	"misc_silver_ingot": {
		"id": "misc_silver_ingot",
		"name": "官银碎锭",
		"category": "misc",
		"rarity": "uncommon",
		"value": 25,
		"weight_alert": 3,
		"desc": "成色十足的剪边官银碎锭，各大商铺当铺均可折换现银。",
		"stats": {},
		"combat_effect": {},
		"book_text": "",
	},
	"misc_jade_hairpin": {
		"id": "misc_jade_hairpin",
		"name": "翠玉步摇",
		"category": "misc",
		"rarity": "rare",
		"value": 48,
		"weight_alert": 3,
		"desc": "金陵银楼打造的翡翠流苏步摇，质地冰润，市价颇高。",
		"stats": {},
		"combat_effect": {},
		"book_text": "",
	},
	"misc_abacus": {
		"id": "misc_abacus",
		"name": "紫檀算盘",
		"category": "misc",
		"rarity": "uncommon",
		"value": 32,
		"weight_alert": 4,
		"desc": "老账房视若珍宝的小叶紫檀算盘，铜角包边，拨珠清脆。",
		"stats": {},
		"combat_effect": {},
		"book_text": "",
	},
	"misc_tea_brick": {
		"id": "misc_tea_brick",
		"name": "徽州松萝茶砖",
		"category": "misc",
		"rarity": "common",
		"value": 18,
		"weight_alert": 3,
		"desc": "压制紧实的徽州上等贡茶砖，茶商走南闯北的硬通货。",
		"stats": {},
		"combat_effect": {},
		"book_text": "",
	},
	"misc_fresh_carp": {
		"id": "misc_fresh_carp",
		"name": "青溪活鲤",
		"category": "misc",
		"rarity": "common",
		"value": 9,
		"weight_alert": 2,
		"desc": "刚从青溪河捞起的肥美金尾活鲤，鳞片泛着清亮水光。",
		"stats": {},
		"combat_effect": {},
		"book_text": "",
	},
	"misc_silk_bolt": {
		"id": "misc_silk_bolt",
		"name": "苏杭云锦匹料",
		"category": "misc",
		"rarity": "uncommon",
		"value": 36,
		"weight_alert": 4,
		"desc": "织入暗金江崖海水纹的苏杭上等云锦，轻软华贵。",
		"stats": {},
		"combat_effect": {},
		"book_text": "",
	},
}

# ======================== PARTY STATE & RUNTIME CACHE ========================
var silver: int = 88
var party_bag: Array[Dictionary] = []
var equipped: Dictionary = {}
var base_stats_cache: Dictionary = {}
var npc_inventories: Dictionary = {}
var _corpse_extracted: Dictionary = {}
var _icon_tex_cache: Dictionary = {}
var _extra_items: Dictionary = {}
var bag_revision: int = 0


func register_extra_items(defs: Dictionary) -> void:
	for k in defs.keys():
		var iid := String(k)
		if iid.is_empty():
			continue
		var v = defs[k]
		if v is Dictionary:
			_extra_items[iid] = (v as Dictionary).duplicate(true)


func has_item_def(item_id: String) -> bool:
	return ITEMS.has(item_id) or _extra_items.has(item_id)


func _raw_item_def(item_id: String) -> Dictionary:
	if ITEMS.has(item_id):
		return ITEMS[item_id] as Dictionary
	if _extra_items.has(item_id):
		return _extra_items[item_id] as Dictionary
	return {}


func _init() -> void:
	reset_party_defaults()


func reset_party_defaults() -> void:
	silver = 88
	bag_revision = 0
	party_bag.clear()
	equipped.clear()
	base_stats_cache.clear()
	npc_inventories.clear()
	_corpse_extracted.clear()

	# Starter bag (exact brief specification)
	add_item("con_jinchuang", 3, false)
	add_item("con_huadiao", 2, false)
	add_item("con_thunder_bomb", 1, false)
	add_item("con_poison_dart", 1, false)
	add_item("tool_lockpick", 3, false)
	add_item("clue_shen_token", 1, false)
	add_item("con_soup_bun", 2, false)


func bind_party(party: Array, equip_starters: bool = true) -> void:
	var starter_gear: Dictionary = {
		"shenjuan": {
			"weapon": "wpn_coroner_blade",
			"armor": "arm_coroner_cloak",
			"boots": "boot_river_greaves",
			"trinket": "trk_coroner_lantern",
		},
		"subanxia": {
			"weapon": "wpn_silver_needle_case",
			"armor": "arm_herb_robe",
			"boots": "boot_cloud_step",
			"trinket": "trk_jade_pendant",
		},
		"luqingshuang": {
			"weapon": "wpn_broken_greatsword",
			"armor": "arm_snow_mantle",
			"boots": "boot_wuguan_cloth",
			"trinket": "",
		},
		"huasanye": {
			"weapon": "wpn_iron_fan",
			"armor": "arm_silk_gown",
			"boots": "boot_cloud_step",
			"trinket": "trk_silver_compass",
		},
		"yinjiuniang": {
			"weapon": "wpn_blood_twin_daggers",
			"armor": "arm_cloth_tunic",
			"boots": "boot_cloud_step",
			"trinket": "",
		},
	}
	for u in party:
		if u == null:
			continue
		ensure_unit_base_cached(u)
		var uid: String = String(u.unit_id)
		if not equipped.has(uid):
			equipped[uid] = {"weapon": "", "armor": "", "boots": "", "trinket": ""}
		if equip_starters and starter_gear.has(uid):
			var sg: Dictionary = starter_gear[uid] as Dictionary
			for slot: String in EQUIP_SLOTS:
				(equipped[uid] as Dictionary)[slot] = String(sg.get(slot, ""))
		recompute_unit_stats(u, true)


func ensure_unit_base_cached(unit) -> void:
	if unit == null:
		return
	var uid: String = String(unit.unit_id)
	if base_stats_cache.has(uid):
		return
	var skills_copy: Dictionary = {}
	if unit.skills_crpg is Dictionary:
		for k in (unit.skills_crpg as Dictionary).keys():
			skills_copy[String(k)] = int((unit.skills_crpg as Dictionary)[k])
	for sk: String in SKILL_KEYS:
		if not skills_copy.has(sk):
			skills_copy[sk] = 4
	base_stats_cache[uid] = {
		"max_hp": int(unit.max_hp),
		"max_poise": int(unit.max_poise),
		"base_dmg": int(unit.base_dmg),
		"move_per_ap": float(unit.move_per_ap),
		"skills_crpg": skills_copy,
	}
	if not equipped.has(uid):
		equipped[uid] = {"weapon": "", "armor": "", "boots": "", "trinket": ""}


func get_item_icon_key(item_id: String) -> String:
	if ITEM_ICON_MAP.has(item_id):
		return String(ITEM_ICON_MAP[item_id])
	var lid: String = item_id.to_lower()
	var d: Dictionary = _raw_item_def(item_id)
	var cat: String = String(d.get("category", ""))
	var nm: String = String(d.get("name", ""))
	if lid.begins_with("key_") or nm.find("钥") >= 0 or nm.find("匙") >= 0:
		return "key"
	if lid.find("lockpick") >= 0 or nm.find("撬锁") >= 0 or nm.find("铁丝") >= 0:
		return "lockpick"
	if lid.find("token") >= 0 or nm.find("牌") >= 0 or nm.find("令") >= 0:
		return "token"
	if cat == "clue" or lid.begins_with("clue_") or nm.find("账") >= 0 or nm.find("手谕") >= 0 or nm.find("货单") >= 0:
		return "clue"
	if nm.find("秘卷") >= 0 or nm.find("残卷") >= 0 or nm.find("毒经") >= 0 or lid.find("scroll") >= 0 or lid.find("tome") >= 0:
		return "manual"
	if cat == "weapon":
		if nm.find("重刀") >= 0 or nm.find("大环刀") >= 0 or lid.find("ghost_saber") >= 0:
			return "heavy_blade"
		if nm.find("剑") >= 0 or lid.find("sword") >= 0:
			return "sword"
		if nm.find("短刃") >= 0 or nm.find("飞刀") >= 0 or nm.find("针") >= 0 or nm.find("弩") >= 0:
			return "dagger"
		return "blade"
	if cat == "armor":
		return "armor"
	if cat == "boots":
		return "boots"
	if cat == "trinket":
		return "trinket"
	if cat == "throwable":
		if nm.find("火雷") >= 0 or lid.find("bomb") >= 0 and lid.find("smoke") < 0:
			return "bomb"
		if nm.find("蒺藜") >= 0 or lid.find("dart") >= 0:
			return "caltrops"
		if nm.find("迷烟") >= 0 or lid.find("smoke") >= 0:
			return "smoke"
		if nm.find("酒") >= 0 or lid.find("wine") >= 0 or lid.find("huadiao") >= 0:
			return "wine"
		return "dagger"
	if cat == "consumable":
		if nm.find("丸") >= 0 or nm.find("丹") >= 0 or lid.find("pill") >= 0:
			return "pill"
		if nm.find("解毒") >= 0 or nm.find("草") >= 0 or lid.find("antidote") >= 0:
			return "herb"
		if nm.find("金疮") >= 0 or nm.find("药") >= 0 or nm.find("散") >= 0:
			return "medicine"
		if nm.find("酒") >= 0 or lid.find("wine") >= 0:
			return "wine"
		if nm.find("茶") >= 0 or lid.find("tea") >= 0:
			return "tea"
		return "food"
	if nm.find("银") >= 0 or lid.find("silver") >= 0:
		return "silver"
	if nm.find("绸") >= 0 or nm.find("锦") >= 0 or lid.find("silk") >= 0:
		return "fabric"
	if nm.find("茶") >= 0 or lid.find("tea") >= 0:
		return "tea"
	if nm.find("鲤") >= 0 or nm.find("鱼") >= 0 or nm.find("糕") >= 0 or nm.find("面") >= 0 or nm.find("包") >= 0:
		return "food"
	return "misc"


func get_item_icon_path(item_id: String) -> String:
	return ITEM_ICON_BASE_PATH + get_item_icon_key(item_id) + ".png"


func load_item_icon_texture(item_id: String) -> Texture2D:
	var key: String = get_item_icon_key(item_id)
	if _icon_tex_cache.has(key):
		return _icon_tex_cache[key] as Texture2D
	var path: String = ITEM_ICON_BASE_PATH + key + ".png"
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex == null and FileAccess.file_exists(path):
		var abs_p: String = ProjectSettings.globalize_path(path)
		var img := Image.new()
		if img.load(abs_p) == OK:
			tex = ImageTexture.create_from_image(img)
	if tex != null:
		_icon_tex_cache[key] = tex
	return tex


func get_item_def(item_id: String) -> Dictionary:
	if has_item_def(item_id):
		var out: Dictionary = _raw_item_def(item_id).duplicate(false)
		out["icon_key"] = get_item_icon_key(item_id)
		out["icon_path"] = get_item_icon_path(item_id)
		return out
	return {}


func get_item(item_id: String) -> Dictionary:
	return get_item_def(item_id)


func get_equip_dmg_bonus(unit) -> int:
	if unit == null:
		return 0
	var uid: String = String(unit.unit_id)
	if equipped.has(uid):
		var bonus: int = 0
		var slots: Dictionary = equipped[uid] as Dictionary
		for slot: String in EQUIP_SLOTS:
			var iid: String = String(slots.get(slot, ""))
			if iid.is_empty() or not has_item_def(iid):
				continue
			var st: Dictionary = _raw_item_def(iid).get("stats", {}) as Dictionary
			bonus += int(st.get("base_dmg", 0))
		return bonus
	if unit is Object and unit.has_method("has_meta") and unit.has_meta("equip_dmg_bonus"):
		return int(unit.get_meta("equip_dmg_bonus"))
	if base_stats_cache.has(uid):
		return int(unit.base_dmg) - int((base_stats_cache[uid] as Dictionary).get("base_dmg", int(unit.base_dmg)))
	return 0


func get_item_name(item_id: String) -> String:
	var d: Dictionary = get_item_def(item_id)
	return String(d.get("name", item_id))


func get_item_alert(item_id: String) -> int:
	var d: Dictionary = get_item_def(item_id)
	return clampi(int(d.get("weight_alert", 2)), 1, 6)


func is_equippable(item_id: String) -> bool:
	var d: Dictionary = get_item_def(item_id)
	if d.is_empty():
		return false
	return String(d.get("category", "")) in EQUIP_SLOTS


func is_readable(item_id: String) -> bool:
	var d: Dictionary = get_item_def(item_id)
	return not String(d.get("book_text", "")).is_empty()


func format_item_stats_summary(item_id: String) -> String:
	var d: Dictionary = get_item_def(item_id)
	if d.is_empty():
		return ""
	var parts: Array[String] = []
	var st: Dictionary = d.get("stats", {}) as Dictionary
	if st.has("max_hp"):
		var v: int = int(st["max_hp"])
		parts.append("气血 %s%d" % ["+" if v >= 0 else "", v])
	if st.has("max_poise"):
		var v2: int = int(st["max_poise"])
		parts.append("架势 %s%d" % ["+" if v2 >= 0 else "", v2])
	if st.has("base_dmg"):
		var v3: int = int(st["base_dmg"])
		parts.append("攻击 %s%d" % ["+" if v3 >= 0 else "", v3])
	if st.has("move_per_ap"):
		var v4: float = float(st["move_per_ap"])
		parts.append("移速 %s%.2fm" % ["+" if v4 >= 0.0 else "", v4])
	for sk: String in SKILL_KEYS:
		if st.has(sk):
			var sv: int = int(st[sk])
			parts.append("%s %s%d" % [String(SKILL_NAMES.get(sk, sk)), "+" if sv >= 0 else "", sv])
	var ce: Dictionary = d.get("combat_effect", {}) as Dictionary
	if not ce.is_empty():
		if int(ce.get("heal", 0)) > 0:
			parts.append("疗伤 +%d" % int(ce["heal"]))
		if int(ce.get("qi_gain", 0)) > 0:
			parts.append("真气 +%d" % int(ce["qi_gain"]))
		if int(ce.get("poise_restore", 0)) > 0:
			parts.append("架势 +%d" % int(ce["poise_restore"]))
		if bool(ce.get("cure_poison", false)):
			parts.append("解毒")
		if int(ce.get("dmg", 0)) > 0:
			parts.append("伤害 %d" % int(ce["dmg"]))
		var surf: String = String(ce.get("surface", ""))
		if not surf.is_empty():
			var surf_cn: String = {"alcohol": "烈酒", "fire": "火海", "poison": "毒瘴", "ice": "寒冰"}.get(surf, surf)
			parts.append("铺设%s %.1fm" % [surf_cn, float(ce.get("surface_radius", 2.4))])
		if bool(ce.get("stealth_grant", false)):
			parts.append("遁入潜行")
		if ce.has("ap_cost"):
			parts.append("%d AP" % int(ce["ap_cost"]))
	return " · ".join(parts)


# ======================== BAG OPERATIONS ========================
func add_item(item_id: String, qty: int = 1, stolen: bool = false) -> void:
	if qty <= 0 or not has_item_def(item_id):
		return
	bag_revision += 1
	for entry: Dictionary in party_bag:
		if String(entry.get("id", "")) == item_id and bool(entry.get("stolen", false)) == stolen:
			entry["qty"] = int(entry.get("qty", 0)) + qty
			return
	party_bag.append({
		"id": item_id,
		"qty": qty,
		"stolen": stolen,
	})


func remove_item(item_id: String, qty: int = 1, prefer_stolen: bool = false) -> bool:
	if qty <= 0 or count_item(item_id) < qty:
		return false
	var remaining: int = qty
	# First pass: preferred stolen flag; second pass: any remaining stacks
	var passes: Array[bool] = [prefer_stolen, not prefer_stolen]
	for want_stolen: bool in passes:
		if remaining <= 0:
			break
		var i: int = 0
		while i < party_bag.size() and remaining > 0:
			var entry: Dictionary = party_bag[i]
			if String(entry.get("id", "")) == item_id and bool(entry.get("stolen", false)) == want_stolen:
				var have: int = int(entry.get("qty", 0))
				var take: int = mini(have, remaining)
				entry["qty"] = have - take
				remaining -= take
				if int(entry["qty"]) <= 0:
					party_bag.remove_at(i)
					continue
			i += 1
	if remaining <= 0:
		bag_revision += 1
	return remaining <= 0


func count_item(item_id: String) -> int:
	var total: int = 0
	for entry: Dictionary in party_bag:
		if String(entry.get("id", "")) == item_id:
			total += int(entry.get("qty", 0))
	return total


func count_stolen_item(item_id: String) -> int:
	var total: int = 0
	for entry: Dictionary in party_bag:
		if String(entry.get("id", "")) == item_id and bool(entry.get("stolen", false)):
			total += int(entry.get("qty", 0))
	return total


func remove_stolen_only(item_id: String, qty: int = 1) -> bool:
	if qty <= 0 or count_stolen_item(item_id) < qty:
		return false
	var remaining: int = qty
	var i: int = 0
	while i < party_bag.size() and remaining > 0:
		var entry: Dictionary = party_bag[i]
		if String(entry.get("id", "")) == item_id and bool(entry.get("stolen", false)):
			var have: int = int(entry.get("qty", 0))
			var take: int = mini(have, remaining)
			entry["qty"] = have - take
			remaining -= take
			if int(entry["qty"]) <= 0:
				party_bag.remove_at(i)
				continue
		i += 1
	if remaining <= 0:
		bag_revision += 1
	return remaining <= 0


func reset_corpse_extractions(unit_ids: Array = []) -> void:
	if unit_ids.is_empty():
		_corpse_extracted.clear()
		return
	for raw_id in unit_ids:
		var uid: String = String(raw_id)
		_corpse_extracted.erase(uid)
		npc_inventories.erase(uid)


func get_unit_equipped(unit) -> Dictionary:
	if unit == null:
		return {"weapon": "", "armor": "", "boots": "", "trinket": ""}
	var uid: String = String(unit.unit_id)
	if not equipped.has(uid):
		equipped[uid] = {"weapon": "", "armor": "", "boots": "", "trinket": ""}
	return equipped[uid] as Dictionary


# ======================== EQUIPMENT & LOSSLESS STAT STACK ========================
func equip_item(unit, item_id: String) -> Dictionary:
	if unit == null:
		return {"ok": false, "msg": "未指定穿戴角色。"}
	var d: Dictionary = get_item_def(item_id)
	if d.is_empty():
		return {"ok": false, "msg": "未知物品：%s" % item_id}
	var slot: String = String(d.get("category", ""))
	if not (slot in EQUIP_SLOTS):
		return {"ok": false, "msg": "「%s」并非可穿戴装备。" % String(d.get("name", item_id))}
	if count_item(item_id) <= 0:
		return {"ok": false, "msg": "行囊中已无「%s」。" % String(d.get("name", item_id))}

	ensure_unit_base_cached(unit)
	var uid: String = String(unit.unit_id)
	var slots: Dictionary = get_unit_equipped(unit)

	# Preserve stolen flag cleanly if item was stolen
	var was_stolen: bool = false
	for entry: Dictionary in party_bag:
		if String(entry.get("id", "")) == item_id:
			was_stolen = bool(entry.get("stolen", false))
			break

	if not remove_item(item_id, 1, was_stolen):
		return {"ok": false, "msg": "扣除行囊装备失败。"}

	var prev_id: String = String(slots.get(slot, ""))
	if not prev_id.is_empty() and has_item_def(prev_id):
		add_item(prev_id, 1, false)

	slots[slot] = item_id
	equipped[uid] = slots
	recompute_unit_stats(unit, false)
	return {
		"ok": true,
		"slot": slot,
		"equipped_id": item_id,
		"replaced_id": prev_id,
		"msg": "%s已装备【%s】。" % [String(unit.display_name), String(d.get("name", item_id))],
	}


func unequip_slot(unit, slot: String) -> Dictionary:
	if unit == null:
		return {"ok": false, "msg": "未指定角色。"}
	if not (slot in EQUIP_SLOTS):
		return {"ok": false, "msg": "无效装备栏位：%s" % slot}

	ensure_unit_base_cached(unit)
	var uid: String = String(unit.unit_id)
	var slots: Dictionary = get_unit_equipped(unit)
	var cur_id: String = String(slots.get(slot, ""))
	if cur_id.is_empty():
		return {"ok": false, "msg": "该栏位尚未穿戴装备。"}

	slots[slot] = ""
	equipped[uid] = slots
	add_item(cur_id, 1, false)
	recompute_unit_stats(unit, false)
	return {
		"ok": true,
		"slot": slot,
		"unequipped_id": cur_id,
		"msg": "%s卸下了【%s】，已收入行囊。" % [String(unit.display_name), get_item_name(cur_id)],
	}


func recompute_unit_stats(unit, fill_full: bool = false) -> void:
	if unit == null:
		return
	ensure_unit_base_cached(unit)
	var uid: String = String(unit.unit_id)
	var base: Dictionary = base_stats_cache[uid] as Dictionary
	var prev_max_hp: int = int(unit.max_hp)
	var prev_max_poise: int = int(unit.max_poise)

	var new_max_hp: int = int(base["max_hp"])
	var new_max_poise: int = int(base["max_poise"])
	var new_base_dmg: int = int(base["base_dmg"])
	var new_move: float = float(base["move_per_ap"])

	var base_skills: Dictionary = base["skills_crpg"] as Dictionary
	var new_skills: Dictionary = {}
	for k in base_skills.keys():
		new_skills[String(k)] = int(base_skills[k])

	var equip_dmg_bonus: int = 0
	var slots: Dictionary = get_unit_equipped(unit)
	for slot: String in EQUIP_SLOTS:
		var iid: String = String(slots.get(slot, ""))
		if iid.is_empty() or not has_item_def(iid):
			continue
		var st: Dictionary = _raw_item_def(iid).get("stats", {}) as Dictionary
		new_max_hp += int(st.get("max_hp", 0))
		new_max_poise += int(st.get("max_poise", 0))
		var d_bonus: int = int(st.get("base_dmg", 0))
		new_base_dmg += d_bonus
		equip_dmg_bonus += d_bonus
		new_move += float(st.get("move_per_ap", 0.0))
		for sk: String in SKILL_KEYS:
			if st.has(sk):
				new_skills[sk] = int(new_skills.get(sk, 4)) + int(st[sk])

	unit.max_hp = maxi(10, new_max_hp)
	unit.max_poise = maxi(5, new_max_poise)
	unit.base_dmg = maxi(1, new_base_dmg)
	unit.move_per_ap = maxf(1.2, snappedf(new_move, 0.001))
	unit.skills_crpg = new_skills
	if unit is Object and unit.has_method("set_meta"):
		unit.set_meta("equip_dmg_bonus", equip_dmg_bonus)

	if fill_full:
		unit.hp = unit.max_hp
		unit.poise = unit.max_poise
	else:
		var d_hp: int = unit.max_hp - prev_max_hp
		var d_poise: int = unit.max_poise - prev_max_poise
		if bool(unit.alive):
			unit.hp = clampi(int(unit.hp) + d_hp, 1, unit.max_hp)
		else:
			unit.hp = clampi(int(unit.hp), 0, unit.max_hp)
		unit.poise = clampi(int(unit.poise) + d_poise, 0, unit.max_poise)

	if unit.has_method("refresh_status_label"):
		unit.refresh_status_label()


# ======================== OUT-OF-BATTLE CONSUMABLE USE ========================
func use_consumable_out_of_battle(unit, item_id: String) -> Dictionary:
	if unit == null or not bool(unit.alive):
		return {"ok": false, "msg": "目标角色无法使用丹药。"}
	var d: Dictionary = get_item_def(item_id)
	if d.is_empty():
		return {"ok": false, "msg": "未知物品。"}
	var cat: String = String(d.get("category", ""))
	var ce: Dictionary = d.get("combat_effect", {}) as Dictionary
	if cat == "throwable" and not bool(ce.get("stealth_grant", false)) and int(ce.get("heal", 0)) <= 0 and int(ce.get("qi_gain", 0)) <= 0 and int(ce.get("poise_restore", 0)) <= 0:
		return {"ok": false, "msg": "【%s】属战斗投掷暗器，请在交锋时施用。" % String(d.get("name", item_id))}
	if cat != "consumable" and not bool(ce.get("stealth_grant", false)):
		return {"ok": false, "msg": "【%s】不可直接服用。" % String(d.get("name", item_id))}
	if count_item(item_id) <= 0:
		return {"ok": false, "msg": "行囊中已无【%s】。" % String(d.get("name", item_id))}

	var heal_amt: int = int(ce.get("heal", 0))
	var qi_amt: int = int(ce.get("qi_gain", 0))
	var poise_amt: int = int(ce.get("poise_restore", 0))
	var cure_poison: bool = bool(ce.get("cure_poison", false))
	var grant_stealth: bool = bool(ce.get("stealth_grant", false))

	remove_item(item_id, 1, false)

	var actual_heal: int = 0
	if heal_amt > 0:
		var before_hp: int = int(unit.hp)
		var in_tree: bool = (unit is Node) and (unit as Node).is_inside_tree()
		if in_tree and unit.has_method("heal"):
			unit.heal(heal_amt)
		else:
			unit.hp = mini(int(unit.max_hp), int(unit.hp) + heal_amt)
		actual_heal = int(unit.hp) - before_hp

	var actual_qi: int = 0
	if qi_amt > 0:
		var before_qi: int = int(unit.qi)
		unit.qi = mini(int(unit.max_qi), int(unit.qi) + qi_amt)
		actual_qi = int(unit.qi) - before_qi

	var actual_poise: int = 0
	if poise_amt > 0:
		var before_p: int = int(unit.poise)
		unit.poise = mini(int(unit.max_poise), int(unit.poise) + poise_amt)
		actual_poise = int(unit.poise) - before_p

	var cured: bool = false
	if cure_poison and int(unit.poison_turns) > 0:
		unit.poison_turns = 0
		cured = true

	if unit.has_method("refresh_status_label"):
		unit.refresh_status_label()

	var eff_parts: Array[String] = []
	if heal_amt > 0:
		eff_parts.append("气血 +%d" % actual_heal)
	if qi_amt > 0:
		eff_parts.append("真气 +%d" % actual_qi)
	if poise_amt > 0:
		eff_parts.append("架势 +%d" % actual_poise)
	if cured:
		eff_parts.append("余毒已清")
	if grant_stealth:
		eff_parts.append("烟幕遮身")

	var detail: String = "、".join(eff_parts) if not eff_parts.is_empty() else "状态已定"
	return {
		"ok": true,
		"item_id": item_id,
		"item_name": String(d.get("name", item_id)),
		"healed": actual_heal,
		"qi_gained": actual_qi,
		"poise_restored": actual_poise,
		"cured_poison": cured,
		"stealth_grant": grant_stealth,
		"msg": "%s使用了【%s】（%s）。" % [String(unit.display_name), String(d.get("name", item_id)), detail],
	}


# ======================== CURATED NPC / ENEMY INVENTORIES & SHOPS ========================
func _make_held(item_id: String, qty: int = 1, alert_override: int = -1, hidden: bool = false, inspect_dc: int = 5, loot_only: bool = false) -> Dictionary:
	return {
		"id": item_id,
		"qty": qty,
		"alert": alert_override if alert_override > 0 else get_item_alert(item_id),
		"hidden": hidden,
		"inspect_dc": inspect_dc,
		"loot_only": loot_only,
	}


func _make_shop_entry(item_id: String, stock: int = 3, price_mult: float = 1.0) -> Dictionary:
	return {
		"id": item_id,
		"stock": stock,
		"price_mult": price_mult,
	}


func _get_unit_role_hint(u) -> String:
	if u == null:
		return ""
	if u is Object and u.has_method("has_meta") and u.has_meta("npc_role"):
		return String(u.get_meta("npc_role"))
	var uid: String = String(u.unit_id).to_lower()
	if uid.find("hawker") >= 0:
		return "hawker"
	if uid.find("porter") >= 0:
		return "porter"
	if uid.find("fisher") >= 0:
		return "fisher"
	if uid.find("disciple") >= 0:
		return "disciple"
	if uid.find("patron") >= 0:
		return "patron"
	if uid.find("artisan") >= 0:
		return "artisan"
	if uid.find("notice") >= 0 or uid.find("watch") >= 0 or uid.find("plaza") >= 0 or uid.find("stroller") >= 0:
		return "onlooker"
	return ""


func get_or_init_unit_inventory(u) -> Dictionary:
	if u == null:
		return {"unit_id": "", "silver": 0, "silver_alert": 2, "items": [], "shop": [], "is_merchant": false, "merchant_title": "", "alert_base": 2}
	var uid: String = String(u.unit_id)
	if npc_inventories.has(uid):
		return npc_inventories[uid] as Dictionary

	var inv: Dictionary = {
		"unit_id": uid,
		"silver": 12,
		"silver_alert": 2,
		"items": [] as Array[Dictionary],
		"shop": [] as Array[Dictionary],
		"is_merchant": false,
		"merchant_title": "",
		"alert_base": 2,
	}
	var items_arr: Array[Dictionary] = []
	var shop_arr: Array[Dictionary] = []
	var role: String = _get_unit_role_hint(u)
	var uname: String = String(u.display_name)

	match uid:
		"boss_cao":
			inv["silver"] = 42
			inv["silver_alert"] = 4
			inv["alert_base"] = 5
			items_arr.append(_make_held("key_salt_cellar", 1, 5, true, 6, false))
			items_arr.append(_make_held("clue_salt_ledger", 1, 4, true, 5, false))
			items_arr.append(_make_held("clue_cao_blood_letter", 1, 5, true, 6, true))
			items_arr.append(_make_held("con_thunder_bomb", 1, 3, false, 4, false))
			items_arr.append(_make_held("wpn_ghost_saber", 1, 6, false, 4, true))

		"spy_archer", "inn2f_spy", "cellar_crossbow":
			inv["silver"] = 28 if uid != "cellar_crossbow" else 22
			inv["silver_alert"] = 3
			inv["alert_base"] = 5
			items_arr.append(_make_held("clue_spy_edict", 1, 5, true, 6, false))
			items_arr.append(_make_held("con_poison_dart", 2, 2, false, 4, false))
			items_arr.append(_make_held("con_smoke_bomb", 1, 3, true, 5, false))
			items_arr.append(_make_held("wpn_iron_crossbow", 1, 5, false, 4, true))

		"cellar_overseer":
			inv["silver"] = 48
			inv["silver_alert"] = 4
			inv["alert_base"] = 5
			items_arr.append(_make_held("key_salt_cellar", 1, 5, true, 6, false))
			items_arr.append(_make_held("clue_salt_ledger", 1, 4, true, 5, false))
			items_arr.append(_make_held("con_thunder_bomb", 1, 3, false, 4, false))
			items_arr.append(_make_held("arm_chain_vest", 1, 5, false, 4, true))

		"cellar_alchemist", "inn2f_bodyguard":
			inv["silver"] = 20
			inv["silver_alert"] = 3
			inv["alert_base"] = 4
			items_arr.append(_make_held("con_jinchuang", 1, 1, false, 4, false))
			items_arr.append(_make_held("con_huadiao", 1, 2, false, 4, false))
			items_arr.append(_make_held("con_poison_dart" if uid == "cellar_alchemist" else "misc_silver_ingot", 1, 3, false, 4, false))

		"guard_bridge":
			inv["silver"] = 16
			inv["silver_alert"] = 2
			inv["alert_base"] = 3
			items_arr.append(_make_held("con_jinchuang", 1, 1, false, 4, false))
			items_arr.append(_make_held("con_huadiao", 1, 2, false, 4, false))
			items_arr.append(_make_held("misc_silver_ingot", 1, 3, true, 5, false))
			items_arr.append(_make_held("wpn_willow_blade", 1, 4, false, 4, true))

		"guard_plaza":
			inv["silver"] = 12
			inv["silver_alert"] = 2
			inv["alert_base"] = 3
			items_arr.append(_make_held("con_jinchuang", 1, 1, false, 4, false))
			items_arr.append(_make_held("con_huadiao", 1, 2, false, 4, false))
			items_arr.append(_make_held("misc_silver_ingot", 1, 3, false, 4, false))
			items_arr.append(_make_held("arm_salt_leather", 1, 5, false, 4, true))

		"boatman_wu":
			inv["silver"] = 14
			inv["silver_alert"] = 2
			inv["alert_base"] = 2
			items_arr.append(_make_held("clue_wharf_manifest", 1, 3, true, 5, false))
			items_arr.append(_make_held("clue_boatman_log", 1, 4, true, 5, true))
			items_arr.append(_make_held("con_huadiao", 1, 2, false, 4, false))
			items_arr.append(_make_held("misc_fresh_carp", 1, 2, false, 4, false))

		"street_waiter", "waiter_xiaoer", "innkeeper_sun":
			inv["silver"] = 68 if uid == "innkeeper_sun" else 22
			inv["silver_alert"] = 3
			inv["alert_base"] = 3
			inv["is_merchant"] = true
			inv["merchant_title"] = "醉月客栈酒食铺"
			if uid == "innkeeper_sun":
				items_arr.append(_make_held("clue_innkeeper_ledger", 1, 4, true, 5, true))
			items_arr.append(_make_held("con_aged_wine", 1, 2, false, 4, false))
			items_arr.append(_make_held("con_soup_bun", 2, 1, false, 4, false))
			items_arr.append(_make_held("misc_silver_ingot", 1, 3, true, 5, false))
			shop_arr.append(_make_shop_entry("con_aged_wine", 4, 1.0))
			shop_arr.append(_make_shop_entry("con_huadiao", 6, 1.0))
			shop_arr.append(_make_shop_entry("con_soup_bun", 8, 1.0))
			shop_arr.append(_make_shop_entry("con_osmanthus_cake", 6, 1.0))
			shop_arr.append(_make_shop_entry("con_qingxi_noodle", 5, 1.0))
			shop_arr.append(_make_shop_entry("con_songluo_tea", 5, 1.0))

		"apothecary_chen", "npc_artisan_herb":
			inv["silver"] = 78 if uid == "apothecary_chen" else 16
			inv["silver_alert"] = 3
			inv["alert_base"] = 3
			inv["is_merchant"] = true
			inv["merchant_title"] = "济世药铺"
			if uid == "apothecary_chen":
				items_arr.append(_make_held("key_herb_cellar", 1, 4, true, 5, false))
				items_arr.append(_make_held("clue_sleep_herb", 1, 3, true, 5, true))
				items_arr.append(_make_held("clue_chen_notes", 1, 4, true, 5, true))
				items_arr.append(_make_held("trk_herb_tome", 1, 5, true, 7, false))
			items_arr.append(_make_held("con_yulu_pill", 1, 2, true, 5, false))
			items_arr.append(_make_held("con_antidote_powder", 2, 1, false, 4, false))
			shop_arr.append(_make_shop_entry("con_jinchuang", 8, 1.0))
			shop_arr.append(_make_shop_entry("con_yulu_pill", 3, 1.05))
			shop_arr.append(_make_shop_entry("con_antidote_powder", 6, 1.0))
			shop_arr.append(_make_shop_entry("con_poison_dart", 4, 1.05))
			shop_arr.append(_make_shop_entry("con_smoke_bomb", 3, 1.05))
			shop_arr.append(_make_shop_entry("trk_jade_pendant", 1, 1.0))

		"npc_artisan_smith", "blacksmith_zhao":
			inv["silver"] = 105 if uid == "blacksmith_zhao" else 95
			inv["silver_alert"] = 3
			inv["alert_base"] = 3
			inv["is_merchant"] = true
			inv["merchant_title"] = "赵铁匠兵刃锻造铺" if uid == "blacksmith_zhao" else "青溪铁坊兵器铺"
			items_arr.append(_make_held("tool_lockpick", 2, 1, false, 4, false))
			items_arr.append(_make_held("wpn_fish_fillet_knife", 1, 2, false, 4, false))
			items_arr.append(_make_held("misc_silver_ingot", 1, 3, true, 5, false))
			shop_arr.append(_make_shop_entry("wpn_willow_blade", 2, 1.0))
			shop_arr.append(_make_shop_entry("wpn_bamboo_staff", 2, 1.0))
			shop_arr.append(_make_shop_entry("arm_chain_vest", 1, 1.05))
			shop_arr.append(_make_shop_entry("arm_salt_leather", 2, 1.0))
			shop_arr.append(_make_shop_entry("arm_cloth_tunic", 3, 1.0))
			shop_arr.append(_make_shop_entry("boot_river_greaves", 2, 1.0))
			shop_arr.append(_make_shop_entry("tool_lockpick", 6, 1.0))
			shop_arr.append(_make_shop_entry("con_thunder_bomb", 2, 1.1))
			shop_arr.append(_make_shop_entry("trk_iron_ring", 1, 1.0))

		"pawn_keeper":
			inv["silver"] = 160
			inv["silver_alert"] = 4
			inv["alert_base"] = 4
			inv["is_merchant"] = true
			inv["merchant_title"] = "青溪当铺 · 典当奇珍"
			items_arr.append(_make_held("misc_abacus", 1, 4, false, 4, false))
			items_arr.append(_make_held("misc_jade_hairpin", 1, 3, true, 6, false))
			items_arr.append(_make_held("trk_hanya_scroll", 1, 5, true, 7, false))
			shop_arr.append(_make_shop_entry("trk_hanya_scroll", 1, 1.05))
			shop_arr.append(_make_shop_entry("trk_coroner_lantern", 1, 1.0))
			shop_arr.append(_make_shop_entry("trk_jade_pendant", 1, 1.0))
			shop_arr.append(_make_shop_entry("trk_silver_compass", 1, 1.0))
			shop_arr.append(_make_shop_entry("trk_iron_ring", 1, 1.0))
			shop_arr.append(_make_shop_entry("wpn_willow_blade", 1, 0.95))
			shop_arr.append(_make_shop_entry("wpn_fish_fillet_knife", 2, 0.95))
			shop_arr.append(_make_shop_entry("tool_lockpick", 6, 1.0))
			shop_arr.append(_make_shop_entry("misc_jade_hairpin", 2, 1.0))
			shop_arr.append(_make_shop_entry("misc_silver_ingot", 3, 1.0))

		"npc_artisan_silk", "qian_suanpan":
			inv["silver"] = 110
			inv["silver_alert"] = 4
			inv["alert_base"] = 4
			inv["is_merchant"] = true
			inv["merchant_title"] = "锦绣绸缎杂货行" if uid == "npc_artisan_silk" else "盐行账房私售"
			if uid == "qian_suanpan":
				items_arr.append(_make_held("clue_salt_permit", 1, 6, true, 6, false))
				items_arr.append(_make_held("clue_qian_will_ledger", 1, 5, true, 6, true))
			items_arr.append(_make_held("misc_abacus", 1, 4, false, 4, false))
			items_arr.append(_make_held("misc_jade_hairpin", 1, 3, true, 6, false))
			items_arr.append(_make_held("misc_silk_bolt", 1, 4, false, 4, false))
			shop_arr.append(_make_shop_entry("arm_silk_gown", 2, 1.0))
			shop_arr.append(_make_shop_entry("boot_cloud_step", 1, 1.05))
			shop_arr.append(_make_shop_entry("boot_wuguan_cloth", 2, 1.0))
			shop_arr.append(_make_shop_entry("trk_silver_compass", 1, 1.0))
			shop_arr.append(_make_shop_entry("misc_jade_hairpin", 2, 1.0))
			shop_arr.append(_make_shop_entry("tool_lockpick", 4, 1.0))

		"master_zhou":
			inv["silver"] = 46
			inv["silver_alert"] = 4
			inv["alert_base"] = 5
			items_arr.append(_make_held("clue_zhou_will", 1, 5, true, 6, true))
			items_arr.append(_make_held("trk_iron_ring", 1, 4, true, 6, false))
			items_arr.append(_make_held("con_yulu_pill", 1, 3, false, 4, false))
			items_arr.append(_make_held("boot_wuguan_cloth", 1, 3, false, 4, false))

		"huasanye":
			inv["silver"] = 54
			inv["silver_alert"] = 5
			inv["alert_base"] = 5
			items_arr.append(_make_held("clue_hua_notebook", 1, 5, true, 6, true))
			items_arr.append(_make_held("tool_lockpick", 2, 2, false, 4, false))
			items_arr.append(_make_held("con_smoke_bomb", 1, 3, true, 5, false))
			items_arr.append(_make_held("wpn_iron_fan", 1, 6, false, 4, true))

		"yinjiuniang_npc", "yinjiuniang":
			inv["silver"] = 46
			inv["silver_alert"] = 5
			inv["alert_base"] = 5
			items_arr.append(_make_held("clue_yin_dagger_notes", 1, 5, true, 6, true))
			items_arr.append(_make_held("con_poison_dart", 2, 2, false, 4, false))
			items_arr.append(_make_held("con_smoke_bomb", 1, 3, true, 5, false))
			items_arr.append(_make_held("wpn_blood_twin_daggers", 1, 6, false, 4, true))

		"liu_ruyan":
			inv["silver"] = 58
			inv["silver_alert"] = 3
			inv["alert_base"] = 3
			items_arr.append(_make_held("clue_liu_letter", 1, 4, true, 6, true))
			items_arr.append(_make_held("misc_jade_hairpin", 1, 3, true, 5, false))
			items_arr.append(_make_held("con_yulu_pill", 1, 2, false, 4, false))
			items_arr.append(_make_held("misc_silk_bolt", 1, 4, false, 4, false))

		"hu_banxian":
			inv["silver"] = 180
			inv["silver_alert"] = 4
			inv["alert_base"] = 4
			inv["is_merchant"] = true
			inv["merchant_title"] = "无影当行 · 黑市典当"
			items_arr.append(_make_held("clue_hu_ledger", 1, 5, true, 6, true))
			items_arr.append(_make_held("key_pawnshop_vault", 1, 5, true, 6, false))
			items_arr.append(_make_held("misc_abacus", 1, 4, false, 4, false))
			items_arr.append(_make_held("misc_silver_ingot", 2, 3, true, 5, false))
			shop_arr.append(_make_shop_entry("con_smoke_bomb", 4, 1.05))
			shop_arr.append(_make_shop_entry("con_poison_dart", 5, 1.05))
			shop_arr.append(_make_shop_entry("con_thunder_bomb", 3, 1.1))
			shop_arr.append(_make_shop_entry("tool_lockpick", 8, 1.0))
			shop_arr.append(_make_shop_entry("con_yulu_pill", 3, 1.05))
			shop_arr.append(_make_shop_entry("arm_chain_vest", 1, 1.05))
			shop_arr.append(_make_shop_entry("boot_cloud_step", 1, 1.05))
			shop_arr.append(_make_shop_entry("trk_silver_compass", 1, 1.0))
			shop_arr.append(_make_shop_entry("trk_iron_ring", 1, 1.0))

		"liqi_assassin_npc", "liqi_assassin":
			inv["silver"] = 76
			inv["silver_alert"] = 5
			inv["alert_base"] = 5
			items_arr.append(_make_held("clue_liqi_token", 1, 5, true, 6, true))
			items_arr.append(_make_held("clue_duanmai_rubbing_1", 1, 6, true, 7, true))
			items_arr.append(_make_held("con_poison_dart", 2, 2, false, 4, false))
			items_arr.append(_make_held("con_smoke_bomb", 1, 3, true, 5, false))
			items_arr.append(_make_held("wpn_blood_twin_daggers", 1, 6, false, 4, true))

		"yan_tieyi_npc", "yan_tieyi":
			inv["silver"] = 72
			inv["silver_alert"] = 5
			inv["alert_base"] = 5
			items_arr.append(_make_held("clue_yan_edict", 1, 5, true, 6, true))
			items_arr.append(_make_held("key_watergate_sluice", 1, 5, true, 6, false))
			items_arr.append(_make_held("clue_mohist_sluice_map", 1, 5, true, 6, true))
			items_arr.append(_make_held("con_thunder_bomb", 1, 3, false, 4, false))
			items_arr.append(_make_held("arm_chain_vest", 1, 6, false, 4, true))

		"xueyi_blade", "yanyu_salt_enforcer", "yanyu_boat_archer", "watergate_guard", "watergate_alchemist":
			inv["silver"] = 24
			inv["silver_alert"] = 3
			inv["alert_base"] = 4
			items_arr.append(_make_held("con_jinchuang", 1, 1, false, 4, false))
			items_arr.append(_make_held("con_huadiao", 1, 2, false, 4, false))
			items_arr.append(_make_held("con_poison_dart" if uid in ["xueyi_blade", "yanyu_boat_archer", "watergate_alchemist"] else "misc_silver_ingot", 1, 3, false, 4, false))

		_:
			# Curated role-based & identity-specific pools for ALL 32 living NPCs + interior residents!
			var h: int = abs(uid.hash())
			if role == "hawker" or uname.find("摊") >= 0 or uname.find("掌灶") >= 0 or uname.find("伙计") >= 0 or uname.find("贩") >= 0:
				inv["is_merchant"] = true
				inv["silver"] = 36 + (h % 32)
				inv["silver_alert"] = 3
				inv["alert_base"] = 3
				if uid.find("tea") >= 0 or uname.find("茶") >= 0:
					inv["merchant_title"] = "青溪茶棚"
					items_arr.append(_make_held("misc_tea_brick", 1, 3, false, 4, false))
					items_arr.append(_make_held("con_songluo_tea", 2, 1, false, 4, false))
					shop_arr.append(_make_shop_entry("con_songluo_tea", 6, 1.0))
					shop_arr.append(_make_shop_entry("misc_tea_brick", 3, 1.0))
					shop_arr.append(_make_shop_entry("con_osmanthus_cake", 6, 1.0))
					shop_arr.append(_make_shop_entry("trk_coroner_lantern", 1, 1.0))
				elif uid.find("east1") >= 0 or uname.find("鱼") >= 0:
					inv["merchant_title"] = "青溪鲜鱼摊"
					items_arr.append(_make_held("misc_fresh_carp", 2, 2, false, 4, false))
					items_arr.append(_make_held("wpn_fish_fillet_knife", 1, 2, true, 5, false))
					shop_arr.append(_make_shop_entry("misc_fresh_carp", 6, 1.0))
					shop_arr.append(_make_shop_entry("wpn_fish_fillet_knife", 2, 1.0))
					shop_arr.append(_make_shop_entry("boot_straw_sandal", 4, 1.0))
					shop_arr.append(_make_shop_entry("con_qingxi_noodle", 4, 1.0))
				elif uid.find("east2") >= 0 or uname.find("面") >= 0:
					inv["merchant_title"] = "东岸阳春面棚"
					items_arr.append(_make_held("con_qingxi_noodle", 2, 1, false, 4, false))
					items_arr.append(_make_held("con_huadiao", 1, 2, false, 4, false))
					shop_arr.append(_make_shop_entry("con_qingxi_noodle", 8, 1.0))
					shop_arr.append(_make_shop_entry("con_soup_bun", 6, 1.0))
					shop_arr.append(_make_shop_entry("con_huadiao", 4, 1.0))
					shop_arr.append(_make_shop_entry("con_jinchuang", 3, 1.0))
				else:
					inv["merchant_title"] = "%s的集市货摊" % uname
					items_arr.append(_make_held("con_soup_bun", 2, 1, false, 4, false))
					items_arr.append(_make_held("con_osmanthus_cake", 2, 1, false, 4, false))
					items_arr.append(_make_held("tool_lockpick", 1, 1, true, 5, false))
					shop_arr.append(_make_shop_entry("con_soup_bun", 8, 1.0))
					shop_arr.append(_make_shop_entry("con_osmanthus_cake", 8, 1.0))
					shop_arr.append(_make_shop_entry("con_jinchuang", 4, 1.0))
					shop_arr.append(_make_shop_entry("con_huadiao", 4, 1.0))
					shop_arr.append(_make_shop_entry("tool_lockpick", 3, 1.0))

			elif role == "disciple":
				inv["silver"] = 14 + (h % 14)
				inv["silver_alert"] = 3
				inv["alert_base"] = 4
				items_arr.append(_make_held("con_jinchuang", 1, 1, false, 4, false))
				if uid == "npc_disciple_3":
					items_arr.append(_make_held("boot_wuguan_cloth", 1, 3, true, 5, false))
				else:
					items_arr.append(_make_held("con_songluo_tea", 1, 1, false, 4, false))
					items_arr.append(_make_held("con_soup_bun", 1, 1, false, 4, false))

			elif role == "patron":
				inv["silver"] = 18 + (h % 26)
				inv["silver_alert"] = 3
				inv["alert_base"] = 3
				var pick_p: int = h % 4
				if pick_p == 0:
					items_arr.append(_make_held("misc_tea_brick", 1, 3, false, 4, false))
					items_arr.append(_make_held("misc_silver_ingot", 1, 3, true, 5, false))
				elif pick_p == 1:
					items_arr.append(_make_held("misc_abacus", 1, 4, false, 4, false))
					items_arr.append(_make_held("trk_silver_compass", 1, 3, true, 6, false))
				elif pick_p == 2:
					items_arr.append(_make_held("con_aged_wine", 1, 2, false, 4, false))
					items_arr.append(_make_held("misc_jade_hairpin", 1, 3, true, 6, false))
				else:
					items_arr.append(_make_held("con_songluo_tea", 1, 1, false, 4, false))
					items_arr.append(_make_held("con_osmanthus_cake", 1, 1, false, 4, false))
					items_arr.append(_make_held("misc_silver_ingot", 1, 3, false, 4, false))

			elif role == "porter":
				inv["silver"] = 8 + (h % 9)
				inv["silver_alert"] = 2
				inv["alert_base"] = 2
				items_arr.append(_make_held("con_huadiao", 1, 2, false, 4, false))
				items_arr.append(_make_held("boot_straw_sandal", 1, 2, false, 4, false))
				if uid == "npc_porter_2" or uid == "npc_porter_3":
					items_arr.append(_make_held("clue_wharf_manifest", 1, 3, true, 5, false))

			elif role == "fisher":
				inv["silver"] = 10 + (h % 10)
				inv["silver_alert"] = 2
				inv["alert_base"] = 2
				items_arr.append(_make_held("misc_fresh_carp", 2, 2, false, 4, false))
				items_arr.append(_make_held("wpn_fish_fillet_knife", 1, 2, false, 4, false))

			elif role == "artisan":
				inv["is_merchant"] = true
				inv["merchant_title"] = "%s的铺面" % uname
				inv["silver"] = 45 + (h % 25)
				inv["silver_alert"] = 3
				inv["alert_base"] = 3
				items_arr.append(_make_held("con_songluo_tea", 1, 1, false, 4, false))
				items_arr.append(_make_held("misc_tea_brick", 1, 3, false, 4, false))
				shop_arr.append(_make_shop_entry("con_songluo_tea", 5, 1.0))
				shop_arr.append(_make_shop_entry("con_osmanthus_cake", 5, 1.0))
				shop_arr.append(_make_shop_entry("tool_lockpick", 3, 1.0))

			else:
				# Onlookers, strollers, and any extra town residents or unnamed enemies
				var is_hostile: bool = (not bool(u.is_player)) and (not bool(u.is_npc))
				inv["silver"] = (18 if is_hostile else 11) + (h % 15)
				inv["silver_alert"] = 3 if is_hostile else 2
				inv["alert_base"] = 4 if is_hostile else 2
				if uid == "npc_notice_2":
					items_arr.append(_make_held("tool_lockpick", 2, 2, true, 5, false))
					items_arr.append(_make_held("con_smoke_bomb", 1, 3, true, 6, false))
					items_arr.append(_make_held("con_jinchuang", 1, 1, false, 4, false))
				elif is_hostile:
					items_arr.append(_make_held("con_jinchuang", 1, 1, false, 4, false))
					items_arr.append(_make_held("con_huadiao", 1, 2, false, 4, false))
					items_arr.append(_make_held("misc_silver_ingot", 1, 3, false, 4, false))
				else:
					items_arr.append(_make_held("con_osmanthus_cake", 1, 1, false, 4, false))
					if h % 2 == 0:
						items_arr.append(_make_held("misc_silver_ingot", 1, 3, true, 5, false))
					else:
						items_arr.append(_make_held("con_soup_bun", 1, 1, false, 4, false))

	inv["items"] = items_arr
	inv["shop"] = shop_arr
	npc_inventories[uid] = inv
	return inv


# ======================== CORPSE LOOT EXTRACTION ========================
func extract_corpse_loot(unit) -> Dictionary:
	if unit == null:
		return {"unit_id": "", "name": "遗落行囊", "silver": 0, "items": []}
	var uid: String = String(unit.unit_id)
	if _corpse_extracted.has(uid):
		return {"unit_id": uid, "name": "%s的遗物" % String(unit.display_name), "silver": 0, "items": []}

	var inv: Dictionary = get_or_init_unit_inventory(unit)
	_corpse_extracted[uid] = true

	var drop_silver: int = int(inv.get("silver", 0))
	inv["silver"] = 0

	var drop_items: Array[Dictionary] = []
	var held_list: Array = inv.get("items", []) as Array
	for h_raw in held_list:
		var h: Dictionary = h_raw as Dictionary
		var q: int = int(h.get("qty", 0))
		var iid: String = String(h.get("id", ""))
		if q > 0 and has_item_def(iid):
			drop_items.append({"id": iid, "qty": q})
	inv["items"] = [] as Array[Dictionary]

	return {
		"unit_id": uid,
		"name": "%s的遗物" % String(unit.display_name),
		"silver": drop_silver,
		"items": drop_items,
	}


# ======================== TRADE BUY / SELL ========================
func get_buy_price(item_id: String, price_mult: float = 1.0) -> int:
	var d: Dictionary = get_item_def(item_id)
	var base_v: int = int(d.get("value", 0))
	if base_v <= 0:
		return 0
	return maxi(1, int(round(float(base_v) * price_mult)))


func get_sell_price(item_id: String, is_stolen: bool = false) -> int:
	var d: Dictionary = get_item_def(item_id)
	if String(d.get("rarity", "")) == "quest":
		return 0
	var base_v: int = int(d.get("value", 0))
	if base_v <= 0:
		return 0
	var ratio: float = 0.45 if is_stolen else 0.60
	return maxi(1, int(floor(float(base_v) * ratio)))


func buy_from_merchant(merchant_inv: Dictionary, item_id: String, qty: int = 1) -> Dictionary:
	if qty <= 0:
		return {"ok": false, "msg": "购买数量无效。"}
	var shop_list: Array = merchant_inv.get("shop", []) as Array
	var entry: Dictionary = {}
	var entry_idx: int = -1
	for i in range(shop_list.size()):
		var s: Dictionary = shop_list[i] as Dictionary
		if String(s.get("id", "")) == item_id:
			entry = s
			entry_idx = i
			break
	if entry_idx < 0:
		return {"ok": false, "msg": "铺中并无此货。"}
	var stock: int = int(entry.get("stock", 0))
	if stock < qty:
		return {"ok": false, "msg": "货架存货不足。"}

	var unit_price: int = get_buy_price(item_id, float(entry.get("price_mult", 1.0)))
	var total_cost: int = unit_price * qty
	if silver < total_cost:
		return {"ok": false, "msg": "现银不足（需 %d 两，仅有 %d 两）。" % [total_cost, silver]}

	silver -= total_cost
	merchant_inv["silver"] = int(merchant_inv.get("silver", 0)) + total_cost
	entry["stock"] = stock - qty
	if int(entry["stock"]) <= 0:
		shop_list.remove_at(entry_idx)
	add_item(item_id, qty, false)
	return {
		"ok": true,
		"cost": total_cost,
		"item_id": item_id,
		"qty": qty,
		"msg": "花费 %d 两购入【%s】x%d。" % [total_cost, get_item_name(item_id), qty],
	}


func sell_to_merchant(merchant_inv: Dictionary, item_id: String, qty: int = 1, is_stolen: bool = false) -> Dictionary:
	if qty <= 0:
		return {"ok": false, "msg": "出售数量无效。"}
	var d: Dictionary = get_item_def(item_id)
	if d.is_empty():
		return {"ok": false, "msg": "未知物品。"}
	if String(d.get("rarity", "")) == "quest":
		return {"ok": false, "msg": "【%s】乃关键秘物，不可售卖。" % String(d.get("name", item_id))}
	if count_item(item_id) < qty:
		return {"ok": false, "msg": "行囊数量不足。"}

	var unit_gain: int = get_sell_price(item_id, is_stolen)
	var total_gain: int = unit_gain * qty
	var m_silver: int = int(merchant_inv.get("silver", 0))
	if m_silver < total_gain:
		return {"ok": false, "msg": "掌柜手头现银不足（商铺仅有 %d 两）。" % m_silver}

	if not remove_item(item_id, qty, is_stolen):
		return {"ok": false, "msg": "扣除行囊物品失败。"}

	silver += total_gain
	merchant_inv["silver"] = m_silver - total_gain

	# Add sold item to merchant's shelf so player can even buy it back!
	var shop_list: Array = merchant_inv.get("shop", []) as Array
	var merged: bool = false
	for s_raw in shop_list:
		var s: Dictionary = s_raw as Dictionary
		if String(s.get("id", "")) == item_id:
			s["stock"] = int(s.get("stock", 0)) + qty
			merged = true
			break
	if not merged:
		shop_list.append(_make_shop_entry(item_id, qty, 1.0))

	return {
		"ok": true,
		"gain": total_gain,
		"item_id": item_id,
		"qty": qty,
		"msg": "售出【%s】x%d，得银 %d 两。" % [String(d.get("name", item_id)), qty, total_gain],
	}


# ======================== M6-5 JSON SERIALIZATION ========================
func serialize_state() -> Dictionary:
	var bag_out: Array = []
	for e_v in party_bag:
		if e_v is Dictionary:
			var e: Dictionary = e_v as Dictionary
			bag_out.append({
				"id": String(e.get("id", "")),
				"qty": int(e.get("qty", 0)),
				"stolen": bool(e.get("stolen", false)),
			})
	var eq_out: Dictionary = {}
	for uid_k in equipped.keys():
		var slot_map: Dictionary = equipped[uid_k] as Dictionary
		var sm_copy: Dictionary = {}
		for sl_k in EQUIP_SLOTS:
			sm_copy[sl_k] = String(slot_map.get(sl_k, ""))
		eq_out[String(uid_k)] = sm_copy

	var npc_out: Dictionary = {}
	for n_k in npc_inventories.keys():
		var inv: Dictionary = npc_inventories[n_k] as Dictionary
		var it_list: Array = []
		for h_v in inv.get("items", []):
			if h_v is Dictionary:
				var h: Dictionary = h_v as Dictionary
				it_list.append({
					"id": String(h.get("id", "")),
					"qty": int(h.get("qty", 0)),
					"alert": int(h.get("alert", 2)),
					"hidden": bool(h.get("hidden", false)),
					"inspect_dc": int(h.get("inspect_dc", 5)),
					"loot_only": bool(h.get("loot_only", false)),
				})
		var sh_list: Array = []
		for s_v in inv.get("shop", []):
			if s_v is Dictionary:
				var s: Dictionary = s_v as Dictionary
				sh_list.append({
					"id": String(s.get("id", "")),
					"stock": int(s.get("stock", 0)),
					"price_mult": float(s.get("price_mult", 1.0)),
				})
		npc_out[String(n_k)] = {
			"unit_id": String(inv.get("unit_id", n_k)),
			"silver": int(inv.get("silver", 0)),
			"silver_alert": int(inv.get("silver_alert", 2)),
			"alert_base": int(inv.get("alert_base", 2)),
			"is_merchant": bool(inv.get("is_merchant", false)),
			"merchant_title": String(inv.get("merchant_title", "")),
			"items": it_list,
			"shop": sh_list,
		}

	var corp_ids: Array = []
	for ck in _corpse_extracted.keys():
		if bool(_corpse_extracted[ck]):
			corp_ids.append(String(ck))

	return {
		"silver": silver,
		"bag_revision": bag_revision,
		"party_bag": bag_out,
		"equipped": eq_out,
		"npc_inventories": npc_out,
		"corpse_extracted": corp_ids,
	}


func deserialize_state(data: Dictionary, all_party_units: Array = []) -> void:
	if data.is_empty():
		var saved_cache: Dictionary = base_stats_cache.duplicate(true)
		var prev_rev: int = bag_revision
		reset_party_defaults()
		base_stats_cache = saved_cache
		bag_revision = prev_rev + 1
		bind_party(all_party_units, true)
		return
	silver = int(data.get("silver", 88))
	party_bag.clear()
	for e_v in data.get("party_bag", []):
		if e_v is Dictionary:
			var e: Dictionary = e_v as Dictionary
			var iid := String(e.get("id", ""))
			var q := int(e.get("qty", 0))
			if q > 0 and has_item_def(iid):
				party_bag.append({"id": iid, "qty": q, "stolen": bool(e.get("stolen", false))})

	equipped.clear()
	var eq_in = data.get("equipped", {})
	if eq_in is Dictionary:
		for uid_k in (eq_in as Dictionary).keys():
			var sm_in = (eq_in as Dictionary)[uid_k]
			if sm_in is Dictionary:
				var sm: Dictionary = {}
				for sl_k in EQUIP_SLOTS:
					sm[sl_k] = String((sm_in as Dictionary).get(sl_k, ""))
				equipped[String(uid_k)] = sm

	npc_inventories.clear()
	var npc_in = data.get("npc_inventories", {})
	if npc_in is Dictionary:
		for n_k in (npc_in as Dictionary).keys():
			var inv_v = (npc_in as Dictionary)[n_k]
			if inv_v is Dictionary:
				var inv: Dictionary = inv_v as Dictionary
				var items_arr: Array[Dictionary] = []
				for h_v in inv.get("items", []):
					if h_v is Dictionary:
						var h: Dictionary = h_v as Dictionary
						items_arr.append({
							"id": String(h.get("id", "")),
							"qty": int(h.get("qty", 0)),
							"alert": int(h.get("alert", 2)),
							"hidden": bool(h.get("hidden", false)),
							"inspect_dc": int(h.get("inspect_dc", 5)),
							"loot_only": bool(h.get("loot_only", false)),
						})
				var shop_arr: Array[Dictionary] = []
				for s_v in inv.get("shop", []):
					if s_v is Dictionary:
						var s: Dictionary = s_v as Dictionary
						shop_arr.append({
							"id": String(s.get("id", "")),
							"stock": int(s.get("stock", 0)),
							"price_mult": float(s.get("price_mult", 1.0)),
						})
				npc_inventories[String(n_k)] = {
					"unit_id": String(inv.get("unit_id", n_k)),
					"silver": int(inv.get("silver", 0)),
					"silver_alert": int(inv.get("silver_alert", 2)),
					"alert_base": int(inv.get("alert_base", 2)),
					"is_merchant": bool(inv.get("is_merchant", false)),
					"merchant_title": String(inv.get("merchant_title", "")),
					"items": items_arr,
					"shop": shop_arr,
				}

	_corpse_extracted.clear()
	for ck in data.get("corpse_extracted", []):
		_corpse_extracted[String(ck)] = true

	bag_revision = int(data.get("bag_revision", 0)) + 1
	for u in all_party_units:
		if u != null and is_instance_valid(u):
			ensure_unit_base_cached(u)
			if not equipped.has(String(u.unit_id)):
				equipped[String(u.unit_id)] = {"weapon": "", "armor": "", "boots": "", "trinket": ""}
			recompute_unit_stats(u, false)
