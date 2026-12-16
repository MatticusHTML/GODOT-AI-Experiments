## Pure chess logic. No graphics or sound in here, so it can be tested on its own.
##
## Squares are numbered 0..63: index = rank * 8 + file.
## a1 = 0, h1 = 7, a8 = 56, h8 = 63.
## A piece is a number: its type (1..6), plus 8 if it belongs to Black.
class_name ChessRules
extends RefCounted

enum { EMPTY = 0, PAWN = 1, KNIGHT = 2, BISHOP = 3, ROOK = 4, QUEEN = 5, KING = 6 }
enum { WHITE = 0, BLACK = 8 }

enum { PLAYING, CHECKMATE, STALEMATE, DRAW_FIFTY, DRAW_REPETITION, DRAW_MATERIAL }

## Black moves first in this game. That is the "b" in the line below.
const START_FEN := "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR b KQkq - 0 1"

const CASTLE_WK := 1
const CASTLE_WQ := 2
const CASTLE_BK := 4
const CASTLE_BQ := 8

const KNIGHT_STEPS := [[1, 2], [2, 1], [2, -1], [1, -2], [-1, -2], [-2, -1], [-2, 1], [-1, 2]]
const KING_STEPS := [[1, 0], [1, 1], [0, 1], [-1, 1], [-1, 0], [-1, -1], [0, -1], [1, -1]]
const ROOK_DIRS := [[1, 0], [-1, 0], [0, 1], [0, -1]]
const BISHOP_DIRS := [[1, 1], [1, -1], [-1, 1], [-1, -1]]

var board := PackedInt32Array()
var turn: int = BLACK
var castling: int = 0
var ep_square: int = -1
var halfmove: int = 0
var positions := {}


func _init(fen: String = START_FEN) -> void:
	load_fen(fen)


static func type_of(piece: int) -> int:
	return piece & 7


static func color_of(piece: int) -> int:
	return piece & 8


func load_fen(fen: String) -> void:
	board.resize(64)
	board.fill(EMPTY)
	var parts := fen.split(" ")
	var letters := {"p": PAWN, "n": KNIGHT, "b": BISHOP, "r": ROOK, "q": QUEEN, "k": KING}
	var rank := 7
	var file := 0
	for c in parts[0]:
		if c == "/":
			rank -= 1
			file = 0
		elif c.is_valid_int():
			file += c.to_int()
		else:
			var col := BLACK if c == c.to_lower() else WHITE
			board[rank * 8 + file] = letters[c.to_lower()] + col
			file += 1
	turn = BLACK if parts[1] == "b" else WHITE
	castling = 0
	if "K" in parts[2]: castling |= CASTLE_WK
	if "Q" in parts[2]: castling |= CASTLE_WQ
	if "k" in parts[2]: castling |= CASTLE_BK
	if "q" in parts[2]: castling |= CASTLE_BQ
	ep_square = -1
	if parts[3] != "-":
		ep_square = (parts[3].unicode_at(1) - 49) * 8 + parts[3].unicode_at(0) - 97
	halfmove = parts[4].to_int() if parts.size() > 4 else 0
	positions = {_position_key(): 1}


func _position_key() -> String:
	return "%s|%d|%d|%d" % [str(board), turn, castling, ep_square]


func king_square(color: int) -> int:
	return board.find(KING + color)


## Is this square attacked by any piece of the given color?
func is_attacked(sq: int, by: int) -> bool:
	var f := sq & 7
	var r := sq >> 3
	var pawn_rank := r - 1 if by == WHITE else r + 1
	if pawn_rank >= 0 and pawn_rank < 8:
		for df in [-1, 1]:
			var pf: int = f + df
			if pf >= 0 and pf < 8 and board[pawn_rank * 8 + pf] == PAWN + by:
				return true
	for s in KNIGHT_STEPS:
		var nf: int = f + s[0]
		var nr: int = r + s[1]
		if nf >= 0 and nf < 8 and nr >= 0 and nr < 8 and board[nr * 8 + nf] == KNIGHT + by:
			return true
	for s in KING_STEPS:
		var kf: int = f + s[0]
		var kr: int = r + s[1]
		if kf >= 0 and kf < 8 and kr >= 0 and kr < 8 and board[kr * 8 + kf] == KING + by:
			return true
	if _ray_hits(f, r, ROOK_DIRS, ROOK + by, QUEEN + by):
		return true
	return _ray_hits(f, r, BISHOP_DIRS, BISHOP + by, QUEEN + by)


