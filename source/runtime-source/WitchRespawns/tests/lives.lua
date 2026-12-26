-- Extra lives: in Fill a Pot they add to the game's own Lives (its hearts, the start, the end, the score); in the other
-- modes a dead witch watches five seconds and comes back while she has some, the round does not end meanwhile, and
-- every player's game is told how many are used. None: nothing of the game is touched.
local game=dofile('review-tests/reflection/game.lua')
local base='candidate/runtime-source/'
local pre,post,events,watchers={},{},{},{}
local function add(list) return function(path,fn) list[path]=list[path] or {};table.insert(list[path],fn) end end
local function fire(list,path,...) for _,fn in ipairs(list[path] or {}) do fn(...) end end
local CORE,O='/Game/Blueprints/Core/','/Game/Blueprints/Gamemodes/ObjectiveMode/'
local GAME=CORE..'B_GameMode.B_GameMode_C'
local OBJECTIVE,STATE=O..'B_ObjectiveGameMode.B_ObjectiveGameMode_C',O..'B_ObjectiveGameState.B_ObjectiveGameState_C'
local PC='/Game/Blueprints/Player/B_PlayerController.B_PlayerController_C'
local function out(v) return {value=v,get=function(self) return self.value end,set=function(self,x) self.value=x end} end
local serial=0
local function object(class,t)
    serial=serial+1;local id=serial
    t.GetAddress=function() return id end;t.IsValid=function(self) return not self.gone end
    return game.stub(class,t)
