-- Match Rules ++: extra match rules, and rules as a code. Rules apply only after an
-- explicit selection; opening a page only reads them.
local dir=debug.getinfo(1,'S').source:match('^@(.+[\\/])')
return function(R,C,U)
    local schema=dofile(dir..'schema.lua')
    local D=dofile(dir..'document.lua')(R,schema,C.report.crc32)
    local RK=assert(R.packages.RulesKit,'Match Rules ++ needs RulesKit')
    local M={R=R,C=C,U=U,RK=RK,schema=schema,doc=D}
    -- An ability a mod registered has rules of the game too: a group named by its class path (its skill type is
    -- this machine's only: it follows the order the mods register in - review 11-22 A7, kept rules of one ability
    -- would land on another), with the rows of its base its own type drives (Core's: the others its class reads
    -- from the parent's row - review B5, sliders that changed nothing), saved, shared and shown like the game's.
    C.abilities.on_register(function(spec,kind)
        local base=assert(D.byType('skills',spec.base),'no skill type to start from')
        local own,rows={},{}
        for _,name in ipairs(C.abilities.own(spec)) do own[name]=true end
        for _,row in ipairs(base.rows) do if own[row.name:lower()] then rows[#rows+1]=row end end
        local group={category='skills',id=spec.class,type=kind,label=spec.name,rows=rows,mod=true}
        schema.groups[#schema.groups+1]=group
        D.add_group(group)
    end)
    -- The game's rules of a group now (nil: an ability whose class is not loaded yet).
    function M.params(group)
        if group.property then return C.subsystem(group.category)[group.property] end
        return C.abilities.params(group.type)
    end
    M.PKG='MatchRulesPlusPlus'
    M.CORE='/Game/Blueprints/Core/'
    M.RULEUI='/Game/UserInterface/Play/GameRules/'
    M.TABS=M.RULEUI..'WB_GameRulesTabs.WB_GameRulesTabs_C'
    M.PROP='/Game/Blueprints/Props/Bases/B_StaticMeshProp.B_StaticMeshProp_C'
    M.PAWN='/Game/Blueprints/Player/Pawns/'
    M.CREATIVE='/Game/Blueprints/Gamemodes/CreativeMode/'
    local settings=R.settings(M.PKG,{name='My-rules'})
    M.settings=settings
    function M.persist() R.save_settings(M.PKG) end
    -- State shared by the modules below.
    M.hostView=nil       -- a guest's copy of the host's published rules
    M.filling=false      -- native rule pages are being painted by code, not edited

    -- Scope: Match Rules ++'s extra rules and its hooks on native rules and gameplay never touch a
    -- vanilla session (M.hooks); the rules of the game are exchanged there too (user 11-16: views,
    -- codes and offers; the extra rules stay off).
    M.hooks=C.scoped(function(s) return s.mode~='vanilla' end)
    -- A modded session's guests play its rules: they need this mod as the host has it.
    C.mods.require(function() return true end)
    function M.editable() return C.owns() end
    -- Where the game edits rules during play (a Tweakable match, a Creative play test with
    -- live editing), the host's changes apply at once; anywhere else from the next match.
    function M.live()
        local s=C.session()
        return s.role=='host' and s.mode~='vanilla' and M.playing() and s.gm.IsLiveRuleEditingAllowed==true
    end
    function M.playing()
        local s=C.session()
        return not s.is_creative or s.is_playtest
    end
    -- The options the rules screen edits. In a match: the next match's. In the main menu:
    -- the Custom Match screen's own options object, which hosting copies into the match
    -- (the same object Fill a Pot+ marks as Plus).
    local customMatch='/Game/UserInterface/Play/WB_Custommatch.WB_Custommatch_C'
    function M.nextOptions()
        local gi=C.session().gi
        if gi.IsCurrentlyInMatch then return gi.NextMatchOptions end
        local menu=R.find(customMatch)
        return menu and menu.NextMatchOptions or gi.CustomMatchOptions
    end
    function M.ownerAllowed(pawn)
        local s=C.session()
        return M.extrasHost() or C.guest(s) and s.mode~='vanilla' and M.playing() and pawn:IsLocallyControlled()
    end
    -- This mod's extra rules (RulesKit's): those changed from the game's own, in force here.
    -- (asked every tick by every pawn: made again only when the rules or the session changed)
    local extras,extrasKey
    RK.on_change(function(pkg) if pkg==M.PKG then extras=nil end end)
    R.on('world_end',function() extras=nil end)
    function M.extras()
        local s=C.session()
        local playing=s.role~='offline' and s.mode~='vanilla' and M.playing()
        local key=s.role..'|'..s.mode..'|'..tostring(playing)
        if extras and key==extrasKey then return extras end
        local out={}
        C.state(M.PKG,'Extra rules',playing and 'in force where they differ from the game\'s' or 'off - '..(s.role=='offline' and 'not in a session' or s.mode=='vanilla' and 'a vanilla session' or 'the creative editor is not in a playtest'))
        if playing then
            for _,spec in ipairs(RK.specs(M.PKG)) do
                local value=RK.get(M.PKG,spec.key)
                if value~=spec.initial then out[spec.key]=value end
            end
        end
        extras,extrasKey=out,key
        return out
    end
    -- The host applies the extra rules; each player's own pawn takes them on its machine too.
    function M.extrasHost()
        local s=C.session()
        return s.role=='host' and s.mode~='vanilla' and M.playing()
    end

    function M.library(name) return StaticFindObject('/Script/Engine.Default__'..name) end
    function M.pathOf(value) return value:GetFullName():match('(%S+)$') end
    local names={B_ObjectiveGameMode_C='Fill a Pot',B_HideAndSeekGameMode_C='Hide and Seek',B_SeekGameMode_C='Hide and Seek',
        B_MobificationGameMode_C='Mobification',IsListed='Available',IsLIsted='Available',IsEnabled='Enabled',
        GlobalMatchParameters='General',HunterMatchParameters='Hunters',WitchMatchParameters='Witches',
        HealAmmount='Healing',ManaRegenMultiplicator='Mana regeneration',MoveOrDamage='Move or take damage',
        PowerBall='Power ball',FlyingEye='Flying eye',JumpScare='Jump scare',IsInMatch='In match',Scale='Size',
        Pitch='Sound pitch',VoicePitch='Voice pitch',AirControl='Air control',GravityScale='Gravity',
        OverHealReductionMultiplier='Overheal decay',ExtraSpeedMultiplier='Prop speed',LastProps='Recent props'}
    function M.label(name)
        local words=name:gsub('^B_',''):gsub('GameMode_C$',''):gsub('(%l)(%u)','%1 %2'):gsub('_',' '):lower()
        return names[name] or words:sub(1,1):upper()..words:sub(2)
    end
    -- Error text for players: the assertion message without its source position.
    function M.problem(why)
        local message=tostring(why):gsub('^.-:%d+:%s*','')
        if message:find('attempt to',1,true) then return 'The preset contains invalid rules.' end
        return message
    end
    -- The extra rules are this mod's rules in RulesKit, on the game's pages where their kind is.
    local pages={GlobalSliderList='general',HunterSliderList='hunters',WitchSliderList='witches'}
    local rules={}
    for _,spec in ipairs(schema.extras) do
        local page=pages[spec.place] or type(spec.place)=='number' and 'skill:'..spec.place or spec.place
        rules[#rules+1]={key=spec.key,label=spec.label,kind=spec.kind=='bool' and 'bool' or 'number',initial=spec.initial,
            min=spec.min,max=spec.max,step=spec.step,integer=spec.integer,sliderMin=spec.sliderMin,sliderMax=spec.sliderMax,infinite=spec.infinite,page=page,help=spec.help}
    end
    RK.declare(M.PKG,rules)
    for _,name in ipairs({'effects','decoys','pages','sharing','tab','marks'}) do dofile(dir..name..'.lua')(M) end
    -- Extra lives are Witch respawns' to give: it asks how many are in force.
    local lives=assert(R.packages.WitchRespawns,'Match Rules ++ needs Witch respawns').lives
    lives.set_extra(function() return M.extras().extraLives or 0 end)
    RK.on_change(function(pkg)
        if pkg~=M.PKG then return end
        if M.refreshEffects then M.refreshEffects() end
        lives.changed()
    end)
    -- take_offers(fn): fn(name, doc) answers yes or no for each guest's offer that can be staged; yes: Match Rules ++
    -- applies it as the host's Accept does. One taker.
    return {clean=D.clean,encode=D.encode,decode=D.decode,capture=M.capture,stage=M.stage,schema=schema.groups,
        take_offers=function(fn) M.taker=fn end}
end
