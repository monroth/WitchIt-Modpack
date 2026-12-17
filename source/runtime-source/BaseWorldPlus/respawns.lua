-- Witch respawn points by markers: a point stands where a witch may come back after she dies, shown in
-- the editor as a ghost of a witch on the ground she would stand on. The points only stand on the map;
-- a mode that respawns witches (Fill a Pot+) asks for them here and makes the game's respawn points of
-- them. The markers are MapMarkers kinds saved as the block record `monroth.respawn` (version 1), as
-- JSON {"kind":"respawn"}; a map with them needs World edits, not the mode (user 12-14: a map with
-- respawn points must not need Fill a Pot+).
return function(R,C,MM)
    local ID,VERSION='monroth.respawn',1
    local O='/Game/Blueprints/Gamemodes/ObjectiveMode/'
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
    -- The witch's capsule (radius, half height) at the match's player size, and that size.
    local function capsule(actor)
        local witch=R.asset(O..'B_ObjectiveWitch.B_ObjectiveWitch_C'):GetCDO()
        local m=C.subsystem('match',actor).WitchMatchParameters.PlayerSizeMultiplier
        return witch.CapsuleComponent:GetScaledCapsuleRadius()*m,
            witch.CapsuleComponent:GetScaledCapsuleHalfHeight()*m,m
    end
    -- Safe ground for a witch at the actor, or near it (three rings of eight places 64 cm apart):
    -- {ground, marker (80 cm above it), witch (her capsule's centre)}, or nil; also the ground under the
    -- actor itself, the capsule's half height and the player size.
    local function ground(actor)
        local anchor=actor:K2_GetActorLocation()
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
        local material=R.asset('/Engine/EngineDebugMaterials/M_SimpleUnlitTranslucent.M_SimpleUnlitTranslucent')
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
        cat:SetStaticMesh(R.asset('/Game/ObjectiveModeContent/SM_ReviveCatSoft.SM_ReviveCatSoft'));tint(cat)
        local decal=component('DecalComponent',floor,nil,yaw,-90)
        decal.DecalSize=vec(60,128,128)
        WorldKit().decal(decal,R.asset('/Game/ObjectiveModeContent/M_SmallCauldronDecal.M_SmallCauldronDecal'),c,{scalars={Fill=1}})
        local a=math.rad(yaw)
        local feet=vec(center.X-10*m*math.cos(a),center.Y-10*m*math.sin(a),center.Z-93*m)
        local witch=component('SkeletalMeshComponent',feet,vec(m,m,m))
        witch:SetSkinnedAssetAndUpdate(R.asset('/Game/Characters/Witch/SK_WitchDefault.SK_WitchDefault'),true)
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
    -- The level's points: those a witch can stand at (row.destination: ground()) and how many cannot.
    local function points()
        local safe,unsafe={},0
        for _,row in ipairs(markers()) do
            row.destination=ground(row.actor)
            if row.destination then safe[#safe+1]=row else unsafe=unsafe+1 end
        end
        return safe,unsafe
    end
    local function explanation()
        local safe,unsafe=points()
        local lines={}
        if unsafe>0 then lines[#lines+1]='Map warning: '..unsafe..' witch respawn point(s) with no safe position (red).' end
        lines[#lines+1]='Witch respawn points: '..#safe..'.'
        return 'Map check',table.concat(lines,'\n')
    end
    -- The block placed is MapMarkers' green screen; rune stones of older maps stay points. Prefab code 2:
    -- the code the point had as Fill a Pot+'s marker, so prefabs saved with points keep them.
    MM.kind({name='respawn',code=2,record=ID,carriers={MM.GREEN_SCREEN,MM.RUNE_STONE},title='Witch respawn point',
        description='Place on the ground: the ghost shows where a witch comes back (green: she can stand there). Keep ordinary player starts for match start.',
        icon='/Game/UserInterface/CreativeMode/CollectionUtilityIconWitchStart.CollectionUtilityIconWitchStart',
        together=true,panel={check=explanation},look=function(actor) ghost(actor) end,cleared=clearGhost})

    -- For modes that respawn witches: the record id, the markers, their safe points, the safe ground at
    -- any actor (a revive totem too) and a transform at a point.
    return {ID=ID,markers=markers,points=points,ground=ground,transform=transform}
end
