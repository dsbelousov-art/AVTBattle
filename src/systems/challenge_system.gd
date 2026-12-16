class_name ChallengeSystem
extends RefCounted

func resolve(fee: int, multiplier: int, base_reward: int, victory: bool) -> int:
	if not victory:
		return 0
	if fee == 0:
		return floori(float(base_reward) * float(BalanceData.get_data()["run"]["free_reward_multiplier"]))
	return fee + base_reward * multiplier

func multiplier_for_fee(fee: int) -> int:
	if fee == 0:
		return 1
	for challenge in BalanceData.get_data()["challenges"]:
		if int(challenge["fee"]) == fee:
			return int(challenge["multiplier"])
	return 1
