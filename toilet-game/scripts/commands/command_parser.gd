class_name CommandParser
extends RefCounted

const MAX_STEPS_PER_COMMAND := 20
const MAX_REPEAT_COUNT := 20
const MAX_NESTING_DEPTH := 2

const MOVE_DIRECTIONS := {
	"moveUp": Vector2i.UP,
	"moveRight": Vector2i.RIGHT,
	"moveDown": Vector2i.DOWN,
	"moveLeft": Vector2i.LEFT,
}

const BLOCKED_DIRECTIONS := {
	"up": Vector2i.UP,
	"right": Vector2i.RIGHT,
	"down": Vector2i.DOWN,
	"left": Vector2i.LEFT,
}

const KNOWN_CASE_HINTS := {
	"moveup": "moveUp",
	"moveright": "moveRight",
	"movedown": "moveDown",
	"moveleft": "moveLeft",
	"repeat": "repeat",
	"if": "if",
	"else": "else",
	"blocked": "blocked",
}

enum TokenKind {
	IDENT,
	NUMBER,
	STRING,
	LPAREN,
	RPAREN,
	LBRACE,
	RBRACE,
	SEMICOLON,
	EOF,
}

var _tokens: Array[Dictionary] = []
var _pos := 0
var _error_line := 0
var _error_msg := ""


func parse(source: String) -> ParseResult:
	_tokens.clear()
	_pos = 0
	_error_line = 0
	_error_msg = ""

	if not _tokenize(source):
		return ParseResult.failure(_error_line, _error_msg)

	var commands := _parse_block(0, false, 1)
	if not _error_msg.is_empty():
		return ParseResult.failure(_error_line, _error_msg)

	if not _is_at_end():
		var stray := _peek()
		return ParseResult.failure(int(stray["line"]), "Unexpected '%s'." % String(stray["text"]))

	return ParseResult.success(commands)


func _tokenize(source: String) -> bool:
	var length := source.length()
	var idx := 0
	var line := 1

	while idx < length:
		var ch := source[idx]
		if ch == "\n":
			line += 1
			idx += 1
		elif ch == " " or ch == "\t" or ch == "\r":
			idx += 1
		elif ch == "/" and idx + 1 < length and source[idx + 1] == "/":
			idx += 2
			while idx < length and source[idx] != "\n":
				idx += 1
		elif ch == "(":
			_tokens.append({"kind": TokenKind.LPAREN, "text": "(", "line": line})
			idx += 1
		elif ch == ")":
			_tokens.append({"kind": TokenKind.RPAREN, "text": ")", "line": line})
			idx += 1
		elif ch == "{":
			_tokens.append({"kind": TokenKind.LBRACE, "text": "{", "line": line})
			idx += 1
		elif ch == "}":
			_tokens.append({"kind": TokenKind.RBRACE, "text": "}", "line": line})
			idx += 1
		elif ch == ";":
			_tokens.append({"kind": TokenKind.SEMICOLON, "text": ";", "line": line})
			idx += 1
		elif ch == "\"":
			var start_line := line
			idx += 1
			var start_idx := idx
			while idx < length and source[idx] != "\"" and source[idx] != "\n":
				idx += 1
			if idx >= length or source[idx] != "\"":
				return _fail(start_line, "Unclosed string literal (missing closing '\"').")
			var str_val := source.substr(start_idx, idx - start_idx)
			_tokens.append({"kind": TokenKind.STRING, "text": str_val, "line": start_line})
			idx += 1
		elif ch == "-" or _is_digit(ch):
			var num_start := idx
			if ch == "-":
				idx += 1
				if idx >= length or not _is_digit(source[idx]):
					return _fail(line, "Unexpected character '-'.")
			while idx < length and _is_digit(source[idx]):
				idx += 1
			if idx < length and (_is_ident_start(source[idx]) or source[idx] == "."):
				return _fail(line, "Count must be a whole integer (1–20).")
			var num_text := source.substr(num_start, idx - num_start)
			_tokens.append({"kind": TokenKind.NUMBER, "text": num_text, "line": line})
		elif _is_ident_start(ch):
			var id_start := idx
			while idx < length and _is_ident_part(source[idx]):
				idx += 1
			var ident := source.substr(id_start, idx - id_start)
			_tokens.append({"kind": TokenKind.IDENT, "text": ident, "line": line})
		else:
			return _fail(line, "Unexpected character '%s'." % ch)

	_tokens.append({"kind": TokenKind.EOF, "text": "end of code", "line": line})
	return true


