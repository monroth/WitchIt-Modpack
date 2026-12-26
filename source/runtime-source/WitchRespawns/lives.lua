-- How many times a witch comes back. The game knows it only in Fill a Pot: a witch dies and returns while she has
-- Lives (the host's Witch Lives). Extra lives (a rule of the mod that says it: extra() below) adds to them, and gives
-- them in the other modes, where the game has none: there a dead witch watches for the game's own five seconds and
-- comes back at a respawn point. None left, or fewer: one life, as the game plays. With no extra lives nothing of
-- this acts. (Not in Imposturous: its witches are killed another way; not in the map editor.)
--   lives.set_extra(fn)   fn() -> the extra lives in force: a whole number, or 'infinite'
--   lives.changed()       the rule changed: the hearts show it
--   lives.total()         how many times a witch comes back in this match: a number, or 'infinite'
--   lives.infinite()      whether that has no end
--   lives.left(ps)        in the modes without lives of their own: how many times she still does
--   lives.ordinary()      whether this is a match of those modes
--   lives.on_change(fn)   after each change of these on this machine
--   lives.INFINITE        the Lives a witch has in Fill a Pot when they are infinite
return function(R,C,P)
    local L={INFINITE=99,HEARTS=5}   -- (the game's column of hearts shows at most five; more is a number)
    local CORE,O='/Game/Blueprints/Core/','/Game/Blueprints/Gamemodes/ObjectiveMode/'
    local OBJECTIVE=O..'B_ObjectiveGameMode.B_ObjectiveGameMode_C'
    local STATE=O..'B_ObjectiveGameState.B_ObjectiveGameState_C'
    local GAME=CORE..'B_GameMode.B_GameMode_C'
    local SPECTATOR='/Game/Blueprints/Player/Pawns/B_Spectator.B_Spectator_C'
    R.assets({SPECTATOR})
    local REP={TEAM=21,IS_DEAD=24,MAX_LIVES=47,LIVES=49}   -- (the fields' replication indices in their classes)
    local WAIT,SAFE=5,30   -- (the game's own in Fill a Pot: seconds dead, metres from the nearest hunter)

    local source=function() return 0 end
    local listeners={}
    local function changed() for _,fn in ipairs(listeners) do fn() end end
    function L.on_change(fn) listeners[#listeners+1]=fn end
    function L.set_extra(fn) source=fn end
    local function extra() return C.session().mode~='vanilla' and source() or 0 end
    function L.active() return extra()~=0 end
    local function pot(s) return R.valid(s.gs)~=nil and s.gs:IsA(STATE) end   -- (a Fill a Pot match)
    function L.ordinary()
        local s=C.session()
        return R.valid(s.gs)~=nil and not s.is_creative and not pot(s)
    end
    function L.total()
        local more=extra()
        if more=='infinite' then return more end
        local s=C.session()
        return math.max(0,math.min(255,(pot(s) and s.gi.UsedMatchOptions.WitchLives or 0)+more))
    end
    function L.infinite() return extra()=='infinite' end

    -- ---------------------------------------------------------------- Fill a Pot: the game's own Lives
    local potHost=C.scoped(function(s) return s.mode~='vanilla' and s.role=='host' and pot(s) end,'fill a pot lives')
    -- The hearts of the life block. The game's state writes Witch Lives there as it begins.
    local function hearts()
        local gs,total=C.session().gs,L.total()
        local shown=total=='infinite' and 0 or math.min(L.HEARTS,total)
        if gs.MaxLives==shown then return end
        C.replicate(gs,'MaxLives',shown,REP.MAX_LIVES)
        gs:OnRep_MaxLives()
    end
    potHost.post(STATE..':ReceiveBeginPlay',function() if L.active() then hearts() end end)
    local function give(ps,lives) C.replicate(ps,'Lives',lives,REP.LIVES);ps.ObjectiveMatchPlayerState.Lives=lives end
    potHost.post(OBJECTIVE..':HandleStartMatchOverride',function()
        if not L.active() then return end
        local total=L.total()
        for _,ps in ipairs(R.values(C.session().gs.PlayerArray)) do
            if C.side(ps)=='witch' and not ps.IsPendingDisconnect then give(ps,total=='infinite' and L.INFINITE or total) end
        end
        changed()
    end)
    potHost.post(OBJECTIVE..':CheckWitchesAlive',function(_,out)
        if not L.infinite() then return end
        local alive=false
        for _,ps in ipairs(R.values(C.session().gs.PlayerArray)) do
            -- (the witch TEAM, dead witches too: a death changes Team, not IsWitchTeam, which the host keeps right)
            if ps.IsWitchTeam and not ps.IsPendingDisconnect then give(ps,L.INFINITE);alive=true end
        end
        if alive then out:set(true) end
    end)
    potHost.post(OBJECTIVE..':GetTotalWitchesLives',function(_,out) if L.infinite() then out:set(0) end end)
    function L.changed()
        local s=C.session()
        if s.mode~='vanilla' and s.role=='host' and pot(s) then hearts() end
        changed()
    end

    -- ---------------------------------------------------------------- the other modes
    local host=C.scoped(function(s) return s.mode~='vanilla' and s.role=='host' and L.ordinary() end,'lives')
    -- used: player id -> how many times she came back this round (every player's game shows her own: the host tells it);
    -- waiting: her player state's address -> {ps, pc, from}, dead and to come back (the host's).
    local used,waiting={},{}
    C.net.watch('witchrespawns.used',function(value) used=type(value)=='table' and value or {};changed() end)
    local function id(ps) return tostring(ps.PlayerId) end
    function L.left(ps)
        local total=L.total()
        return total=='infinite' and total or math.max(0,total-(used[id(ps)] or 0))
    end
    local function here(entry) return R.valid(entry.ps) and R.valid(entry.pc) and not entry.ps.IsPendingDisconnect and C.side(entry.ps)~='witch' end
    local function comeBack(key,entry)
        local s=C.session()
        if waiting[key]~=entry then return end
        local over={}
        s.gs:IsRoundEnd(over)
        if not here(entry) or over.RoundIsEnd then waiting[key]=nil;return end
        local at,what=P.pick(entry.from,SAFE,0)
        local witch=at and R.valid(R.native.spawn(s.gm.WitchPawn,s.gm,at))
        if not witch then
            waiting[key]=nil
            R.log('WitchRespawns','No place for a witch on this map: she stays out')
            s.gm:CheckEndMatchWitchesDead()
            return
        end
        -- (as the game brings a witch back in Fill a Pot: its RespawnWitch)
        local ps,pc=entry.ps,entry.pc
        pc:Possess(witch)
        pc:ClientSetRotation({Pitch=0,Yaw=at.Yaw,Roll=0},true)
        C.replicate(ps,'Team',0,REP.TEAM);ps:OnRep_Team()
        C.replicate(ps,'IsDead',false,REP.IS_DEAD);ps.IsWitchTeam=true
        s.gs:OnPlayerChangedTeamServer()   -- (every player's list of players)
        waiting[key]=nil
        used[id(ps)]=(used[id(ps)] or 0)+1
        R.log('WitchRespawns','Player %s is back at %s, lives left: %s',id(ps),what,tostring(L.left(ps)))
        C.net.publish('witchrespawns.used',used)
    end
    host.pre(GAME..':KillPlayer',function(_,killed,_,team)
        local ps=team==0 and L.active() and R.valid(killed) and R.valid(killed.PlayerState)
        if not ps then return end
        local left=L.left(ps)
        C.state('WitchRespawns','Extra lives',left==0 and 'the last life is over' or 'a dead witch comes back')
        if left==0 then return end
        local pawn=R.valid(killed:K2_GetPawn())
        local at=(pawn or C.session().gm):K2_GetActorLocation()
        local key,entry=ps:GetAddress(),{ps=ps,pc=killed,from={X=at.X,Y=at.Y,Z=at.Z}}
        waiting[key]=entry
        R.after(WAIT*1000,function() comeBack(key,entry) end)
    end)
    -- (the round does not end while a dead witch is to come back)
    host.post(GAME..':GetWitchesCount',function(_,out)
        local n=0
        for _,entry in pairs(waiting) do if here(entry) then n=n+1 end end
        if n>0 then out:set(out:get()+n) end
    end)
    -- Meanwhile she watches, whatever the mode makes of its dead (a hunter in Mobification and Hunt a Hag).
    local kept
    host.pre(GAME..':SetKilledWitchToSpectator',function(gm,actor)
        local pc=R.valid(actor) and R.valid(actor:GetController())
        local ps=pc and R.valid(pc.PlayerState)
        if not (ps and waiting[ps:GetAddress()]) then return end
        kept=gm.KillSpectator
        gm.KillSpectator=R.asset(SPECTATOR)
    end)
    host.post(GAME..':SetKilledWitchToSpectator',function(gm) if kept then gm.KillSpectator=kept;kept=nil end end)
    local function forget() waiting,kept={},nil;if next(used) then used={};return true end end
    R.on('round_start',function() if forget() and C.session().role=='host' then C.net.publish('witchrespawns.used',used) end;changed() end)
    R.on('world_end',function() forget() end)
    return L
end
