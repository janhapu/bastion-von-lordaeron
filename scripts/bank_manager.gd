class_name BankManager
extends RefCounted

signal deposit_matured(payout: int, interest: int, plan_name: String)

const MIN_DEPOSIT := 50
const MIN_WAVES := 1
const MAX_WAVES := 6

var interest_bonus := 0.0
var active_deposits: Array[Dictionary] = []
var total_deposited := 0
var total_paid_out := 0
var total_interest_earned := 0


func set_interest_bonus(bonus: float) -> void:
	interest_bonus = maxf(0.0, bonus)


func reset() -> void:
	active_deposits.clear()
	total_deposited = 0
	total_paid_out = 0
	total_interest_earned = 0


# Exponential interest curve: ~8%, 22%, 45%, 86%, 156%, 276% for 1..6 waves (+difficulty bonus)
func get_rate_for_waves(waves: int) -> float:
	var w := clampi(waves, MIN_WAVES, MAX_WAVES)
	var base := 0.08 * (pow(1.72, float(w)) - 1.0) / 0.72
	return base + interest_bonus


func calculate_payout(amount: int, waves: int) -> int:
	var a := maxi(0, amount)
	return int(round(float(a) * (1.0 + get_rate_for_waves(waves))))


func format_deposit_preview(amount: int, waves: int) -> String:
	var w := clampi(waves, MIN_WAVES, MAX_WAVES)
	var payout := calculate_payout(amount, w)
	var profit := payout - amount
	var pct := int(round(get_rate_for_waves(w) * 100.0))
	return "%dg fuer %d %s anlegen -> %dg (+%dg / +%d%%)" % [
		amount, w, ("Welle" if w == 1 else "Wellen"), payout, profit, pct
	]


func get_locked_principal() -> int:
	var sum := 0
	for d in active_deposits:
		sum += int(d["amount"])
	return sum


func get_pending_payout() -> int:
	var sum := 0
	for d in active_deposits:
		sum += int(d["payout"])
	return sum


func can_deposit_custom(amount: int, waves: int, current_gold: int) -> bool:
	if amount < MIN_DEPOSIT or amount > current_gold:
		return false
	return waves >= MIN_WAVES and waves <= MAX_WAVES


func create_custom_deposit(amount: int, waves: int) -> Dictionary:
	var w := clampi(waves, MIN_WAVES, MAX_WAVES)
	var payout := calculate_payout(amount, w)
	var pct := int(round(get_rate_for_waves(w) * 100.0))
	var dep := {
		"plan_name": "Tresor (%dW, +%d%%)" % [w, pct],
		"amount": amount,
		"payout": payout,
		"interest": payout - amount,
		"waves_left": w,
		"waves_total": w,
	}
	active_deposits.append(dep)
	total_deposited += amount
	return dep


func advance_wave() -> int:
	var paid_now := 0
	for i in range(active_deposits.size() - 1, -1, -1):
		var d := active_deposits[i]
		d["waves_left"] = int(d["waves_left"]) - 1
		if int(d["waves_left"]) <= 0:
			var payout := int(d["payout"])
			var interest := int(d["interest"])
			var pname: String = d["plan_name"]
			paid_now += payout
			total_paid_out += payout
			total_interest_earned += interest
			active_deposits.remove_at(i)
			deposit_matured.emit(payout, interest, pname)
	return paid_now
