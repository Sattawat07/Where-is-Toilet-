class_name ParseResult
extends RefCounted

var _ok := true
var _commands: Array[CommandNode] = []
var _error_line := 0
var _error_message := ""

var ok: bool:
	get:
		return _ok

var commands: Array[CommandNode]:
	get:
		return _commands

var error_line: int:
	get:
		return _error_line

var error_message: String:
	get:
		return _error_message


static func success(p_commands: Array[CommandNode]) -> ParseResult:
	var res := ParseResult.new()
	res._ok = true
	res._commands = p_commands
	return res


static func failure(p_line: int, p_message: String) -> ParseResult:
	var res := ParseResult.new()
	res._ok = false
	res._error_line = maxi(1, p_line)
	res._error_message = p_message
	return res
