extends RefCounted

const JOBS := {
	"Swordsman": {"role": "Tiên phong", "color": "#e99c6e", "hp": 170.0, "atk": 21.0, "reach": 42.0, "pace": 1.02, "speed": 108.0, "skill": "Trảm kích", "paths": [["Swordmaster", "Blade Master", "Sword Saint"], ["Knight", "Crusader", "Paladin"]], "techniques": [["Kiếm khí", "Song trảm", "Thiên kiếm"], ["Hộ thuẫn", "Thánh giáp", "Bất khuất"]]},
	"Fighter": {"role": "Đấu sĩ", "color": "#ef7582", "hp": 151.0, "atk": 25.0, "reach": 39.0, "pace": 0.94, "speed": 121.0, "skill": "Chấn kích", "paths": [["Berserker", "Warlord", "Warbringer"], ["Dragoon", "Dragon Knight", "Dragon Lord"]], "techniques": [["Cuồng chiến", "Nộ kích", "Chiến thần"], ["Long kích", "Long hỏa", "Long uy"]]},
	"Mage": {"role": "Sát thương phép", "color": "#bd9aff", "hp": 97.0, "atk": 26.0, "reach": 173.0, "pace": 1.23, "speed": 83.0, "skill": "Tinh hỏa", "paths": [["Elementalist", "Elemental Master", "Arch Elementalist"], ["Sorcerer", "Warlock", "Void Arcanist"]], "techniques": [["Bão nguyên tố", "Hỏa triều", "Thiên thạch"], ["Hư ấn", "Hút sinh lực", "Vực hư không"]]},
	"Priest": {"role": "Hồi phục", "color": "#7de6bc", "hp": 112.0, "atk": 15.0, "reach": 162.0, "pace": 1.12, "speed": 85.0, "skill": "Hồi quang", "paths": [["Cleric", "High Priest", "Archbishop"], ["Oracle", "Prophet", "Seraph"]], "techniques": [["Phúc lành", "Tịnh hóa", "Thánh quang"], ["Tiên tri", "Thiên hộ", "Ân sủng"]]},
	"Archer": {"role": "Tầm xa", "color": "#e9ce74", "hp": 106.0, "atk": 22.0, "reach": 197.0, "pace": 0.90, "speed": 95.0, "skill": "Liên xạ", "paths": [["Sniper", "Sharpshooter", "Deadeye"], ["Ranger", "Beastmaster", "Wildwarden"]], "techniques": [["Xuyên giáp", "Ưng nhãn", "Độc tiễn"], ["Tên săn", "Bầy sói", "Mưa tên"]]},
	"Rogue": {"role": "Đột kích", "color": "#77c2ed", "hp": 115.0, "atk": 23.0, "reach": 37.0, "pace": 0.76, "speed": 146.0, "skill": "Ảnh kích", "paths": [["Assassin", "Shadowblade", "Nightblade"], ["Thief", "Phantom Thief", "Treasure Hunter"]], "techniques": [["Ám sát", "Ảnh vũ", "Dạ sát"], ["Đoạt thế", "Tàn ảnh", "Kho báu"]]},
}
const PROMOTION_LEVELS := [5, 12, 20]
const COMPANIONS := [
	{"name": "Lyra", "job": "Priest", "gender": "Nữ"},
	{"name": "Kael", "job": "Fighter", "gender": "Nam"},
	{"name": "Nera", "job": "Archer", "gender": "Nữ"},
	{"name": "Orin", "job": "Mage", "gender": "Nam"},
	{"name": "Sable", "job": "Rogue", "gender": "Nữ"},
	{"name": "Torren", "job": "Swordsman", "gender": "Nam"},
]

static func title(hero: Dictionary) -> String:
	var job: String = hero["job"]
	var tier: int = hero.get("tier", 1)
	return job if tier == 1 else JOBS[job]["paths"][hero["branch"]][tier - 2]

static func skill(hero: Dictionary) -> String:
	var data: Dictionary = JOBS[hero["job"]]
	var tier: int = hero.get("tier", 1)
	return data["skill"] if tier == 1 else data["techniques"][hero["branch"]][tier - 2]

static func create_hero(hero_name: String, job: String, gender: String) -> Dictionary:
	return {"name": hero_name, "job": job, "gender": gender, "level": 1, "tier": 1, "branch": -1}
