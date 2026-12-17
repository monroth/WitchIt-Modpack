-- Starting cameras by markers (user 12-14): a block placed and turned where the map's first view is to look
-- from, for hunters, witches or everyone (the default). Several on one map: which one is used is not defined
-- (the map's author keeps one per side). Saved as the block record `monroth.camera` (version 1), as JSON
--   {"kind":"camera","team":"all"|"hunters"|"witches"}
-- The view is the block's place and turn (pitch and yaw). In the editor, "Set to my view" puts the block where
-- the editor's camera is, turned as it looks.
return function(R,C,MM)
    local ID,VERSION='monroth.camera',1
    local TEAMS={'all','hunters','witches'}
    local LABELS={'Everyone','Hunters','Witches'}
    local index={};for i,team in ipairs(TEAMS) do index[team]=i end
    R.packages.MapKit.module(ID,{})
    -- (the look's mesh takes a colour: one, as no panel changes it)
    local COLOUR={R=1,G=1,B=1,A=1}
    local function info(team) return {kind='camera',team=index[team] and team or 'all',colour=COLOUR} end
    MM.record({id=ID,version=VERSION,
        decode=function(data)
            local d=R.json.decode(data)
            if type(d)=='table' and d.kind=='camera' then return info(d.team) end
        end,
        encode=function(i) return R.json.encode({kind='camera',team=i.team}) end})

    -- The look: the game's camera prop, turned as the block, and whom it is for.
    local function look(actor,i,L)
        L.mesh('/Game/Props/Desert/SM_Camera.SM_Camera')
        L.label('Starting camera: '..LABELS[index[i.team]],{R=1,G=1,B=1,A=1})
    end
    local panel={fields=function(P)
        local first=P.first
        -- (one row: the edit screen's column keeps its height, a second row went under its edge - live VM2 17.12)
        local row=P.native('HorizontalBox',P.content)
        P.choice('For',LABELS,index[first.team],function(i)
            local team=TEAMS[i]
            if team and team~=first.team then P.change('team',team) end
        end,row,296)
        P.space(row,6)
        -- The block where the editor's camera is, turned as it looks (one undo step, the game's own move).
        P.button(row,'Set to my view',144,function()
            local pc=C.session().pc
            local manager=pc.PlayerCameraManager
            local at,turn=manager:GetCameraLocation(),manager:GetCameraRotation()
            local W=R.packages.WorldKit
            W.undo.begin('Starting camera to my view')
            for _,row in ipairs(P.selected) do
                W.move(pc,row.actor,{X=at.X,Y=at.Y,Z=at.Z},{Pitch=turn.Pitch,Yaw=turn.Yaw,Roll=0})
            end
            W.undo.finish()
            R.log('BaseWorldPlus','Starting camera set to the editor view (%.0f, %.0f, %.0f; pitch %.1f, yaw %.1f)',at.X,at.Y,at.Z,turn.Pitch,turn.Yaw)
        end)
    end}
    MM.kind({name='camera',code=12,record=ID,carriers={MM.GREEN_SCREEN},title='Starting camera',
        description='The first view of the map looks from here, as this block is turned. Select to choose for whom, or to set it to your view.',
        icon='/Game/UserInterface/CreativeMode/CollectionUtilityIconWitchStart.CollectionUtilityIconWitchStart',
        tint={R=1,G=1,B=1,A=1},defaults=function(i) return info(i.team) end,look=look,panel=panel})

    -- For whom a starting camera of the level looks: the first one for this side ('hunter' or 'witch',
    -- Core's C.side) or for everyone - {location, rotation} - or nil.
    local function view(side)
        local want=side=='hunter' and 'hunters' or side=='witch' and 'witches' or nil
        for _,row in ipairs(MM.markers(ID)) do
            if row.info.team=='all' or row.info.team==want then
                local r=row.actor:K2_GetActorRotation()
                return {location=row.position,rotation={Pitch=r.Pitch,Yaw=r.Yaw,Roll=0}}
            end
        end
    end
    -- The view (user 12-14): while this machine's player has no control - choosing a side, Ready, abilities, before
    -- the game makes them a spectator or spawns them - they look from the starting camera of their side. A pawn ends
    -- it: possessing one the game looks from it again. Every machine's own camera actor, out of the match's sight.
    local camera
    local function apply()
        local s=C.session()
        if s.mode=='vanilla' or s.mode=='none' or s.is_creative or not R.valid(s.pc) or R.valid(s.pc:K2_GetPawn()) then return end
        local v=view(C.side(s.pc.PlayerState))
        C.state('BaseWorldPlus','Starting camera',v and 'looking from it - no control yet' or 'none for this side on this map')
        if not v then return end
        local at,turn=v.location,v.rotation
        if not R.valid(camera) then
            camera=R.native.spawn_local(R.asset('/Script/Engine.CameraActor'),s.pc,{X=at.X,Y=at.Y,Z=at.Z,Yaw=turn.Yaw,Pitch=turn.Pitch})
        else camera:K2_SetActorLocationAndRotation(at,turn,false,{},true) end
        local target=R.valid(s.pc:GetViewTarget())
        if R.valid(camera) and not (target and target:GetAddress()==camera:GetAddress()) then s.pc:SetViewTargetWithBlend(camera,0,0,0,false) end
    end
    -- (asked as the map's markers arrive, as the session and the side change, and as the game sets a view)
    MM.on_arrival(function(_,_,def) if def.record==ID then apply() end end)
    R.on('layout_loaded',apply)
    C.on_session(apply)
    R.post('/Game/Blueprints/Core/B_GameState.B_GameState_C:OnPlayerChangedTeamMulti',apply)
    R.post('/Script/Engine.PlayerController:ClientSetViewTarget',apply)
    R.on('world_end',function() camera=nil end)
    return {ID=ID,view=view}
end
