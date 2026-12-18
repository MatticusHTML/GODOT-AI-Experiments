"""Stage S: the Boss's taunt when he STUNS the player (used by the game now, so these clips ship).
Five generic lines for every driver, two frog jokes used only when the player is Dan The Frog. Short on purpose (credits were nearly gone)."""

BOSS_STUN = {
    "boss_stun": [
        "Stay down, little racer!",        # 1  generic
        "Nap time, challenger!",           # 2  generic
        "Too slow! Too weak!",             # 3  generic
        "Feel that? That's defeat.",       # 4  generic
        "Lights out, challenger!",         # 5  generic
        "Not so hoppy now, frog!",         # 6  Dan only
        "Back to your lily pad, frog!",    # 7  Dan only
    ],
}
DAN_ONLY = {"boss_stun_6", "boss_stun_7"}      # ids used only when the player's driver is Dan The Frog
STAGE_S = [("boss", BOSS_STUN)]
