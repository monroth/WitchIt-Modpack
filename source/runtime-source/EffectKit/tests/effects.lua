-- EffectKit: Niagara parameters by type; bursts toward targets at their interval, each left where it began to fade by itself.
function FName(s) return s end
local game = dofile('review-tests/reflection/game.lua')
local now, spawned = 0, {}
local function component()
    local c = {set = {}, off = {}, active = false}
    function c:SetVariableFloat(k, v) self.set[k] = {'float', v} end
    function c:SetVariableBool(k, v) self.set[k] = {'bool', v} end
    function c:SetVariableLinearColor(k, v) self.set[k] = {'color', v} end
    function c:SetVariableVec3(k, v) self.set[k] = {'vec', v} end
    function c:SetVariableVec2(k, v) self.set[k] = {'vec2', v} end
    function c:SetVariableMaterial(k, v) self.set[k] = {'material', v} end
    function c:SetEmitterEnable(k, on) self.off[k] = not on end
    function c:Activate() self.active = true end
    function c:Deactivate() self.stopped = true end
    function c:K2_SetWorldLocationAndRotation(at) self.at = at end
    function c:K2_DestroyComponent() self.dead = true end
    return game.stub('/Script/Niagara.NiagaraComponent', c)
end
local libs = {
    NiagaraFunctionLibrary = game.stub('/Script/Niagara.NiagaraFunctionLibrary', {SpawnSystemAtLocation = function(_, _, _, at, rotation, _, destroy)
        local c = component(); c.at, c.rotation = at, rotation; c.auto = destroy; spawned[#spawned + 1] = c; return c end}),
    GameplayStatics = game.stub('/Script/Engine.GameplayStatics', {GetTimeSeconds = function() return now end}),
    KismetMathLibrary = game.stub('/Script/Engine.KismetMathLibrary', {MakeRotFromZ = function(_, v) return v end}),
}
function StaticFindObject(path) return libs[path:match('Default__(.+)')] end
local ends = {}
local timers = {}
local R = {log=function() end,after=function(ms, fn) timers[#timers + 1] = fn end,valid = function(o) return type(o) == 'table' and not o.dead and o or nil end,
    asset = function() return game.stub('/Script/Niagara.NiagaraSystem', {GetFullName = function() return 'NiagaraSystem /Game/X.X' end}) end, on = function(e, fn) ends[e] = fn end}
local asked = {}
R.assets = function(paths) for _, path in ipairs(paths) do asked[path] = true end end
local E = dofile('candidate/runtime-source/EffectKit/package.lua')(R, {state=function() end})
assert(asked[E.SPARK_STREAM] and asked[E.WISPS], 'its own systems are said as it starts (a first use found them not loaded, live VM2 23.11)')

local c = E.niagara({}, game.stub('/Script/Niagara.NiagaraSystem', {GetFullName = function() return 'NiagaraSystem /Game/Y.Y' end}), {at = {X = 1, Y = 2, Z = 3}, params = {Rate = 2, On = true, Tint = {R = 1, G = 0, B = 0, A = 1}, Aim = {X = 0, Y = 0, Z = 1}, Size = {X = 4, Y = 4}, Look = '/Game/M.M'}, off = {'Dot'}})
assert(c.set.Rate[1] == 'float' and c.set.On[1] == 'bool' and c.set.Tint[1] == 'color' and c.set.Aim[1] == 'vec' and c.set.Size[1] == 'vec2' and c.set.Look[1] == 'material', 'Each parameter goes by its type')
assert(c.off.Dot and c.active and c.auto, 'Emitters left off, then started; gone when it finishes')
print('PASS EffectKit Niagara parameters by type')

spawned = {}
spawned = {}
local look = {path = 'p', params = function(c) return {SpawnRate = 10 * c} end, speed = function(c) return 300 + 700 * c end, drag = .5,
    period = 1, spread = function() return 0 end, length = function(d) return d + 100 end}
local P = E.pointers(look)
for _, t in ipairs({0, .5, 1.1}) do now = t; P:aim('w', {}, {X = 0, Y = 0, Z = 0}, {X = 0, Y = 300, Z = 400}, 1); P:done() end
assert(#spawned == 2 and spawned[1].auto and spawned[1].set.SpawnRate[2] == 10, 'A burst at its interval, its parameters by closeness, gone when it finishes')
local v, life = spawned[1].set.Speed[2], spawned[1].set.Lifetime[2]
assert(math.abs(v * (1 - math.exp(-.5 * life)) / .5 - 600) < 1e-6, 'Its particles travel the length (500 to the target and 100 past)')
assert(spawned[1].at.X == 0 and spawned[1].rotation.Y == 300, 'It begins at the point, toward the target')
timers[1](); assert(spawned[1].stopped and not spawned[1].dead, 'After its period it stops giving particles and fades by itself')
now = 2; P:done(); P:aim('w', {}, {X = 50, Y = 0, Z = 0}, {X = 0, Y = 0, Z = 100}, 0); P:done()
assert(#spawned == 3 and spawned[1].at.X == 0 and spawned[3].at.X == 50, 'An earlier burst is never moved: a new one begins where the point is now')
-- A target aimed at between bursts stays aimed at (no burst before its period), however many frames pass.
now = 2.5; P:aim('w', {}, {X = 50, Y = 0, Z = 0}, {X = 0, Y = 0, Z = 100}, 0); P:done()
now = 2.6; P:aim('w', {}, {X = 50, Y = 0, Z = 0}, {X = 0, Y = 0, Z = 100}, 0); P:done()
assert(#spawned == 3 and P.close == nil and P.clear == nil, 'No burst before its period; nothing to close or clear by hand')
print('PASS EffectKit bursts toward targets')
