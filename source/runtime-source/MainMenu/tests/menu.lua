-- The main menu's scene and melody: chosen ones in the game's place, the game's own when left alone or chosen again.
local game=dofile('review-tests/reflection/game.lua')
local hook,on,asked={},{},{}
local settings={}
local level,player,ambients
local gi={}
local R={valid=function(o) return o end,text=function(t) return t end,save_settings=function() end,
    settings=function(id,defaults) assert(id=='MainMenu');for k,v in pairs(defaults) do if settings[k]==nil then settings[k]=v end end;return settings end,
    pre=function(path,fn) hook[path:match(':(.+)$')]=fn end,post=function(path,fn) hook[path:match(':(.+)$')]=fn end,
    on=function(event,fn) on[event]=fn end,on_asset=function(path,fn) asked[#asked+1]={path=path,fn=fn} end,
    local_player=function() return level and {} end,
    find=function() return player end,find_all=function(path) assert(path=='/Script/Engine.AmbientSound');return ambients end}
local rows
R.options=function(build) rows=build('rows') end
local C={level=function() return level end,session=function() return {gi=level and gi,world=level and {}} end}
local U={combo=function(_,opts)
    local seen={}
    for _,o in ipairs(opts.options) do assert(not seen[o.value],'chosen once');seen[o.value]=true end
    assert(seen[opts.value] and select(2,opts.label:gsub(' ',''))<2)
    return opts
end}
local function start() dofile('candidate/runtime-source/MainMenu/package.lua')(R,C,U) end
start()
local background,music=rows[1],rows[2]
local function choose(row,value) row.on_change(value) end

-- The scene.
local MANAGER='/Game/Blueprints/UserInterface/B_MenuUIManager.B_MenuUIManager_C'
local opened,season={},'WinterDreamMenuMap'
local manager=game.stub(MANAGER,{MenuMap=season,CurrentMenuState=13})
function manager:ShowMainMenu() self.MenuMap=season;self:ChangeMenuAndOpenMenuMap(1) end
function manager:ChangeMenuAndOpenMenuMap(state)
    hook.ChangeMenuAndOpenMenuMap(self,state)
    -- (as the game does: another level's menu comes once it stands)
    if self.MenuMap==level then self:ChangeMenu(state) return end
    assert(self.CurrentMenuState~=13,'the title ends in its own level')
    opened[#opened+1]=self.MenuMap;level=self.MenuMap;self:ChangeMenu(1)
end
function manager:ChangeMenu(state) self.CurrentMenuState=state;hook.ChangeMenu(self,state) end
gi.MenuUIManager=manager
level='WinterDreamMenuMap'
manager:ShowMainMenu();assert(#opened==0,'left alone: the game\'s own')
manager:ChangeMenu(2);choose(background,'IslandMenuMap');assert(#opened==0,'not under the open settings')
manager:ChangeMenu(5);assert(#opened==0)
manager:ChangeMenu(1);assert(#opened==1 and opened[1]=='IslandMenuMap','it comes as the settings are left')
level='IslandMenuMap';manager:ShowMainMenu();manager:ChangeMenu(1);manager:ChangeMenuAndOpenMenuMap(13);assert(#opened==1,'once')
level,manager.CurrentMenuState='Town',3;choose(background,'PirateMenuMap');assert(#opened==1)
manager:ShowMainMenu();assert(#opened==2 and opened[2]=='PirateMenuMap','chosen in a match: on the way back')
level='PirateMenuMap';season='SpringTownMenuMap';manager:ShowMainMenu();assert(#opened==2)
manager:ChangeMenu(2);choose(background,'game');manager:ChangeMenu(1)
assert(#opened==3 and opened[3]=='SpringTownMenuMap','back to the game\'s choice of now')

-- The melody.
local function cue(name) return game.stub('/Script/Engine.SoundCue',{GetFullName=function() return 'SoundCue '..name end}) end
local function take() local a=table.remove(asked);assert(#asked==0);return a end
local spring=cue('/Game/Sounds/Music/SC_MainTheme.SC_MainTheme')
local function scene()
    level='SpringTownMenuMap'
    player=game.stub('/Game/Blueprints/Music/B_MusicPlayer.B_MusicPlayer_C',{IsMenuMusic=true,MenuSong=spring})
end
manager.MenuMap='SpringTownMenuMap'
scene();on.world_begin({});assert(#asked==0 and player.MenuSong==spring,'left alone: the scene\'s own')
choose(music,'SC_LibraryTheme')
local ask=take();assert(ask.path=='/Game/Sounds/Music/SC_LibraryTheme.SC_LibraryTheme')
local library=cue(ask.path);ask.fn(library);assert(player.MenuSong==library and player.SeekMusic==library)
choose(music,'SC_GraveyardTheme');local late=take();choose(music,'game');local back=take()
assert(back.path=='/Game/Sounds/Music/SC_MainTheme.SC_MainTheme');back.fn(spring);late.fn(cue(late.path))
assert(player.MenuSong==spring,'the last choice stays, however long another took to come')
choose(music,'SC_LibraryTheme');ask=take();on.world_end();local old=player;ask.fn(library)
assert(old.MenuSong==spring,'nothing to a scene that is gone')
level='Town';player=game.stub('/Game/Blueprints/Music/B_MusicPlayer.B_MusicPlayer_C',{SeekMusic=spring})
on.world_begin({});choose(music,'SC_DesertTheme');assert(#asked==0,'a match keeps its music')
scene();on.world_begin({});assert(take().path:find('SC_DesertTheme'),'on the way back to the menu')
-- (the winter scene: no player, its melody is a sound of the level)
on.world_end();player=nil
local function sound(name)
    local component=game.stub('/Script/Engine.AudioComponent',{Sound=cue(name)})
    function component:SetSound(s) self.Sound=s end
    return game.stub('/Script/Engine.AmbientSound',{AudioComponent=component})
end
ambients={sound('/Game/Sounds/Atmos/SC_WinterStorm.SC_WinterStorm'),sound('/Game/Sounds/Music/SC_Winter.SC_Winter')}
local storm=ambients[1].AudioComponent.Sound
on.world_begin({});ask=take();ask.fn(library)
assert(ambients[2].AudioComponent.Sound==library and ambients[1].AudioComponent.Sound==storm)
choose(music,'game');assert(take().path=='/Game/Sounds/Music/SC_Winter.SC_Winter')

-- The game's start: its first scene is there before the mods; the menu after the title opens the chosen one.
settings.scene,settings.music='IslandMenuMap','SC_LibraryTheme'
level,manager.MenuMap,manager.CurrentMenuState='SpringTownMenuMap','SpringTownMenuMap',13;opened={}
scene();start();assert(#opened==0 and take().path:find('SC_LibraryTheme'))
manager:ShowMainMenu();assert(#opened==1 and opened[1]=='IslandMenuMap' and manager.CurrentMenuState==1,'with its menu')
manager.CurrentMenuState=13;manager:ShowMainMenu();assert(#opened==1 and manager.CurrentMenuState==1,'the title over the chosen one')
print('PASS main menu: scene and melody')
