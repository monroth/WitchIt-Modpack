-- The cauldron rules of a Fill a Pot+ match (the host's): the time a filled cauldron adds to the
-- round (the game's own adds 2 minutes: the rule adds or takes the difference), the time a cauldron
-- adds when it gets a prop that does not fill it yet (the game's own adds none), and a witch
-- power-up over a cauldron when a witch first finds out which prop it wants.
return function(S)
    local R,C=S.R,S.C
    local GAME=120
    local function addTime(seconds,why)
        local gm=C.session().gm
        local before=gm.TimerRemainingSeconds
        gm.TimerRemainingSeconds=math.max(1,before+seconds)
        S.log('%s: timer %.0f -> %.0f s',why,before,gm.TimerRemainingSeconds)
    end
    S.onMatchHost.post(S.path(S.O,'B_ObjectiveGameState','OnCauldronFilledMulti'),function()
        local change=(tonumber(S.rules().potTime) or GAME)-GAME
        C.state('FillAPotPlus','Filled cauldron time',change==0 and 'the game\'s own 2 minutes' or ('%+d s from the rule'):format(change))
        if change==0 then return end
        addTime(change,'Filled cauldron')
    end)
    -- A cauldron's props so far (its Stacks as last seen here; events.lua tells each write of them, every tick).
    local seen={}
    function S.stacksChanged(pot)
        local key=pot:GetAddress()
        local before=seen[key] or 0
        seen[key]=pot.Stacks
        if pot.Stacks<=before or pot.Stacks>=pot.MaxStacks then return end
        local seconds=tonumber(S.rules().halfPotTime) or 0
        C.state('FillAPotPlus','Half-filled cauldron time',seconds==0 and 'off - the rule adds none' or ('+%d s from the rule'):format(seconds))
        if seconds>0 then addTime(seconds,'Half-filled cauldron') end
    end
    -- A test (user 17.12, as the test respawn): the nearest cauldron to your witch gets one more prop, as the game
    -- gives it one (its Stacks one up, marked for replication: what the rule above and the HUD read) - not the last.
    R.key('fap.test_cauldron','Ctrl+F10',function()
        local why=S.testRefused()
        if why then return S.log('Test cauldron prop: %s',why) end
        local pawn=R.valid(C.session().pc:K2_GetPawn())
        if not pawn then return S.log('Test cauldron prop: no witch') end
        local at,best,bestD=pawn:K2_GetActorLocation(),nil,math.huge
        for _,pot in ipairs(R.find_all(S.path(S.O,'B_ObjectiveCauldron'))) do
            local d=S.distance2(at,pot:K2_GetActorLocation())
            if d<bestD then best,bestD=pot,d end
        end
        if not best then return S.log('Test cauldron prop: no cauldron') end
        if best.Stacks+1>=best.MaxStacks then return S.log('Test cauldron prop: the nearest has %d of %d - one more would fill it',best.Stacks,best.MaxStacks) end
        best.Stacks=best.Stacks+1
        StaticFindObject('/Script/Engine.Default__NetPushModelHelpers'):MarkPropertyDirtyFromRepIndex(best,S.REP.cauldron.STACKS,FName('Stacks'))
        best:OnRep_Stacks()
        S.log('Test cauldron prop: the nearest now has %d of %d',best.Stacks,best.MaxStacks)
    end,{label='Test cauldron prop',tip='Alone in a Fill a Pot+ match you host: the nearest cauldron gets one more prop (not the last)',
        places={'monroth.fap'}})
    S.onMatchHost.on('round_start',function() seen={} end)
    R.on('world_end',function() seen={} end)
    -- A witch scouts a cauldron by standing in its circle: the cauldron then becomes active and
    -- picks the prop it wants (again after each fill).
    S.onMatchHost.post(S.path(S.O,'B_ObjectiveCauldron','GenerateNewWantedProp'),function(pot)
        C.state('FillAPotPlus','Scout power-up',not S.rules().scoutPowerup and 'off - the rule is off' or 'on')
        if not S.rules().scoutPowerup or not pot.Active then return end
        local s=C.session()
        -- As the game's own drops: only while power-ups drop and only the kinds the rules enable.
        if not C.subsystem('match').GlobalMatchParameters.EnableBuffDrops then C.state('FillAPotPlus','Scout power-up','no power-up - power-up drops are off in the match rules');return end
        local powerups=C.subsystem('powerups')
        local kinds={}
        for _,kind in ipairs(S.values(s.gm.AllowedWitchPickups)) do
            local found={};powerups:GetPowerupParameters(kind:GetCDO().PowerupRuleType,found)
            if found.PowerupParameters.IsEnabled then kinds[#kinds+1]=kind end
        end
        if #kinds==0 then C.state('FillAPotPlus','Scout power-up','no power-up - every witch power-up is disabled in the rules');return end
        C.state('FillAPotPlus','Scout power-up','on')
        -- (over the cauldron: always in reach, never in a wall beside it)
        local at=pot:K2_GetActorLocation()
        R.native.spawn(kinds[math.random(#kinds)],s.gm,{X=at.X,Y=at.Y,Z=at.Z+150})
        S.log('Scouted cauldron: a power-up over it')
    end)
end
