-- The respawn points of a map: its markers; without markers its level's (defaults.lua); and the places for a witch: a
-- Fill a Pot match's points, else the map's, else where witches start. The defaults themselves: each a place and a turn.
local game=dofile('review-tests/reflection/game.lua')
local base='candidate/runtime-source/'
local OBJECTIVE='/Game/Blueprints/Gamemodes/ObjectiveMode/B_ObjectiveGameMode.B_ObjectiveGameMode_C'
local MARKER='/Script/Engine.Actor'
FName=tostring
local rows,starts,hidden={},{},{}
local function actor(x,yaw)
    local a={x=x}
    a.K2_GetActorLocation=function(self) return {X=self.x,Y=0,Z=80} end
    a.K2_GetActorRotation=function() return {Pitch=0,Yaw=yaw,Roll=0} end
    return game.stub(MARKER,a)
end
local R={packages={MapKit={module=function() end},WorldKit={}},json={},on=function() end,assets=function() end,
    values=function(t) return t end,valid=function(v) return v end,
    asset=function(path) return {GetCDO=function() return {CapsuleComponent={GetScaledCapsuleRadius=function() return 34 end,GetScaledCapsuleHalfHeight=function() return 88 end}} end} end}
-- Ground at height 0 everywhere but at the hidden places.
R.native={capsule_probe=function(_,_,a,b,radius)
    if radius==1 then
        for x in pairs(hidden) do if math.abs(a.X-x)<=200 then return {blocked=false} end end
        return {blocked=true,penetrating=false,position={X=a.X,Y=a.Y,Z=0},normal={X=0,Y=0,Z=1}}
    end
    return {blocked=false}
end}
local session={world='world',gs={PlayerArray={}},gm=game.stub(OBJECTIVE,{IsA=function() return false end,AllWitchRespawnPoints={}})}
local level='/Game/Maps/GameMaps/Village/Village'
local C={session=function() return session end,level=function(world) assert(world=='world');return level end,starts=function(team) assert(team=='witch');return starts end,
    side=function(ps) return ps.Team==1 and 'hunter' or 'witch' end,dead=function(ps) return ps.IsDead==true end,
    subsystem=function() return {WitchMatchParameters={PlayerSizeMultiplier=1}} end}
local MM={GREEN_SCREEN='green',RUNE_STONE='rune',record=function(r) assert(r.id=='monroth.respawn' and r.version==1) end,
    kind=function(def)
        assert(def.code==2 and def.record=='monroth.respawn')
        assert(def.defaults({kind=def.name}).kind=='respawn','A new marker can be placed')
    end,
    markers=function() local list={};for i,a in ipairs(rows) do list[i]={actor=a} end;return list end}
local P=dofile(base..'WitchRespawns/points.lua')(R,C,MM,{village={{100,0,0,45},{5000,0,0,90}}})

local list,unsafe,own=P.points()
assert(#list==2 and unsafe==0 and own==true and list[1].actor==nil and list[1].yaw==45 and list[1].destination.witch.X==100 and list[1].destination.witch.Z==90,
    'No markers: the level\'s points, a witch standing on the ground there')
assert(P.known('/Game/Maps/VILLAGE') and not P.known('/Game/Maps/Other') and not P.known(nil),'By the level\'s own name')
hidden={[5000]=true};list,unsafe=P.points();assert(#list==1 and unsafe==1,'A point she cannot stand at is none');hidden={}
rows={actor(700,10),actor(9000,20)}
list,unsafe,own=P.points()
assert(#list==2 and not own and list[1].actor==rows[1] and list[2].yaw==20,'Markers: only the map\'s own')

local far={X=0,Y=0,Z=0}
local at,what=P.pick(far,30,0);assert(at.X==9000 and at.Yaw==20 and at.Z==90 and what:find('^respawn point 2 of 2'),'Not her nearest')
session.gm.AllWitchRespawnPoints={actor(-400,5)};session.gm.IsA=function() return true end
at,what=P.pick(far,30,0);assert(at.X==-400 and at.Yaw==5,'A Fill a Pot match: its own points')
session.gm.IsA=function() return false end
rows={};at,what=P.pick({X=100,Y=0,Z=0},30,0);assert(at.X==5000 and what:find('of the level',1,true))
-- Living hunters count, dead ones do not.
local function hunter(x,dead) return {Team=1,IsDead=dead,PawnPrivate=actor(x,0)} end
session.gs.PlayerArray={hunter(5000,true)};at,what=P.pick({X=100,Y=0,Z=0},30,0);assert(what:find('no hunter within 30 m',1,true))
session.gs.PlayerArray={hunter(5000)};at,what=P.pick({X=100,Y=0,Z=0},30,0);assert(what:find('every point has a hunter',1,true))
session.gs.PlayerArray={}
level='/Game/Maps/Unknown';starts={actor(-7000,45)}
at,what=P.pick(far,30,0);assert(at.X==-7000 and at.Yaw==45 and what:find('^witch start'),'Neither: where witches start')
starts={};assert(P.pick(far,30,0)==nil,'None at all: none')

local levels,points=0,0
for name,own in pairs(dofile(base..'WitchRespawns/defaults.lua')) do
    levels=levels+1
    assert(name==name:lower() and #own>0,name)
    for _,p in ipairs(own) do points=points+1;assert(#p==4,name);for _,n in ipairs(p) do assert(type(n)=='number' and n==n) end end
end
assert(levels==47 and points==821,levels..' '..points)
print('PASS Witch respawns: the map\'s points, its level\'s, the places for a witch')
