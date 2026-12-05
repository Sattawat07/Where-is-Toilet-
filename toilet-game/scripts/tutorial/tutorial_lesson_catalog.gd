class_name TutorialLessonCatalog
extends RefCounted


static func create_lessons() -> Array[TutorialLesson]:
	var lessons: Array[Dictionary] = [
		{
			"title": "1. Basic Movement (move)",
			"goal": "Type a move command on the right and click the green Run button to walk 4 tiles right to the toilet!",
			"syntax": "[color=#2a6f68]moveRight[/color]();\n[color=#9a8b7a]// Tip: pass a number for multiple steps:[/color]\n[color=#2a6f68]moveRight[/color]([color=#b85d19]4[/color]);",
			"tip": "Available directions: moveUp(), moveDown(), moveLeft(), moveRight(). Don't forget the semicolon ; at the end!",
			"hint_code": "// Walk 4 tiles right to the toilet\nmoveRight(4);",
			"required_features": 0,
			"remind_text": "",
			"praise_text": "Great job! You reached the toilet. Click Next Lesson to learn repeat loops!",
			"grid": [
				"#,#,#,#,#",
				"S,.,.,.,T",
				"#,#,#,#,#",
			],
		},
		{
			"title": "2. Repeat Loops (repeat)",
			"goal": "Climb the 3-step staircase to the toilet using a repeat(3) { ... } loop instead of repeating yourself!",
			"syntax": "[color=#b0413e]repeat[/color]([color=#b85d19]3[/color]) {\n    [color=#2a6f68]moveRight[/color]();\n    [color=#2a6f68]moveUp[/color]();\n}",
			"tip": "Everything inside { ... } runs 3 times in order: Right -> Up -> Right -> Up -> Right -> Up!",
			"hint_code": "// Climb all 3 stairs with a loop\nrepeat(3) {\n    moveRight();\n    moveUp();\n}",
			"required_features": CommandAction.FEATURE_REPEAT,
			"remind_text": "You reached the toilet, nice! Now solve it using repeat(3) { ... } to pass Lesson 2.",
			"praise_text": "Awesome! Loops keep your code short and clean. One final lesson left!",
			"grid": [
				"#,#,#,T,#",
				"#,#,.,.,#",
				"#,.,.,#,#",
				"S,.,#,#,#",
				"#,#,#,#,#",
			],
		},
		{
			"title": "3. Obstacle Check (if / else)",
			"goal": "Cones block the path! Combine repeat(6) with if (blocked(\"right\")) to dodge upward whenever blocked.",
			"syntax": "[color=#b0413e]repeat[/color]([color=#b85d19]6[/color]) {\n    [color=#b0413e]if[/color] ([color=#2a6f68]blocked[/color]([color=#4c7c34]\"right\"[/color])) {\n        [color=#2a6f68]moveUp[/color]();\n    } [color=#b0413e]else[/color] {\n        [color=#2a6f68]moveRight[/color]();\n    }\n}",
			"tip": "blocked(\"right\") checks the tile to your right before moving — so you never waste stamina bumping obstacles!",
			"hint_code": "// Smart auto-dodge in 6 steps!\nrepeat(6) {\n    if (blocked(\"right\")) {\n        moveUp();\n    } else {\n        moveRight();\n    }\n}",
			"required_features": CommandAction.FEATURE_REPEAT | CommandAction.FEATURE_IF,
			"remind_text": "You made it! Now put if (blocked(\"right\")) inside repeat(6) to pass Lesson 3.",
			"praise_text": "Brilliant! You mastered all 3 core commands!",
			"grid": [
				"#,#,#,.,T",
				"#,.,.,.,#",
				"S,.,#,#,#",
				"#,#,#,#,#",
			],
		},
	]
	var result: Array[TutorialLesson] = []
	for config in lessons:
		result.append(TutorialLesson.new(config))
	return result
