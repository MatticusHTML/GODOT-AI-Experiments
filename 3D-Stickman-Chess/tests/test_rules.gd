## Checks the chess rules without opening the game.
## Run:  Godot_v4.8-stable_win64_console.exe --headless --path 3D-Stickman-Chess -s tests/test_rules.gd
##
## "Perft" counts every possible sequence of moves to a given depth and compares
## against numbers the chess programming community has already verified.
extends SceneTree

var failures := 0


func perft(rules: ChessRules, depth: int) -> int:
	var moves := rules.legal_moves()
	if depth == 1:
		return moves.size()
	var total := 0
	for m in moves:
		var next := rules.copy()
		next.make_move(m)
		total += perft(next, depth - 1)
	return total


func check(label: String, got, want) -> void:
	var ok: bool = got == want
	if not ok:
		failures += 1
	print("%s  %s  (got %s, want %s)" % ["PASS" if ok else "FAIL", label, got, want])


func play(rules: ChessRules, moves: Array) -> void:
	for text: String in moves:
		var from := (text.unicode_at(1) - 49) * 8 + text.unicode_at(0) - 97
		var to := (text.unicode_at(3) - 49) * 8 + text.unicode_at(2) - 97
		for m in rules.moves_from(from):
			if m.to == to:
				rules.make_move(m)
				break


func _init() -> void:
	var start := ChessRules.new()
	check("black moves first", start.turn, ChessRules.BLACK)
	check("opening moves", perft(start, 1), 20)
	check("opening depth 3", perft(start, 3), 8902)
	var kiwipete := ChessRules.new("r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1")
	check("castling, pins, en passant (depth 2)", perft(kiwipete, 2), 2039)
	var endgame := ChessRules.new("8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1")
	check("tricky endgame (depth 3)", perft(endgame, 3), 2812)
	var promos := ChessRules.new("rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8")
	check("promotions (depth 2)", perft(promos, 2), 1486)

	var mate := ChessRules.new()
	play(mate, ["f7f6", "e2e4", "g7g5", "d1h5"])
	check("fool's mate, black first", mate.status(), ChessRules.CHECKMATE)
	var mate2 := ChessRules.new("rnb1kbnr/pppp1ppp/8/4p3/6Pq/5P2/PPPPP2P/RNBQKBNR w KQkq - 1 3")
	check("checkmate is detected", mate2.status(), ChessRules.CHECKMATE)
	check("stalemate is detected", ChessRules.new("7k/5Q2/6K1/8/8/8/8/8 b - - 0 1").status(), ChessRules.STALEMATE)
	check("bare kings is a draw", ChessRules.new("7k/8/6K1/8/8/8/8/8 b - - 0 1").status(), ChessRules.DRAW_MATERIAL)
	check("fifty move rule", ChessRules.new("7k/8/6K1/8/8/8/8/R7 b - - 100 80").status(), ChessRules.DRAW_FIFTY)
	var rep := ChessRules.new()
	play(rep, ["g8f6", "g1f3", "f6g8", "f3g1", "g8f6", "g1f3", "f6g8", "f3g1"])
	check("threefold repetition", rep.status(), ChessRules.DRAW_REPETITION)

	print("\n%d failure(s)" % failures)
	quit(1 if failures else 0)
