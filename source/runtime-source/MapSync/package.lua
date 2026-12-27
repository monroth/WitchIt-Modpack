-- Map sync, the host's alone (guests need nothing): a guest gets a custom map whole and as it stands at the host.
-- A custom map is not in the guest's level: the host sends its objects one by one, and three things go wrong in the
-- game (TODO 430, measured live 27.12 on a map of 942 objects; at a guest about 260 of its 706 loose props lay elsewhere):
-- - what is farther than 150 m from the guest is not sent at all;
-- - a prop that starts awake falls at the guest again, long after it came to rest at the host, and nothing puts it back;
-- - the level's own props, which the host took away for the custom map, are at a joining guest until the host's word of
--   that comes - after the map's props, which they push about.
-- And it sends them slowly: a map of 862 objects took a guest without mods 10 s, and takes 3 at the game's highest rate.
return function(R,C)
    local CORE='/Game/Blueprints/Core/B_GameMode.B_GameMode_C:'
    local network=StaticFindObject('/Script/Engine.Default__GameNetworkManager')
    local loaded=false   -- (this world's own things are gone, a saved map's are in their place)
    local whole=false
    local function sync()
        local s=C.session()
        whole=loaded or s.is_creative and C.owns(s)
        network.bUseDistanceBasedRelevancy=not whole
        C.state('MapSync','Custom map',whole and 'sent whole' or 'none here')
        -- (the guests who came with the host from the map before; on the player's own machine alone there is no driver)
        local driver=whole and s.world and R.valid(s.world.NetDriver)
        for _,connection in ipairs(driver and R.values(driver.ClientConnections) or {}) do C.net.fast(connection) end
    end
    R.pre(CORE..'RemoveAllProps',function() loaded=true;sync() end)
    R.on('world_end',function() loaded=false;sync() end)
    C.on_session(sync)
    R.on('player_joined',function(ps)
        local pc=whole and R.valid(ps) and R.valid(ps:GetOwner())
        if pc and not pc:IsLocalPlayerController() then C.net.fast(pc.NetConnection) end
    end)

    -- A prop at rest is sent as one that lies still, and after the word of everything taken away (that goes with a
    -- priority of .2 to 1; a prop's own is multiplied by up to 2). A prop the game or a witch wakes is its own again.
    -- (not in Creative: how a prop starts is saved with the map there)
    local PROP='/Game/Blueprints/Props/Bases/B_StaticMeshProp.B_StaticMeshProp_C:'
    local OWN,WAS_AWAKE,WAS_ASLEEP=1,1/16,1/32   -- (the priority also tells how the prop started)
    R.post(PROP..'HandleSleepServer',function(prop)
        if not loaded or prop.NetPriority~=OWN or C.session().is_creative then return end
        prop.NetPriority=prop.StartAwake and WAS_AWAKE or WAS_ASLEEP
        prop.StartAwake=false
    end)
    local function own(prop)
        if prop.NetPriority==WAS_AWAKE then prop.StartAwake=true
        elseif prop.NetPriority~=WAS_ASLEEP then return end
        prop.NetPriority=OWN
    end
    R.post(PROP..'HandleWakeServer',own)
    -- (a witch taking a prop: the game asks how it started before it wakes it)
    R.pre('/Game/Blueprints/Player/Pawns/B_PropPawnPhysics.B_PropPawnPhysics_C:OnRep_ControllingProp',function(body)
        local prop=R.valid(body.ControllingProp)
        if prop then own(prop) end
    end)
end
