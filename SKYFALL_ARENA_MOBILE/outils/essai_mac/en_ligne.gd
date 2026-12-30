extends SceneTree
# Essai automatique du jeu en ligne, lancé par .github/workflows/essai_mac.yml.
const Save := preload("res://scripts/save.gd")
const Net := preload("res://scripts/reseau.gd")
var N=OS.get_environment("NOM")
func _initialize(): go()
func say(a): print("[",N,"] ",a)
func go():
    Save.load_data(); Save.data["nom"]=N; Save.data["mode"]=int(OS.get_environment("MODE")); Save.data["quality"]=1
    var role=OS.get_environment("ROLE"); var F="/tmp/code_salon.txt"
    change_scene_to_file("res://scenes/Main.tscn"); await process_frame; await process_frame
    if role=="rejoindre":
        while not FileAccess.file_exists(F): await create_timer(0.2).timeout
    var net=Net.open(self,role,FileAccess.get_file_as_string(F) if role=="rejoindre" else "")
    if role=="creer": FileAccess.open(F,FileAccess.WRITE).store_string(net.code)
    var want=int(OS.get_environment("JOUEURS")); var t=0.0
    while Net.current and Net.current.state!="partie" and t<40:
        await create_timer(0.1).timeout; t+=0.1
        if Net.current and Net.current.hosting and Net.current.players.size()>=want: await create_timer(0.5).timeout; Net.current.start()
    if not Net.current: say("ECHEC "+Net.last_error); quit(); return
    say("départ après %.1f s, hôte=%s joueurs=%s"%[t,Net.current.hosting,Net.current.players.map(func(p): return p.nom)])
    while not (current_scene and current_scene.has_method("tell")): await process_frame
    var g=current_scene; t=0.0; var next=0.0; var dur=float(OS.get_environment("DUREE")); var shots=0; var jumped=false; var err=0.0; var n=0
    while t<dur and Net.current and is_instance_valid(g) and not g.finished:
        await physics_frame; t+=1/60.0
        var p=g.player
        if g.waiting: continue
        if p.alive and p.state=="baleine" and g.whale.travelled>150+20*int(p.owner_id): p._jump=true
        if p.alive and p.state=="sol" and g.pause<=0:
            var best=null; var bd=60.0
            for f in g.fighters: if f.alive and f.team!=p.team and f.state=="sol":
                var d=f.global_position.distance_to(p.global_position); if d<bd and p.can_see(f): bd=d; best=f
            if best: 
                p.yaw=atan2(-(best.global_position-p.global_position).x,-(best.global_position-p.global_position).z)
                p.trigger(best.chest()); shots+=1
            g.pick_up(p)
            if not g.royale and int(t*60)%240==0:
                for f in g.fighters: if f.alive and f.team!=p.team: p.global_position=g._free_spot(Vector2(f.global_position.x+9,f.global_position.z+4))+Vector3(0,0.4,0); break
            if int(t*60)%420==0: p.build(["pont","rempart","pilier"][int(t/3)%3])
            for c in g.chests.size(): if not g.chests[c].open and g.chests[c].pos.distance_to(p.global_position)<2.4: g.open_chest(c,p)
            if t>20 and int(t*60)%120==0:
                for c in g.chests: if not c.open and randf()<0.05: p.global_position=c.pos+Vector3(0,0.3,1.2).rotated(Vector3.UP,0.0); break
        if t>=next:
            next+=10
            say("t=%d vivants=%d zone=%d/%.0f butin=%d coffres=%d murs=%d score=%s moi=%s vie=%.0f+%.0f obj=%s | positions %s"%[t,g.alive_count(),g.phase,g.zone_radius,g.loots.size(),g.chests.filter(func(c): return c.open).size(),g.pieces.size(),g.score,p.global_position.snapped(Vector3.ONE),p.health,p.shield,p.item().id,g.fighters.slice(0,4).map(func(f): return [int(f.global_position.x),int(f.global_position.y),int(f.global_position.z),f.state,int(f.health)])])
    if not Net.current: say("FIN liaison perdue: "+Net.last_error)
    elif is_instance_valid(g): say("FIN t=%d fini=%s vivants=%d élims=%s score=%s qui=%s"%[t,g.finished,g.alive_count(),g.fighters.map(func(f): return f.kills),g.score,g.fighters.filter(func(f): return f.alive).map(func(f): return f.display_name)])
    await create_timer(1.5).timeout; quit()
