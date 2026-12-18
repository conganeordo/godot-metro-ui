extends RefCounted
## Pure perspective choreography. No reference to scene nodes, timers or shaders.
const Timing=preload("res://addons/metro/metro_timing.gd")

static func frame_count(feather:bool)->float:
	return Timing.OUT+Timing.IN+(Timing.FEATHER_STEP*6. if feather else 0.)

static func classic_clock(p:float,back:bool,feather:bool)->Dictionary:
	var n:float=(1.-p if back else p)*frame_count(feather)
	var turn_at:=Timing.OUT+(Timing.FEATHER_STEP*3. if feather else 0.)
	return {"frame":n,"turn_at":turn_at,"incoming":n>=turn_at}

static func classic_bands(cutoff:float,candidates:Array[float],feather:bool)->Array[float]:
	var split:Array[float]=[0.]
	if feather:
		for pt in candidates:
			if pt>8. and pt<cutoff-3.:split.append(pt)
		split.sort()
		while split.size()>4:split.pop_back()
		while split.size()<4:
			var gap:=maxf(0.,cutoff-split[-1])
			split.append(split[-1]+gap*.33)
	split.append(cutoff)
	return split

static func classic_sample(clock:Dictionary,split:Array[float],back:bool,feather:bool)->Dictionary:
	var angle:=Vector4.ZERO
	var lo:=Vector4.ZERO
	var hi:=Vector4.ZERO
	var show:=Vector4.ZERO
	var entering:bool=clock.incoming
	var track:=Timing.phase(entering,back)
	for i in split.size()-1:
		var step:=2.*i if feather else 0.
		var phase_start:float=clock.turn_at if entering else 0.
		var local:float=clock.frame-phase_start-step
		var phase:=clampf(local,0.,track.z)
		angle[i]=Timing.at(track,phase,entering)
		lo[i]=split[i]
		hi[i]=split[i+1]
		show[i]=float(local>=0. if entering else local<track.z)
	return {"angles":angle,"tops":lo,"ends":hi,"shown":show}

static func phone_clock(p:float,back:bool)->Dictionary:
	var t:=1.-p if back else p
	var split:=.43 if back else .40
	var use_phone:=t>=split if back else t<split
	var angle:float
	if use_phone:angle=46.*(1.-smoothstep(split,1.,t)) if back else 45.*smoothstep(.125,split,t)
	else:angle=-64.*smoothstep(0.,split,t) if back else -68.*(1.-smoothstep(split,1.,t))
	return {"frame":t,"split":split,"show_phone":use_phone,"incoming":t>=split,"angle":angle}

static func phone_tile(clock:Dictionary,back:bool,selected:bool,order:int)->float:
	var lag:=minf(.095,order*.009)
	if back:
		var return_step:=clampf((clock.frame-clock.split)/(1.-clock.split),0.,1.)
		return 1.-smoothstep(0. if selected else lag+.095,.67 if selected else .96-lag*.12,return_step)
	return smoothstep(.17 if selected else lag,.39 if selected else .32+lag*.42,clock.frame)