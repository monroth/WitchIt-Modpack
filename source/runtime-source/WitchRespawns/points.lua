-- Where a witch may come back after she dies. A map's points are its markers, shown in the editor as a ghost
-- of a witch on the ground she would stand on; a map without markers has its level's (defaults.lua).
-- The markers are MapMarkers kinds saved as the block record `monroth.respawn` (version 1), as
-- JSON {"kind":"respawn"}; a map with them needs this library, not a mode (user 12-14: a map with
-- respawn points must not need Fill a Pot+).
local dir=debug.getinfo(1,'S').source:match('^@(.+[\\/])')
return function(R,C,MM,defaults)
    local ID,VERSION='monroth.respawn',1
    local choose=dofile(dir..'choose.lua')
    local O='/Game/Blueprints/Gamemodes/ObjectiveMode/'
    local WITCH=O..'B_ObjectiveWitch.B_ObjectiveWitch_C'
    local CAT='/Game/ObjectiveModeContent/SM_ReviveCatSoft.SM_ReviveCatSoft'
    local DECAL='/Game/ObjectiveModeContent/M_SmallCauldronDecal.M_SmallCauldronDecal'
    local BODY='/Game/Characters/Witch/SK_WitchDefault.SK_WitchDefault'
    local GHOST='/Engine/EngineDebugMaterials/M_SimpleUnlitTranslucent.M_SimpleUnlitTranslucent'
    R.assets({WITCH,CAT,DECAL,BODY,GHOST})   -- (only Fill a Pot itself has some of them in memory)
    local function WorldKit() return R.packages.WorldKit end
    R.packages.MapKit.module(ID,{})
    MM.record({id=ID,version=VERSION,
        decode=function(data)
            local d=R.json.decode(data)
            if type(d)=='table' and d.kind=='respawn' then return {kind='respawn'} end
        end,
        encode=function() return R.json.encode({kind='respawn'}) end})

    local ghosts={}
    local function vec(x,y,z) return {X=x,Y=y,Z=z} end
    -- A transform at point, turned as the actor (or by yaw / pitch).
    local function transform(actor,point,scale,yaw,pitch)
        local t=actor:GetTransform()
        local y,p=math.rad(yaw or actor:K2_GetActorRotation().Yaw)/2,math.rad(pitch or 0)/2
        t.Translation=point;t.Scale3D=scale or vec(1,1,1)
        t.Rotation={X=math.sin(p)*math.sin(y),Y=-math.sin(p)*math.cos(y),Z=math.cos(p)*math.sin(y),W=math.cos(p)*math.cos(y)}
        return t
    end
    -- The witch's capsule (radius, half height) at the match's player size, and that size. (actor: any of the world)
    local function capsule(actor)
        local witch=R.asset(WITCH):GetCDO()
        local m=C.subsystem('match',actor).WitchMatchParameters.PlayerSizeMultiplier
        return witch.CapsuleComponent:GetScaledCapsuleRadius()*m,
            witch.CapsuleComponent:GetScaledCapsuleHalfHeight()*m,m
    end
    -- Safe ground for a witch at a place, or near it (three rings of eight places 64 cm apart):
    -- {ground, marker (80 cm above it), witch (her capsule's centre)}, or nil; also the ground under the
    -- place itself, the capsule's half height and the player size. actor: the one that stands there, not in her
    -- way itself (for a bare place, any actor of the world).
    local function stand(anchor,actor)
        local radius,height,m=capsule(actor)
        local source
        local function probe(a,b,r,h) return R.native.capsule_probe(actor,actor,a,b,r,h) end
        local function at(x,y)
            for _,up in ipairs({16,48,96,128}) do
                local hit=probe(vec(x,y,anchor.Z+up),vec(x,y,anchor.Z-128),1,1)
                if hit.blocked and not hit.penetrating then
                    local g=hit.position
                    if hit.normal.Z<.7 or math.abs(g.Z-anchor.Z)>128 then return end
                    if x==anchor.X and y==anchor.Y then source=g end
                    local center=vec(x,y,g.Z+height+2)
                    local clear=probe(center,vec(x,y,center.Z+.01),radius+2,height)
                    local foot=vec(x,y,g.Z+radius+4)
                    if not clear.blocked and not probe(foot,vec(x,y,foot.Z+.01),radius+2,radius+2).blocked then
                        return {ground=vec(x,y,g.Z),marker=vec(x,y,g.Z+80),witch=center}
                    end
                    return
                elseif not hit.blocked then return end
            end
        end
        local result=at(anchor.X,anchor.Y)
        if not result then
            for ring=1,3 do
                for i=0,7 do
                    local a=i*math.pi/4
                    result=at(anchor.X+ring*64*math.cos(a),anchor.Y+ring*64*math.sin(a))
                    if result then return result,source,height,m end
                end
            end
        end
        return result,source,height,m
    end
    local function ground(actor) return stand(actor:K2_GetActorLocation(),actor) end
    local function clearGhost(actor)
        local key=actor:GetAddress()
        for _,component in ipairs(ghosts[key] or {}) do component:K2_DestroyComponent(actor) end
        ghosts[key]=nil
    end
    -- The marker's look: a ghost witch, green where she can stand, red where she cannot, and a line to
    -- where she is moved when that is not the marker's own place.
    local function ghost(actor)
        local key=actor:GetAddress()
        clearGhost(actor)
        local list={};ghosts[key]=list
        local destination,source,height,m=ground(actor)
        local anchor=actor:K2_GetActorLocation()
        local floor=source or vec(anchor.X,anchor.Y,anchor.Z-80)
        local center=destination and destination.witch or vec(floor.X,floor.Y,floor.Z+height+2)
        local c=destination and {R=0,G=1,B=0,A=.3} or {R=1,G=0,B=0,A=.3}
        local material=R.asset(GHOST)
        local yaw=actor:K2_GetActorRotation().Yaw
        local function component(class,point,scale,angle,pitch)
            local part=actor:AddComponentByClass(R.asset('/Script/Engine.'..class),true,
                transform(actor,point,scale,angle,pitch),false)
            list[#list+1]=part
            part:SetMobility(2);part:SetComponentTickEnabled(false)
            if actor.IsPreview then part:K2_AttachToComponent(actor.RootComponent,FName('None'),1,1,1,false)
            else part:SetAbsolute(true,true,true) end
            part:SetVisibility(true,false);part:SetHiddenInGame(false,false)
            return part
        end
        local function tint(part)
            part:SetCollisionEnabled(0);part:SetGenerateOverlapEvents(false);part:SetCastShadow(false)
            WorldKit().paint(part,c,{material=material})
        end
        local cat=component('StaticMeshComponent',floor,vec(.25,.25,.25),yaw+180)
        cat:SetStaticMesh(R.asset(CAT));tint(cat)
        local decal=component('DecalComponent',floor,nil,yaw,-90)
        decal.DecalSize=vec(60,128,128)
        WorldKit().decal(decal,R.asset(DECAL),c,{scalars={Fill=1}})
        local a=math.rad(yaw)
        local feet=vec(center.X-10*m*math.cos(a),center.Y-10*m*math.sin(a),center.Z-93*m)
        local witch=component('SkeletalMeshComponent',feet,vec(m,m,m))
        witch:SetSkinnedAssetAndUpdate(R.asset(BODY),true)
        witch:SetAnimationMode(1,true);witch.bPauseAnims=true;tint(witch)
        -- What a click on a placed point meets (the editor's object trace); the aiming preview has
        -- none, or the cursor's ray would meet the preview itself and pull it to the camera.
        if not actor.IsPreview then
            local box=component('BoxComponent',vec(floor.X,floor.Y,floor.Z+40))
            box:SetBoxExtent(vec(32,32,40),false);box:SetCollisionObjectType(0)
            box:SetCollisionResponseToAllChannels(0);box:SetCollisionEnabled(1);box:SetVisibility(false,false)
        end
        -- The line from the placed point to where the witch is moved: only a moved point has one.
        local dx,dy=center.X-anchor.X,center.Y-anchor.Y
        if destination and dx*dx+dy*dy>.01 then
            local horizontal=math.sqrt(dx*dx+dy*dy)
            local dz=destination.ground.Z-floor.Z
            local length=math.sqrt(horizontal^2+dz^2)
            local line=component('StaticMeshComponent',vec((anchor.X+center.X)/2,(anchor.Y+center.Y)/2,
                (floor.Z+destination.ground.Z)/2+2),vec(length/100,.01,.01),
                math.deg(math.atan(dy,dx)),math.deg(math.atan(dz,horizontal)))
            line:SetStaticMesh(R.asset('/Engine/BasicShapes/Cube.Cube'));tint(line)
        end
    end
    R.on('actor_end',function(actor) ghosts[actor:GetAddress()]=nil end)
    R.on('world_end',function() ghosts={} end)

    local function markers() return MM.markers(ID) end
    -- The points a level has without markers (its path or name), or nil.
    local function known(level) return level and defaults[level:match('([^/\\]+)$'):lower()] end
    -- The map's points a witch can stand at: {destination (ground()), yaw, actor (its marker; nil: the level's)};
    -- how many she cannot; whether they are the level's.
    local function points()
        local rows=markers()
        local own,safe,unsafe=#rows>0,{},0
        if own then for _,row in ipairs(rows) do row.destination,row.yaw=ground(row.actor),row.actor:K2_GetActorRotation().Yaw end
        else
            local s=C.session()
            for i,p in ipairs(known(C.level(s.world)) or {}) do rows[i]={destination=stand(vec(p[1],p[2],p[3]),s.gs),yaw=p[4]} end
        end
        for _,row in ipairs(rows) do
            if row.destination then safe[#safe+1]=row else unsafe=unsafe+1 end
        end
        return safe,unsafe,not own
    end
    local function explanation()
        local safe,unsafe,level=points()
        local lines={}
        if unsafe>0 and not level then lines[#lines+1]='Map warning: '..unsafe..' witch respawn point(s) with no safe position (red).' end
        lines[#lines+1]=level and #safe>0 and 'This map has no witch respawn points: it uses the '..#safe..' of its level. Place one to use only your own.'
            or 'Witch respawn points: '..#safe..'.'
        return 'Map check',table.concat(lines,'\n')
    end
    -- The block placed is MapMarkers' green screen; rune stones of older maps stay points. Prefab code 2:
    -- the code the point had as Fill a Pot+'s marker, so prefabs saved with points keep them.
    MM.kind({name='respawn',code=2,record=ID,carriers={MM.GREEN_SCREEN,MM.RUNE_STONE},title='Witch respawn point',
        description='Place on the ground: the ghost shows where a witch comes back (green: she can stand there). Keep ordinary player starts for match start.',
        icon='/Game/UserInterface/CreativeMode/CollectionUtilityIconWitchStart.CollectionUtilityIconWitchStart',
        defaults=function(info) return info end,together=true,panel={check=explanation},look=function(actor) ghost(actor) end,cleared=clearGhost})

    local function place(p,yaw) return {X=p.X,Y=p.Y,Z=p.Z,Yaw=yaw} end
    -- Where the witches of this match may come back ({X, Y, Z, Yaw}, her capsule's centre), and what those places
    -- are: a Fill a Pot match's respawn points, else the map's points, else where witches start.
    local function places()
        local s,out=C.session(),{}
        local native=R.valid(s.gm) and s.gm:IsA(O..'B_ObjectiveGameMode.B_ObjectiveGameMode_C') and R.values(s.gm.AllWitchRespawnPoints) or {}
        for _,point in ipairs(native) do
            local at=ground(point)
            if at then out[#out+1]=place(at.witch,point:K2_GetActorRotation().Yaw) end
        end
        if #out>0 then return out,'respawn point' end
        local rows,_,level=points()
        for i,row in ipairs(rows) do out[i]=place(row.destination.witch,row.yaw) end
        if #out>0 then return out,level and 'respawn point of the level' or 'respawn point' end
        for i,start in ipairs(C.starts('witch')) do out[i]=place(start:K2_GetActorLocation(),start:K2_GetActorRotation().Yaw) end
        return out,'witch start'
    end
    -- One of the places for a witch now at `from`: a random one no hunter is within `safe` metres of, else the
    -- farthest from the hunters; never her nearest nor one closer than `travel` metres while there are others
    -- (choose.lua). nil: the map has none. Also what it is, for the log.
    local function pick(from,safe,travel)
        local list,kind=places()
        local hunters={}
        for _,ps in ipairs(R.values(C.session().gs.PlayerArray)) do
            local pawn=C.side(ps)=='hunter' and not C.dead(ps) and R.valid(ps.PawnPrivate)
            if pawn then hunters[#hunters+1]=pawn:K2_GetActorLocation() end
        end
        local i,why=choose(list,hunters,from,safe,travel)
        if i then return list[i],('%s %d of %d (%s)'):format(kind,i,#list,why) end
    end

    -- For the mods that bring a witch back: the record's id, the map's markers, its points, whether a level has its
    -- own, the safe ground at any actor (a revive totem too), a transform at a point, and a place for a witch.
    return {ID=ID,markers=markers,points=points,known=known,ground=ground,transform=transform,pick=pick}
end
