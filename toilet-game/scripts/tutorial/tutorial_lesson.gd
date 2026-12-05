class_name TutorialLesson
extends RefCounted

var title: String
var goal: String
var syntax: String
var tip: String
var hint_code: String
var remind_text: String
var praise_text: String
var required_features: int
var grid_lines: Array[String] = []


func _init(config: Dictionary) -> void:
	title = String(config["title"])
	goal = String(config["goal"])
	syntax = String(config["syntax"])
	tip = String(config["tip"])
	hint_code = String(config["hint_code"])
	remind_text = String(config["remind_text"])
	praise_text = String(config["praise_text"])
	required_features = int(config["required_features"])
	for line in config["grid"] as Array:
		grid_lines.append(String(line))