func _parse_block(depth: int, stop_at_rbrace: bool, open_line: int) -> Array[CommandNode]:
	var list: Array[CommandNode] = []
	while not _is_at_end():
		if stop_at_rbrace and _check(TokenKind.RBRACE):
			return list
		if _check(TokenKind.RBRACE):
			_fail(int(_peek()["line"]), "Unexpected '}' with no matching '{'.")
			return list
		var stmt := _parse_statement(depth)
		if not _error_msg.is_empty():
			return list
		if stmt != null:
			list.append(stmt)

	if stop_at_rbrace:
		_fail(open_line, "Unclosed '{' block starting on line %d (missing '}')." % open_line)
	return list


func _parse_statement(depth: int) -> CommandNode:
	var tok := _peek()
	var line := int(tok["line"])
	if int(tok["kind"]) != TokenKind.IDENT:
		_fail(line, "Expected a command on line %d, got '%s'." % [line, String(tok["text"])])
		return null

	var word := String(tok["text"])
	if MOVE_DIRECTIONS.has(word):
		return _parse_move(depth)
	if word == "repeat":
		return _parse_repeat(depth)
	if word == "if":
		return _parse_if(depth)
	if word == "else":
		_fail(line, "'else' must directly follow an 'if (...) { ... }' block.")
		return null
	if word == "while":
		_fail(line, "'while' is not supported; use repeat(n) { ... } instead.")
		return null

	var lower := word.to_lower()
	if KNOWN_CASE_HINTS.has(lower) and KNOWN_CASE_HINTS[lower] != word:
		_fail(line, "Unknown command '%s'. Did you mean '%s'?" % [word, KNOWN_CASE_HINTS[lower]])
	else:
		_fail(line, "Unknown command '%s'." % word)
	return null


func _parse_move(_depth: int) -> CommandNode:
	var name_tok := _advance()
	var cmd_name := String(name_tok["text"])
	var line := int(name_tok["line"])
	var direction: Vector2i = MOVE_DIRECTIONS[cmd_name]

	if not _expect(TokenKind.LPAREN, "Expected '(' after '%s'." % cmd_name):
		return null

	var step_count := 1
	if not _check(TokenKind.RPAREN):
		if not _check(TokenKind.NUMBER):
			_fail(int(_peek()["line"]), "Step count in %s(...) must be an integer from 1 to %d." % [cmd_name, MAX_STEPS_PER_COMMAND])
			return null
		var num_tok := _advance()
		step_count = String(num_tok["text"]).to_int()
		if step_count < 1 or step_count > MAX_STEPS_PER_COMMAND:
			_fail(int(num_tok["line"]), "Step count in %s(...) must be between 1 and %d." % [cmd_name, MAX_STEPS_PER_COMMAND])
			return null

	if not _expect(TokenKind.RPAREN, "Expected ')' after %s arguments." % cmd_name):
		return null
	if not _expect(TokenKind.SEMICOLON, "Missing ';' at end of %s(...)." % cmd_name, line):
		return null

	return MoveCommand.new(direction, step_count, line)


func _parse_repeat(depth: int) -> CommandNode:
	var kw_tok := _advance()
	var line := int(kw_tok["line"])
	if depth + 1 > MAX_NESTING_DEPTH:
		_fail(line, "Blocks can be nested at most %d levels deep." % MAX_NESTING_DEPTH)
		return null

	if not _expect(TokenKind.LPAREN, "Expected '(' after 'repeat'."):
		return null
	if not _check(TokenKind.NUMBER):
		_fail(int(_peek()["line"]), "Repeat count must be an integer from 1 to %d." % MAX_REPEAT_COUNT)
		return null
	var num_tok := _advance()
	var count := String(num_tok["text"]).to_int()
	if count < 1 or count > MAX_REPEAT_COUNT:
		_fail(int(num_tok["line"]), "Repeat count must be between 1 and %d." % MAX_REPEAT_COUNT)
		return null
	if not _expect(TokenKind.RPAREN, "Expected ')' after repeat count."):
		return null

	var brace_line := int(_peek()["line"])
	if not _expect(TokenKind.LBRACE, "Expected '{' to open repeat block."):
		return null
	var body := _parse_block(depth + 1, true, brace_line)
	if not _error_msg.is_empty():
		return null
	_expect(TokenKind.RBRACE, "Expected '}' to close repeat block.")
	return RepeatCommand.new(count, body, line)


