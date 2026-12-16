extends RefCounted

const Hero = preload("res://hero_data.gd")
static var heroes: Array[Hero] = []

static func load_all() -> Array[Hero]:
	if heroes.is_empty():
		var files := ResourceLoader.list_directory("res://heroes")
		files.sort()
		var ids := {}
		for file in files:
			var path := "res://heroes/" + file
			if file.ends_with("/"):
				path += "hero.tres"
				if not ResourceLoader.exists(path):
					push_error("英雄目录缺少配置：" + path)
					continue
			elif not file.ends_with(".tres"):
				continue
			var hero := load(path) as Hero
			if not hero or not hero.valid() or ids.has(hero.id):
				push_error("英雄配置无效或 ID 重复：" + file)
				continue
			ids[hero.id] = true
			heroes.append(hero)
		if heroes.is_empty():
			push_error("没有可用的英雄配置")
	return heroes
