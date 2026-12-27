-- The host of a custom map: everything is sent at any distance, props at rest go last and lie still; a prop that is
-- woken or taken is as the game made it. Nothing of this where the level's own things stand, nor to Creative's props.
local game=dofile('review-tests/reflection/game.lua')
local PROP='/Game/Blueprints/Props/Bases/B_StaticMeshProp.B_StaticMeshProp_C'
local BODY='/Game/Blueprints/Player/Pawns/B_PropPawnPhysics.B_PropPawnPhysics_C'
local network=game.stub('/Script/Engine.GameNetworkManager',{bUseDistanceBasedRelevancy=true})
StaticFindObject=function(path) assert(path=='/Script/Engine.Default__GameNetworkManager');return network end
local post,pre,told,events={},{},nil,{}
local R={valid=function(o) return o end,values=function(a) return a end,on=function(event,fn) events[event]=fn end,
    post=function(path,fn) post[path:match(':(.+)$')]=fn end,pre=function(path,fn) pre[path:match(':(.+)$')]=fn end}
local function connection() return game.stub('/Script/Engine.NetConnection',{}) end
local kept=connection()
local world=game.stub('/Script/Engine.World',{NetDriver=game.stub('/Script/Engine.NetDriver',{ClientConnections={kept}})})
local session,fast={world=world},{}
local C={net={fast=function(c) fast[c]=true end},owns=function(s) return s.role~='client' end,state=function() end,session=function() return session end,on_session=function(fn) told=fn;fn(session) end}
dofile('candidate/runtime-source/MapSync/package.lua')(R,C)
local function prop(awake) return game.stub(PROP,{StartAwake=awake,NetPriority=1}) end
local function joins(is_local)
    local c=connection()
    local pc=game.stub('/Game/Blueprints/Player/B_PlayerController.B_PlayerController_C',{NetConnection=c,IsLocalPlayerController=function() return is_local end})
    events.player_joined(game.stub('/Game/Blueprints/Player/B_PlayerState.B_PlayerState_C',{GetOwner=function() return pc end}))
    return fast[c]
end
local function untouched(why)
    local p=prop(true);post.HandleSleepServer(p);assert(p.StartAwake and p.NetPriority==1,why)
end

told(session);assert(network.bUseDistanceBasedRelevancy,'the level\'s own things: the game\'s own distances')
assert(not joins() and not next(fast),'... and its own rate')
untouched('a level\'s own prop')
session={world=world,is_creative=true,role='client'};told(session);assert(network.bUseDistanceBasedRelevancy,'a guest sends nothing')
session={world=world,is_creative=true};told(session);assert(not network.bUseDistanceBasedRelevancy,'an open Creative server is sent whole')
session={world=game.stub('/Script/Engine.World',{}),is_creative=true};told(session)   -- (Creative alone: no driver)
pre.RemoveAllProps({});untouched('Creative saves its props with the map as they are')
session={};told(session);events.world_end();session={world=world};told(session);assert(network.bUseDistanceBasedRelevancy,'the next world: the game\'s own')

pre.RemoveAllProps({});assert(not network.bUseDistanceBasedRelevancy,'a saved map takes the level\'s place')
assert(fast[kept] and joins() and not joins(true),'every guest at the highest rate: who came with the host and who joins')
told(session);assert(not network.bUseDistanceBasedRelevancy)
for _,awake in ipairs({true,false}) do
    local p=prop(awake)
    post.HandleWakeServer(p);assert(p.StartAwake==awake and p.NetPriority==1)
    post.HandleSleepServer(p);post.HandleSleepServer(p)
    assert(not p.StartAwake and p.NetPriority*2<.2,'at rest: still, and after everything taken away (.2 at least)')
    post.HandleWakeServer(p);assert(p.StartAwake==awake and p.NetPriority==1,'woken: its own again')
    post.HandleSleepServer(p)
    pre.OnRep_ControllingProp(game.stub(BODY,{ControllingProp=p}));assert(p.StartAwake==awake and p.NetPriority==1,'taken by a witch: its own again')
end
pre.OnRep_ControllingProp(game.stub(BODY,{}))
events.world_end();assert(network.bUseDistanceBasedRelevancy);untouched('the next level\'s own prop')
print('PASS a custom map whole and in place')
