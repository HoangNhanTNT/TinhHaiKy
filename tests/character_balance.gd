extends SceneTree

const Catalog=preload("res://game/guild/catalog.gd")
const Battle=preload("res://game/battle.gd")

func _initialize() -> void:
	call_deferred("benchmark")

func benchmark() -> void:
	var arena:=Battle.new()
	root.add_child(arena)
	arena.set_process(false)
	var fights:Array=[]
	for hero in Catalog.all().values():
		var player:={"character_id":"player","name":"Kiếm sĩ thử","job":"Swordsman","gender":"Nam","tier":1,"branch":-1,"level":5}
		var recruit:={"character_id":hero.id,"guild_id":hero.id,"name":hero.name,"job":hero.job,"gender":hero.gender,"tier":hero.job_tier,"branch":hero.job_branch,"quality":hero.rank,"evolution":Catalog.initial(hero.rank),"level":5}
		for stage in [1,5,15]:
			arena.begin([player,recruit],stage,false)
			for i in 1501:
				if not arena.active: break
				arena._process(.05)
			var living:int=arena.allies.filter(func(a): return a.hp>0).size()
			var victory:bool=arena.enemies.all(func(e): return e.hp<=0)
			fights.append({"id":hero.id,"rank":hero.rank,"stage":stage,"victory":victory,"seconds":snappedf(arena.clock,.05),"survivors":living})
	var report={"level":5,"formation":"Swordsman + candidate","auto":true,"step_seconds":.05,"fights":fights}
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report-path="):
			var file:=FileAccess.open(arg.trim_prefix("--report-path="),FileAccess.WRITE)
			if not file: quit(1); return
			file.store_string(JSON.stringify(report,"  ")+"\n")
			file.close()
	for stage in [1,5,15]:
		var won:=fights.filter(func(f): return f.stage==stage and f.victory)
		print("STAGE ",stage," WINS ",won.size()," / ",Catalog.all().size())
	arena.free()
	quit()
