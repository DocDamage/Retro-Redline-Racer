extends RefCounted
class_name RR_Economy
## Isolated, synthetic economy scenarios. No changes to live profiles, no claim about actual AI finish rates.
static func simulate(assets: RR_Catalog,races: int = 50) -> Dictionary:
	var out:={}
	for place in [1,3,8]:
		var credits:=5000
		var event: Dictionary=RR_Career.EVENTS[0]
		var payout:=roundi(float(event.reward)*clampf(1.0-(place-1)*.18,.12,1.0))
		var affordable:Array=[]
		for id:String in assets.ids():
			var d:=assets.definition(id)
			var price:=int(d.stats.price)
			var needed:=maxi(0,ceili(float(price-credits)/float(payout)))
			if needed<=races:affordable.append({"vehicle":id,"races":needed,"price":price})
		out["finish_%d"%place]={"per_race":payout,"credits_after":credits+payout*races,"affordable":affordable}
	return out