end
local asked,timers,published,spawned={},{},{},{}
local place={X=1,Y=2,Z=3,Yaw=90}
local R={on=add(events),pre=add(pre),post=add(post),log=function() end,values=function(t) return t end,
    valid=function(v) return type(v)=='table' and not v.gone and v or nil end,
    assets=function(list) for _,path in ipairs(list) do asked[path]=true end end,
    asset=function(path) return assert(asked[path] and path,'asked for before it is needed: '..path) end,
    after=function(ms,fn) timers[#timers+1]={ms=ms,fn=fn} end,
    native={spawn=function(class,_,at) spawned[#spawned+1]={class=class,at=at};return object('/Game/Blueprints/Player/Pawns/B_Witch.B_Witch_C',{}) end}}
local session={role='host',mode='modded',is_creative=false}
local C={session=function() return session end,state=function() end,
    side=function(ps) return ps and (ps.Team==0 and 'witch' or ps.Team==1 and 'hunter') or nil end,
    replicate=function(o,field,value) o[field]=value end,
    net={watch=function(topic,fn) watchers[topic]=fn end,publish=function(topic,value) published[#published+1]=value;watchers[topic](value) end}}
dofile(base..'Core/tests/lib/scoped.lua')(R,C)
local picked={}
local L=dofile(base..'WitchRespawns/lives.lua')(R,C,{pick=function(from,safe,travel) picked[#picked+1]={from,safe,travel};return place,'respawn point 1 of 1' end})
local extra=0
L.set_extra(function() return extra end)
local heard=0;L.on_change(function() heard=heard+1 end)
local function due() local list=timers;timers={};for _,t in ipairs(list) do assert(t.ms==5000,'the game\'s own five seconds');t.fn() end end

-- ------------------------------------------------------------------ Fill a Pot
local options=game.stub('/Game/Blueprints/Match/B_MatchOptions.B_MatchOptions_C',{WitchLives=4})
session.gi=game.stub('/Game/Blueprints/Core/B_GameInstance.B_GameInstance_C',{IsCurrentlyInMatch=true,UsedMatchOptions=options})
local function potPlayer(t) t.ObjectiveMatchPlayerState=game.stub(O..'B_ObjectiveMatchPlayerState.B_ObjectiveMatchPlayerState_C',{});return object(O..'B_ObjectivePlayerState.B_ObjectivePlayerState_C',t) end
local witch=potPlayer{Team=0,IsWitchTeam=true,Lives=4}
local dead=potPlayer{Team=2,IsWitchTeam=true,Lives=1}
local hunter=potPlayer{Team=1,IsWitchTeam=false,Lives=0}
local drawn=0
session.gs=object(STATE,{MaxLives=4,PlayerArray={witch,dead,hunter},OnRep_MaxLives=function() drawn=drawn+1 end,IsA=function(_,c) return c==STATE end})
session.gm=object(OBJECTIVE,{})
local function begins() session.gs.MaxLives=4;fire(post,STATE..':ReceiveBeginPlay',session.gs) end
local function starts() for _,ps in ipairs(session.gs.PlayerArray) do ps.Lives=ps.Team==0 and 4 or 0 end;fire(post,OBJECTIVE..':HandleStartMatchOverride',session.gm) end
begins();starts()
assert(session.gs.MaxLives==4 and drawn==0 and witch.Lives==4 and witch.ObjectiveMatchPlayerState.Lives==nil,'No extra lives: the game\'s own, untouched')
for _,case in ipairs({{3,7,5},{-2,2,2},{-4,0,0},{250,254,5},{252,255,5}}) do
    extra=case[1];begins();starts()
    assert(L.total()==case[2] and witch.Lives==case[2] and witch.ObjectiveMatchPlayerState.Lives==case[2],'Witch Lives and the extra ones: '..case[1])
    assert(session.gs.MaxLives==case[3],'The column of hearts holds five: '..case[1])
    assert(hunter.Lives==0 and not L.infinite())
end
extra=-9;assert(L.total()==0,'Fewer than none is one life')
local answer=out('native')
fire(post,OBJECTIVE..':CheckWitchesAlive',session.gm,answer);fire(post,OBJECTIVE..':GetTotalWitchesLives',session.gm,answer)
assert(answer.value=='native','A number of lives: the end and the score stay the game\'s')
extra='infinite';begins();starts()
assert(L.infinite() and L.total()=='infinite' and witch.Lives==L.INFINITE and session.gs.MaxLives==0)
witch.Lives,dead.Lives=98,0
fire(post,OBJECTIVE..':CheckWitchesAlive',session.gm,answer)
assert(answer.value==true and witch.Lives==99 and dead.Lives==99 and hunter.Lives==0,'Infinite: never runs out, a dead witch\'s neither')
fire(post,OBJECTIVE..':GetTotalWitchesLives',session.gm,answer);assert(answer.value==0,'nor counts in the score')
extra=1;local before=heard;L.changed();assert(session.gs.MaxLives==5 and heard==before+1,'The rule changed in a match: the hearts at once')
assert(not L.ordinary() and #timers==0)
session.mode='vanilla';extra=5;begins();starts();assert(witch.Lives==4 and session.gs.MaxLives==4 and L.total()==4,'Never on a vanilla server');session.mode='modded'

-- ------------------------------------------------------------------ the other modes
local roundOver,checks,told=false,0,0
local function player(id,team) return object('/Game/Blueprints/Player/B_PlayerState.B_PlayerState_C',{PlayerId=id,Team=team,IsWitchTeam=team==0,IsDead=false,OnRep_Team=function(self) self.shown=self.Team end}) end
local a,b,h=player(1,0),player(2,0),player(3,1)
session.gs=object('/Game/Blueprints/Core/B_GameState.B_GameState_C',{PlayerArray={a,b,h},IsA=function() return false end,
    IsRoundEnd=function(_,o) o.RoundIsEnd=roundOver end,OnPlayerChangedTeamServer=function() told=told+1 end})
session.gm=object(GAME,{WitchPawn='B_Witch',KillSpectator='the mode\'s',CheckEndMatchWitchesDead=function() checks=checks+1 end,K2_GetActorLocation=function() return {X=0,Y=0,Z=0} end})
local pawns={}
local function controller(ps)
    local pc=object(PC,{PlayerState=ps,ClientSetRotation=function(self,r) self.turned=r.Yaw end})
    local pawn=object('/Game/Blueprints/Player/Pawns/B_Witch.B_Witch_C',{K2_GetActorLocation=function() return {X=100*ps.PlayerId,Y=0,Z=0} end,GetController=function() return pc end})
    pc.K2_GetPawn=function() return pawn end;pc.Possess=function(_,p) pc.body=p end
    pawns[ps]=pawn
    return game.stub(PC,pc)
end
local pa,pb=controller(a),controller(b)
-- A death as the game does it: the team goes, then these three in turn (Mobification makes her a hunter at the end).
local function dies(pc,becomes)
    local ps=pc.PlayerState
    ps.Team,ps.IsDead=2,true
    fire(pre,GAME..':KillPlayer',session.gm,pc,nil,0)
    local n=0;for _,p in ipairs(session.gs.PlayerArray) do if p.Team==0 then n=n+1 end end
    local count=out(n);fire(post,GAME..':GetWitchesCount',session.gm,count)
    fire(pre,GAME..':SetKilledWitchToSpectator',session.gm,pawns[ps])
    local watcher=session.gm.KillSpectator
    fire(post,GAME..':SetKilledWitchToSpectator',session.gm)
    return count.value,watcher
end
local function round() a.Team,b.Team,h.Team=0,0,1;a.IsDead,b.IsDead=false,false;fire(events,'round_start',session.gs) end
extra=0;round()
local count,watcher=dies(pa)
assert(L.ordinary() and count==1 and watcher=='the mode\'s' and #timers==0,'No extra lives: she is dead as the mode has it')
extra=-3;round();count=dies(pa);assert(count==1 and #timers==0,'Fewer than none: one life')
extra=2;round()
count,watcher=dies(pa)
assert(count==2 and watcher:find('B_Spectator',1,true) and session.gm.KillSpectator=='the mode\'s','She is to come back: she counts, and only watches meanwhile')
assert(L.left(a)==2 and #spawned==0)
due()
assert(#spawned==1 and spawned[1].class=='B_Witch' and spawned[1].at==place and pa.body and pa.turned==90,'After five seconds a witch at the place, facing its way')
assert(a.Team==0 and a.shown==0 and a.IsDead==false and a.IsWitchTeam and told==1,'A living witch of the witch team, for everyone')
assert(picked[1][1].X==100 and picked[1][2]==30 and picked[1][3]==0,'Away from the hunters, as Fill a Pot does')
assert(published[#published]['1']==1 and L.left(a)==1 and L.left(b)==2,'Every game knows how many she has left')
dies(pa);due();assert(L.left(a)==0)
count=dies(pa);assert(count==1 and #timers==0,'Her last life is over')
-- The last witch waits: the round goes on; it ends meanwhile, or she leaves: she does not come back.
h.Team=1;count=dies(pb);assert(count==1,'The last one waits: the round does not end')
roundOver=true;local n=#spawned;due();assert(#spawned==n and b.Team==2,'The round ended by its time: no return');roundOver=false
round();assert(next(published[#published])==nil and L.left(a)==2,'A new round: all of them again')
dies(pa);a.IsPendingDisconnect=true
local gone=out(0);fire(post,GAME..':GetWitchesCount',session.gm,gone);assert(gone.value==0,'One who left holds no round')
due();assert(#spawned==n);a.IsPendingDisconnect=nil
round();dies(pa);round();due();assert(#spawned==n,'A death of the last round brings no one back in this one')
-- No place on the map: she stays out and the round may end.
round();place=nil;dies(pa);due();assert(checks==1 and #spawned==n);place={X=1,Y=2,Z=3,Yaw=90}
extra='infinite';round();for _=1,20 do dies(pa);due() end;assert(#spawned==n+20 and L.left(a)=='infinite')
-- A hunter's death, a guest, a vanilla server, the map editor: nothing.
fire(pre,GAME..':KillPlayer',session.gm,pb,nil,1);assert(#timers==0)
for _,case in ipairs({{role='client'},{mode='vanilla'},{is_creative=true}}) do
    round()
    local kept={};for k,v in pairs(case) do kept[k]=session[k];session[k]=v end
    count=dies(pa);assert(count==1 and #timers==0)
    for k in pairs(case) do session[k]=kept[k] end
end
print('PASS Witch respawns: extra lives in Fill a Pot and in the other modes')
