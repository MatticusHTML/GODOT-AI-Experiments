## The dramatic sentence shown on the game over screen after a checkmate.
class_name VictoryLine


## winner is ChessRules.BLACK or ChessRules.WHITE.
## moves is how many moves were played in the whole game, both players added together.
static func for_checkmate(winner: int, moves: int) -> String:
	# TODO(human): Write your own victory lines here!
	# This is the only place that decides what the game says when somebody wins.
	if winner == ChessRules.BLACK:
		return "The torches die. Darkness claims the hall."
	return "Dawn breaks over the board. The light endures."
