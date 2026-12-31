class_name Marujo
extends RefCounted
## O que um jogador faria a bordo, para os robôs de teste: deixa o leme com o companheiro, atira, reanima e desce no porto.


static func act(b: Boat) -> void:
	var me := Game.player
	if me._off or me._hop > 0.0 or not me.active():
		return
	var others := b.crew().filter(func(s: Soldier) -> bool: return s is Operative and s != me and s.active() and s._hop <= 0.0)
	if me.seat > 0 and b.crew().any(func(s: Soldier) -> bool: return s is Operative and s != me and s.downed and not s.dead):
		Input.action_press("interact")
		return
	Input.action_release("interact")
	var head: Vector2 = Rio.ports[Boat.harbor()].head
	if b.docked() and Vector2(b.global_position.x, b.global_position.z).distance_to(head) < 7.0:
		b.leave(me)
		return
	if me.seat == 0:
		if others and b.crew().size() >= b._expected():
			Game.switch_to(b.seats[1] if b.seats[1] in others else others[0])
		return
	var foe: Enemy = null
	for e in Game.enemies:
		if not e.dead and e.global_position.distance_to(me.global_position) < 80.0 and (foe == null or e.global_position.distance_to(me.global_position) < foe.global_position.distance_to(me.global_position)):
			foe = e
	if foe == null:
		return
	if b.role(me.seat) == "arma":
		if b.heat < 0.8:
			b.fire(me, foe.chest())
	else:
		b.want_aim(me.seat, foe.chest())
		if b.loose(me.seat) and b.facing(me.seat, foe.chest()) and me.can_fire():
			me._shoot(foe.chest(), 1.5)
		elif me.ammo == 0:
			me.start_reload()
