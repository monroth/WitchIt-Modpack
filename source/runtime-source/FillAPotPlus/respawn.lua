return function(S)
    local R,C=S.R,S.C
    local pointClass=S.path(S.O,'B_ObjectiveWitchRespawnPoint')
    local attempts={}
    -- The game's respawn points (it picks one of them, and puts the revive totems on them) made of Witch respawns'
    -- points: the map's own, else its level's.
    function S.respawnPoints(rows)
        local gm,points=C.session().gm,{}
        for i,row in ipairs(rows) do
            local p=row.destination.witch
            points[i]=R.native.spawn(pointClass,gm,{X=p.X,Y=p.Y,Z=p.Z,Yaw=row.yaw},function(a)
                a:SetReplicates(true)
                if row.actor then a:SetOwner(row.actor) end
            end)
        end
        return points
    end
    function S.prepareRespawns()
        local s=C.session()
        local points=S.values(s.gm.AllWitchRespawnPoints)
        if #points>0 then return points end
        points=R.find_all(pointClass)
        -- (never the witch starts instead: too predictable, user 11-19)
        if #points==0 then points=S.respawnPoints((S.RP.points())) end
        s.gm.AllWitchRespawnPoints=points
        return points
    end
    S.onMatchHost.pre(S.path(S.O,'B_ObjectiveGameMode','SpawnReviveTotem'),function() S.prepareRespawns() end)
    -- (before the game picks a point: the runtime hooks a call with results so that it always runs)
    S.onMatchHost.pre(S.path(S.O,'B_ObjectiveGameMode','RespawnWitch'),function(gm)
        local points=S.prepareRespawns()
        local attempt={points=points,poses={}}
        attempts[#attempts+1]=attempt
        local safe={}
        for _,point in ipairs(points) do
            local destination=S.ground(point)
            if destination then
                local p,r,scale=point:K2_GetActorLocation(),point:K2_GetActorRotation(),point:GetActorScale3D()
                attempt.poses[#attempt.poses+1]={actor=point,position={X=p.X,Y=p.Y,Z=p.Z},
                    rotation={Pitch=r.Pitch,Yaw=r.Yaw,Roll=r.Roll},scale={X=scale.X,Y=scale.Y,Z=scale.Z},
                    moved=S.distance2(p,destination.witch)>.0001}
                point.RootComponent:SetMobility(2);point:SetActorScale3D({X=1,Y=1,Z=1})
                if attempt.poses[#attempt.poses].moved then
                    point:K2_TeleportTo(destination.witch,{Pitch=0,Yaw=r.Yaw,Roll=0})
                end
                safe[#safe+1]=point
            end
        end
        gm.AllWitchRespawnPoints=safe
        -- The game respawns a witch only at a point no hunter is within 30 m of, and tries again every frame
        -- until there is one: on a small map with the hunters about, never (user 11-21: a witch waited for
        -- minutes). With no such point, a random one: the game is given it 50 m up (clear of every hunter) and
        -- the witch is put down on it right after.
        local hunters=R.find_all('/Game/Blueprints/Player/Pawns/B_Hunter.B_Hunter_C')
        local function free(point)
            local p=point:K2_GetActorLocation()
            for _,h in ipairs(hunters) do if R.valid(h) and S.distance2(p,h:K2_GetActorLocation())<3000*3000 then return false end end   -- (S.distance2 is squared, as the game's VSizeSquared < 9 000 000)
            return true
        end
        local any=false
        for _,point in ipairs(safe) do if free(point) then any=true;break end end
        if not any and #safe>0 then
            local point=safe[math.random(#safe)]
            local p,r=point:K2_GetActorLocation(),point:K2_GetActorRotation()
            attempt.down={position={X=p.X,Y=p.Y,Z=p.Z},rotation={Pitch=0,Yaw=r.Yaw,Roll=0},actor=point}
            point.RootComponent:SetMobility(2);point:K2_TeleportTo({X=p.X,Y=p.Y,Z=p.Z+5000},{Pitch=0,Yaw=r.Yaw,Roll=0})
            gm.AllWitchRespawnPoints={point}
            S.log('Witch respawn: every point has a hunter within 30 m - a random one')
        else
            S.log('Witch respawn: %d of %d points on ground',#safe,#points)
        end
    end)
    S.onMatchHost.post(S.path(S.O,'B_ObjectiveGameMode','RespawnWitch'),function(gm,controller)
        local attempt=table.remove(attempts)
        if attempt.down then
            local d=attempt.down
            d.actor:K2_TeleportTo(d.position,d.rotation)
            local pawn=R.valid(controller) and R.valid(controller:K2_GetPawn())
            if pawn then pawn:K2_TeleportTo(d.position,d.rotation) end
            S.log('Witch respawn: put down at the random point (%s)',pawn and 'done' or 'no witch spawned')
        end
        for _,row in ipairs(attempt.poses) do
            row.actor:SetActorScale3D(row.scale)
            if row.moved then row.actor:K2_TeleportTo(row.position,row.rotation) end
        end
        gm.AllWitchRespawnPoints=attempt.points
    end)
    function S.groundTotem(totem)
        local destination=S.ground(totem)
        if not destination then S.log('Revive totem removed: no safe ground near it');totem:SetActorEnableCollision(false);totem:K2_DestroyActor();return false end
        totem.RootComponent:SetMobility(2);totem:SetActorScale3D({X=1,Y=1,Z=1})
        totem:K2_TeleportTo(destination.marker,{Pitch=0,Yaw=totem:K2_GetActorRotation().Yaw,Roll=0})
        return true
    end
    -- A test (user 17.12: "if something is missing - make a debug command"): alone in a Fill a Pot+ match you host,
    -- your witch comes back at a respawn point as after dying - the game's own RespawnWitch, through the choice of
    -- points above. Not with anyone else in the match: no player can bring himself back.
    -- (the tests' one condition: the host of a Fill a Pot+ match, alone in it; why not, or nil)
    function S.testRefused()
        local s=C.session()
        if not (S.host() and R.valid(s.gm) and R.valid(s.pc)) then return 'only the host of a Fill a Pot+ match' end
        if #S.players()~=1 then return ('only alone in the match (%d players)'):format(#S.players()) end
    end
    R.key('fap.test_respawn','Ctrl+F9',function()
        local s=C.session()
        local why=S.testRefused()
        if why then return S.log('Test respawn: %s',why) end
        S.log('Test respawn asked')
        -- (the game's RespawnWitch(controller, health from the player state, out success) spawns a new witch and
        -- possesses it; the one left is taken away)
        local old,out=R.valid(s.pc:K2_GetPawn()),{}
        s.gm:RespawnWitch(s.pc,true,out)
        local new=R.valid(s.pc:K2_GetPawn())
        if old and new and old:GetAddress()~=new:GetAddress() then old:K2_DestroyActor() end
        S.log('Test respawn: %s',new and old and new:GetAddress()~=old:GetAddress() and 'a new witch' or 'no new witch')
    end,{label='Test respawn',tip='Alone in a Fill a Pot+ match you host: your witch comes back at a respawn point, as after dying',
        places={'monroth.fap'}})
    R.on('world_end',function() attempts={} end)
end
