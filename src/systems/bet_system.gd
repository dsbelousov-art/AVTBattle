class_name BetSystem
extends RefCounted

func resolve(stake: int, multiplier: int, base_reward: int, victory: bool) -> int:
	if not victory:
		return 0
	if stake == 0:
		return floori(float(base_reward) * float(BalanceData.get_data()["run"]["free_reward_multiplier"]))
	return stake + base_reward * multiplier

func multiplier_for_stake(stake: int) -> int:
	if stake == 0:
		return 1
	for bet in BalanceData.get_data()["bets"]:
		if int(bet["stake"]) == stake:
			return int(bet["multiplier"])
	return 1