func _ray_hits(f: int, r: int, dirs: Array, a: int, b: int) -> bool:
	for d in dirs:
		var x: int = f + d[0]
		var y: int = r + d[1]
		while x >= 0 and x < 8 and y >= 0 and y < 8:
			var p := board[y * 8 + x]
			if p != EMPTY:
				if p == a or p == b:
					return true
				break
			x += d[0]
			y += d[1]
	return false


func in_check(color: int) -> bool:
	return is_attacked(king_square(color), color ^ 8)


## A move is a Dictionary:
##   from, to   squares
##   promo      piece type a pawn turns into, or 0
##   capture    square of the piece being taken, or -1 (differs from "to" for en passant)
##   rook_from, rook_to   only used when castling, otherwise -1
static func _move(from: int, to: int, capture: int = -1, promo: int = 0, rook_from: int = -1, rook_to: int = -1) -> Dictionary:
	return {"from": from, "to": to, "capture": capture, "promo": promo, "rook_from": rook_from, "rook_to": rook_to}


## Moves that follow how pieces move, but might still leave your own king in check.
func _pseudo_moves(color: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for sq in 64:
		var p := board[sq]
		if p == EMPTY or color_of(p) != color:
			continue
		match type_of(p):
			PAWN: _pawn_moves(sq, color, out)
			KNIGHT: _step_moves(sq, color, KNIGHT_STEPS, out)
			BISHOP: _slide_moves(sq, color, BISHOP_DIRS, out)
			ROOK: _slide_moves(sq, color, ROOK_DIRS, out)
			QUEEN:
				_slide_moves(sq, color, ROOK_DIRS, out)
				_slide_moves(sq, color, BISHOP_DIRS, out)
			KING:
				_step_moves(sq, color, KING_STEPS, out)
				_castle_moves(sq, color, out)
	return out


func _pawn_moves(sq: int, color: int, out: Array[Dictionary]) -> void:
	var f := sq & 7
	var r := sq >> 3
	var dir := 1 if color == WHITE else -1
	var start_rank := 1 if color == WHITE else 6
	var last_rank := 7 if color == WHITE else 0
	var nr := r + dir
	var targets: Array = []
	if board[nr * 8 + f] == EMPTY:
		targets.append([nr * 8 + f, -1])
		if r == start_rank and board[(r + 2 * dir) * 8 + f] == EMPTY:
			targets.append([(r + 2 * dir) * 8 + f, -1])
	for df in [-1, 1]:
		var x: int = f + df
		if x < 0 or x > 7:
			continue
		var to := nr * 8 + x
		if board[to] != EMPTY and color_of(board[to]) != color:
			targets.append([to, to])
		elif to == ep_square:
			targets.append([to, r * 8 + x])
	for t in targets:
		if nr == last_rank:
			for promo in [QUEEN, ROOK, BISHOP, KNIGHT]:
				out.append(_move(sq, t[0], t[1], promo))
		else:
			out.append(_move(sq, t[0], t[1]))


func _step_moves(sq: int, color: int, steps: Array, out: Array[Dictionary]) -> void:
	for s in steps:
		var x: int = (sq & 7) + s[0]
		var y: int = (sq >> 3) + s[1]
		if x < 0 or x > 7 or y < 0 or y > 7:
			continue
		var to := y * 8 + x
		if board[to] == EMPTY:
			out.append(_move(sq, to))
		elif color_of(board[to]) != color:
			out.append(_move(sq, to, to))


func _slide_moves(sq: int, color: int, dirs: Array, out: Array[Dictionary]) -> void:
	for d in dirs:
		var x: int = (sq & 7) + d[0]
		var y: int = (sq >> 3) + d[1]
		while x >= 0 and x < 8 and y >= 0 and y < 8:
			var to := y * 8 + x
			if board[to] == EMPTY:
				out.append(_move(sq, to))
			else:
				if color_of(board[to]) != color:
					out.append(_move(sq, to, to))
				break
			x += d[0]
			y += d[1]


func _castle_moves(sq: int, color: int, out: Array[Dictionary]) -> void:
	var home := 4 if color == WHITE else 60
	if sq != home or in_check(color):
		return
	var enemy := color ^ 8
	var k_bit := CASTLE_WK if color == WHITE else CASTLE_BK
	var q_bit := CASTLE_WQ if color == WHITE else CASTLE_BQ
	if castling & k_bit and board[home + 3] == ROOK + color \
			and board[home + 1] == EMPTY and board[home + 2] == EMPTY \
			and not is_attacked(home + 1, enemy) and not is_attacked(home + 2, enemy):
		out.append(_move(sq, home + 2, -1, 0, home + 3, home + 1))
	if castling & q_bit and board[home - 4] == ROOK + color \
			and board[home - 1] == EMPTY and board[home - 2] == EMPTY and board[home - 3] == EMPTY \
			and not is_attacked(home - 1, enemy) and not is_attacked(home - 2, enemy):
		out.append(_move(sq, home - 2, -1, 0, home - 4, home - 1))


## Every move the side to play is actually allowed to make.
func legal_moves() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var color := turn
	for m in _pseudo_moves(color):
		var saved := board.duplicate()
		_apply_to_board(m)
		if not in_check(color):
			out.append(m)
		board = saved
	return out


func moves_from(sq: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m in legal_moves():
		if m.from == sq:
			out.append(m)
	return out


func _apply_to_board(m: Dictionary) -> void:
	var p := board[m.from]
	if m.capture >= 0:
		board[m.capture] = EMPTY
	board[m.from] = EMPTY
	board[m.to] = p if m.promo == 0 else m.promo + color_of(p)
	if m.rook_from >= 0:
		board[m.rook_to] = board[m.rook_from]
		board[m.rook_from] = EMPTY


## Plays a move for real: updates the board, whose turn it is, castling rights and counters.
func make_move(m: Dictionary) -> void:
	var p := board[m.from]
	var was_pawn := type_of(p) == PAWN
	_apply_to_board(m)
	for corner in [[0, CASTLE_WQ], [7, CASTLE_WK], [56, CASTLE_BQ], [63, CASTLE_BK], [4, CASTLE_WK | CASTLE_WQ], [60, CASTLE_BK | CASTLE_BQ]]:
		if m.from == corner[0] or m.to == corner[0]:
			castling &= ~corner[1]
	ep_square = -1
	if was_pawn and absi(m.to - m.from) == 16:
		# Only remember en passant if an enemy pawn could really use it,
		# otherwise identical positions would not count as repeats.
		for df in [-1, 1]:
			var x: int = (m.to & 7) + df
			if x >= 0 and x < 8 and board[(m.to >> 3) * 8 + x] == PAWN + (turn ^ 8):
				ep_square = (m.from + m.to) / 2
	halfmove = 0 if was_pawn or m.capture >= 0 else halfmove + 1
	turn ^= 8
	var key := _position_key()
	positions[key] = positions.get(key, 0) + 1


func status() -> int:
	if legal_moves().is_empty():
		return CHECKMATE if in_check(turn) else STALEMATE
	if halfmove >= 100:
		return DRAW_FIFTY
	if positions.get(_position_key(), 0) >= 3:
		return DRAW_REPETITION
	if _insufficient_material():
		return DRAW_MATERIAL
	return PLAYING


func _insufficient_material() -> bool:
	var minors := 0
	for p in board:
		match type_of(p):
			PAWN, ROOK, QUEEN: return false
			KNIGHT, BISHOP: minors += 1
	return minors <= 1


func copy() -> ChessRules:
	var c := ChessRules.new()
	c.board = board.duplicate()
	c.turn = turn
	c.castling = castling
	c.ep_square = ep_square
	c.halfmove = halfmove
	c.positions = positions.duplicate()
	return c
