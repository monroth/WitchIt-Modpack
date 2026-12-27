-- Main menu, each player's own: which of the game's menu scenes stands behind the main menu, and which of the game's
-- melodies plays there (settings: Mods). Left alone, both are the game's: its scene of the season with that scene's
-- melody.
return function(R,C,U)
    local MANAGER='/Game/Blueprints/UserInterface/B_MenuUIManager.B_MenuUIManager_C:'
    local MAIN,TITLE=1,13   -- (EMenuState: the main menu itself, the title at the game's start)
    local GAME='game'
    local settings=R.settings('MainMenu',{scene=GAME,music=GAME})
    local function change(key,after) return function(value) settings[key]=value;R.save_settings('MainMenu');after() end end

    -- The scene is a level: on every way to the main menu the game names its choice to its menu manager, which opens the
    -- one it is named. A scene chosen in the main menu's settings comes as the player leaves them (in a match, on the
    -- way back); past the title, once the main menu stands: the game ends its title only in the level it began in - in
    -- another one it would begin again, the player logged out.
    local coming=false
    R.pre(MANAGER..'ChangeMenuAndOpenMenuMap',function(manager)
        coming=settings.scene~=GAME and manager.CurrentMenuState==TITLE
        if settings.scene~=GAME then manager.MenuMap=coming and C.level(C.session().world) or settings.scene end
    end)
    R.post(MANAGER..'ChangeMenu',function(manager)
        if coming and manager.CurrentMenuState==MAIN then manager:ShowMainMenu() end
    end)

    -- The melody: a scene has the game's music player, which plays what it is told to at its next frame; the winter
    -- scene has a sound in the level instead. (Of the game's melodies only SC_WitchHuntTheme is not offered: a
    -- gramophone's, heard only next to it.)
    local MUSIC='/Game/Sounds/Music/'
    local play,melody   -- (in a menu scene: what plays there, and the scene's own melody)
    local function path(sound) sound=R.valid(sound);return sound and sound:GetFullName():match(' (.+)$') or '' end
    local function sing()
        local tell=play
        if not tell then return end
        local wanted=settings.music
        R.on_asset(wanted==GAME and melody or MUSIC..wanted..'.'..wanted,function(cue)
            if cue and tell==play and wanted==settings.music then tell(cue) end
        end)
    end
    local function enter(world)
        local gi=C.session().gi
        local manager=gi and R.valid(gi.MenuUIManager)
        if not manager or C.level(world)~=R.text(manager.MenuMap) then return end
        local player=R.find('/Game/Blueprints/Music/B_MusicPlayer.B_MusicPlayer_C')
        if player then
            melody=path(player.IsMenuMusic and player.MenuSong or player.SeekMusic)
            play=function(cue) player.MenuSong=cue;player.SeekMusic=cue end
        else
            for _,actor in ipairs(R.find_all('/Script/Engine.AmbientSound')) do
                local sound=path(actor.AudioComponent.Sound)
                if sound:sub(1,#MUSIC)==MUSIC then melody=sound;play=function(cue) actor.AudioComponent:SetSound(cue) end end
            end
        end
        if settings.music~=GAME then sing() end
    end
    R.on('world_begin',enter)
    R.on('world_end',function() play=nil end)
    local world=R.local_player()   -- (the game is at its first scene before the mods are)
    if world then enter(world) end

    R.options(function(rows)
        local function choice(names)
            local options={{label='Default',value=GAME}}
            for _,name in ipairs(names) do options[#options+1]={label=name[1],value=name[2]} end
            return options
        end
        return {(U.combo(rows,{label='Background',value=settings.scene,default=GAME,on_change=change('scene',function() coming=true end),
                tooltip='The scene behind the main menu; it changes as you leave the settings. Default is the one the game shows now.',
                options=choice{{'Beach','IslandMenuMap'},{'Chummy Potato','ChummyMenuMap'},{'Dreamland','DreamlandMenuMap'},
                    {'Graveyard','GraveyardMenuMap'},{'Lantern town','MenuMap'},{'Mystic Sands','DesertMenuMap'},
                    {'Pirate ship','PirateMenuMap'},{'Spring town','SpringTownMenuMap'},{'Theatre','TheaterMenuMap'},
                    {'Winterdream','WinterDreamMenuMap'},{'Witch forest','WitchForestMenuMap'}}})),
            (U.combo(rows,{label='Music',value=settings.music,default=GAME,on_change=change('music',sing),
                tooltip='The melody of the main menu. Default is the background\'s own.',
                options=choice{{'Main theme','SC_MainTheme'},{'Chummy Potato','SC_ChummyPotatoTheme'},{'Chummy autumn','SC_ChummyPotatoTheme-JH'},
                    {'Chummy summer','SC_ChummyPotatoTheme-Summer'},{'Dreamland','SC_DreamlandTheme'},
                    {'Fiskersted','SC_FiskerstedTheme'},{'Graveyard','SC_GraveyardTheme'},{'Island hiding','SC_IslandHideTheme'},
                    {'Island hunting','SC_IslandSeekTheme'},{'Library','SC_LibraryTheme'},{'Morgenstund','SC_MorgenstundTheme'},
                    {'Mystic Sands','SC_DesertTheme'},{'Pirate cave','SC_PirateThemeAmbient'},{'Pirates','SC_PirateTheme'},
                    {'Theatre','SC_TwinMaskTheatreTheme'},{'Winterdream','SC_WinterdreamFestivalTheme'},
                    {'Witch forest','SC_WitchForest'},{'Wizard tower','SC_WizardTowerTheme'}}}))}
    end)
end
