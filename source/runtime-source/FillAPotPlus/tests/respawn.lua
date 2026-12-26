local game=dofile('review-tests/reflection/game.lua')
local hooks,pre,events={},{},{}
local pointClass='Objective/B_ObjectiveWitchRespawnPoint'
local POINT={'/Game/Blueprints/Gamemodes/ObjectiveMode/B_ObjectiveWitchRespawnPoint.B_ObjectiveWitchRespawnPoint_C',
 '/Game/Blueprints/Player/PlayerStarts/B_WitchPlayerStart.B_WitchPlayerStart_C'}   -- (the code treats a respawn point and a witch start alike)
local function point(z,unsafe)
 local p={position={X=1,Y=2,Z=z},rotation={Pitch=10,Yaw=20,Roll=30},scale={X=2,Y=3,Z=4},unsafe=unsafe,
  RootComponent=game.stub('/Script/Engine.SceneComponent',{SetMobility=function()end}),SetOwner=function(self,v) self.owner=v end}
 function p:K2_GetActorLocation()return self.position end
 function p:K2_GetActorRotation()return self.rotation end
 function p:GetActorScale3D()return self.scale end
 function p:SetActorScale3D(v)self.scale=v end
 function p:K2_TeleportTo(v,r)self.position=v;self.rotation=r;return true end
 function p:SetActorEnableCollision(v)self.collision=v end
 function p:K2_DestroyActor()self.destroyed=true end
 return game.stub(POINT,p)
end
local safe,unsafe=point(80),point(80,true)
local gm=game.stub('/Game/Blueprints/Gamemodes/ObjectiveMode/B_ObjectiveGameMode.B_ObjectiveGameMode_C',{AllWitchRespawnPoints={}})
local options=game.stub('/Game/Blueprints/Match/B_MatchOptions.B_MatchOptions_C',{CustomMapSelected=false,MapData={builtin=false}})
local session={gm=gm,gi=game.stub('/Game/Blueprints/Core/B_GameInstance.B_GameInstance_C',{IsCurrentlyInMatch=true,UsedMatchOptions=options}),mode='monroth.fap',role='host'}
local found={[pointClass]={safe,unsafe}}
local known={}   -- (Witch respawns' points of this map)
local S={R={},C={session=function()return session end},O='Objective/',F={builtin='builtin'},
 path=function(folder,name,method)return folder..name..(method and ':'..method or '')end,
 values=function(v)return v end,
 distance2=function(a,b)return (a.X-b.X)^2+(a.Y-b.Y)^2+(a.Z-b.Z)^2 end,
  RP={points=function() return known,0,true end},
 ground=function(p)if not p.unsafe then return {witch={X=5,Y=6,Z=98},marker={X=5,Y=6,Z=80}}end end}
S.R.post=function(p,fn)hooks[p]=fn end
S.R.pre=function(p,fn)pre[p]=fn end
S.R.observe=S.R.pre
S.R.on=function(p,fn)events[p]=fn end
local keys={};S.R.key=function(id,chord,fn,about)keys[id]={chord=chord,fn=fn,about=about} end
S.R.find_all=function(path)local rows={};for i,p in ipairs(found[path] or {})do rows[i]=p end;return rows end
dofile('candidate/runtime-source/FillAPotPlus/tests/lib/scope.lua')(S)
dofile('candidate/runtime-source/Core/game.lua')(S.R,S.C)   -- (Core's one list of the witch starts: C.starts)
S.R.native={spawn=function(_,_,pose,init)
 local p=point(pose.Z);p.position.X=pose.X;p.rotation.Yaw=pose.Yaw;p.SetReplicates=function()end;init(p);return p
end}
dofile('candidate/runtime-source/FillAPotPlus/respawn.lua')(S)
local respawn='Objective/B_ObjectiveGameMode:RespawnWitch'
pre['Objective/B_ObjectiveGameMode:SpawnReviveTotem']()
assert(#gm.AllWitchRespawnPoints==2,'discover points when native totem spawning consumes them')
pre[respawn](gm)
assert(#gm.AllWitchRespawnPoints==1 and safe.position.Z==98 and safe.scale.Z==1 and safe.rotation.Pitch==0)
-- The native respawn body reads only this safe temporary array.
hooks[respawn](gm)
assert(#gm.AllWitchRespawnPoints==2 and safe.position.Z==80 and safe.scale.Z==4 and safe.rotation.Pitch==10)
gm.AllWitchRespawnPoints={unsafe};pre[respawn](gm);assert(#gm.AllWitchRespawnPoints==0);hooks[respawn](gm)
local totem=point(120);assert(S.groundTotem(totem) and totem.position.Z==80 and totem.scale.Z==1)
assert(not S.groundTotem(unsafe) and unsafe.destroyed and unsafe.collision==false)
-- A level without the game's respawn points: Witch respawns' ones; none known - none, never the witch starts (user
-- 11-19: too predictable).
found[pointClass]={};gm.AllWitchRespawnPoints={}
found['/Game/Blueprints/Player/PlayerStarts/B_WitchPlayerStart.B_WitchPlayerStart_C']={point(96)}
S.prepareRespawns();assert(#gm.AllWitchRespawnPoints==0,'Never the witch starts')
known={{destination={witch={X=7,Y=8,Z=9}},yaw=90},{destination={witch={X=1,Y=1,Z=1}},yaw=0,actor='marker'}}
S.prepareRespawns()
local made=gm.AllWitchRespawnPoints
assert(#made==2 and made[1].position.X==7 and made[1].rotation.Yaw==90 and made[1].owner==nil and made[2].owner=='marker','A point of the game at each of Witch respawns\', its marker the owner')
known={};gm.AllWitchRespawnPoints={}
session.mode='vanilla';pre[respawn](gm);assert(#gm.AllWitchRespawnPoints==0)
session.mode='monroth.fap';session.role='client';pre[respawn](gm);assert(#gm.AllWitchRespawnPoints==0)
print('PASS consumption-time point discovery, the level\'s own points, temporary safe respawn poses and totem grounding')
-- (user 17.12: the solo test - the game's own RespawnWitch for the host alone; not with others in the match)
assert(keys['fap.test_respawn'].about.places[1]=='monroth.fap','the test respawn works in a Fill a Pot+ match')
local called=0;session.pc={K2_GetPawn=function() return nil end};gm.RespawnWitch=function(_,pc,health,out)assert(health==true and type(out)=='table');called=called+1 end
S.host=function() return true end;S.log=S.log or function() end
S.players=function() return {1,2} end;keys['fap.test_respawn'].fn();assert(called==0,'not with others in the match')
S.players=function() return {1} end;keys['fap.test_respawn'].fn();assert(called==1,'alone: the game respawns the witch')
print('PASS Fill a Pot+ test respawn key: alone only')