func _parse_if(depth: int) -> CommandNode:
	var kw_tok := _advance()
	var line := int(kw_tok["line"])
	if depth + 1 > MAX_NESTING_DEPTH:
		_fail(line, "Blocks can be nested at most %d levels deep." % MAX_NESTING_DEPTH)
		return null

	if not _expect(TokenKind.LPAREN, "Expected '(' after 'if'."):
		return null
	if not _check(TokenKind.IDENT) or String(_peek()["text"]) != "blocked":
		_fail(int(_peek()["line"]), "Condition inside 'if (...)' must be blocked(\"up\"|\"right\"|\"down\"|\"left\").")
		return null
	_advance()

	if not _expect(TokenKind.LPAREN, "Expected '(' after 'blocked'."):
		return null
	if not _check(TokenKind.STRING):
		_fail(int(_peek()["line"]), "blocked(...) requires a quoted direction: \"up\", \"right\", \"down\", or \"left\".")
		return null
	var dir_tok := _advance()
	var dir_name := String(dir_tok["text"])
	if not BLOCKED_DIRECTIONS.has(dir_name):
		_fail(int(dir_tok["line"]), "Invalid direction \"%s\" in blocked(...). Use \"up\", \"right\", \"down\", or \"left\"." % dir_name)
		return null
	var cond_dir: Vector2i = BLOCKED_DIRECTIONS[dir_name]

	if not _expect(TokenKind.RPAREN, "Expected ')' after blocked(\"%s\")." % dir_name):
		return null
	if not _expect(TokenKind.RPAREN, "Expected ')' to close if condition."):
		return null

	var then_open_line := int(_peek()["line"])
	if not _expect(TokenKind.LBRACE, "Expected '{' to open 'if' block."):
		return null
	var then_body := _parse_block(depth + 1, true, then_open_line)
	if not _error_msg.is_empty():
		return null
	_expect(TokenKind.RBRACE, "Expected '}' to close 'if' block.")

	var else_body: Array[CommandNode] = []
	if _check(TokenKind.IDENT) and String(_peek()["text"]) == "else":
		_advance()
		var else_open_line := int(_peek()["line"])
		if not _expect(TokenKind.LBRACE, "Expected '{' after 'else'."):
			return null
		else_body = _parse_block(depth + 1, true, else_open_line)
		if not _error_msg.is_empty():
			return null
		_expect(TokenKind.RBRACE, "Expected '}' to close 'else' block.")

	return IfBlockedCommand.new(cond_dir, then_body, else_body, line)


func _peek() -> Dictionary:
	return _tokens[_pos]


func _advance() -> Dictionary:
	var tok := _tokens[_pos]
	if int(tok["kind"]) != TokenKind.EOF:
		_pos += 1
	return tok


func _check(kind: TokenKind) -> bool:
	return int(_peek()["kind"]) == kind


func _is_at_end() -> bool:
	return int(_peek()["kind"]) == TokenKind.EOF


func _expect(kind: TokenKind, message: String, fallback_line := -1) -> bool:
	if _check(kind):
		_advance()
		return true
	var report_line := fallback_line if fallback_line > 0 else int(_peek()["line"])
	return _fail(report_line, message)


func _fail(line: int, message: String) -> bool:
	if _error_msg.is_empty():
		_error_line = maxi(1, line)
		_error_msg = message
	return false


static func _is_digit(ch: String) -> bool:
	var code := ch.unicode_at(0)
	return code >= 48 and code <= 57


static func _is_ident_start(ch: String) -> bool:
	var code := ch.unicode_at(0)
	return (code >= 65 and code <= 90) or (code >= 97 and code <= 122) or code == 95


static func _is_ident_part(ch: String) -> bool:
	return _is_ident_start(ch) or _is_digit(ch)
