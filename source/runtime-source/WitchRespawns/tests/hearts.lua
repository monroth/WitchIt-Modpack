-- The hearts of extra lives: Fill a Pot's own column with a number past five and none when infinite; the same column
-- in the other modes, where the game has none; nothing at all while there are no extra lives.
local game=dofile('review-tests/reflection/game.lua')
local base='candidate/runtime-source/'
local hooks,events={},{}
local function add(list) return function(path,fn) list[path]=list[path] or {};table.insert(list[path],fn) end end
local function fire(path,...) for _,fn in ipairs(hooks[path] or {}) do fn(...) end end
local serial,created=0,{}
local KINDS={'/Script/UMG.TextBlock','/Script/UMG.CanvasPanel','/Script/UMG.VerticalBox','/Script/UMG.Overlay','/Script/UMG.Image','/Script/UMG.CanvasPanelSlot','/Script/UMG.OverlaySlot',
    '/Game/UserInterface/ObjectiveMode/WB_Life.WB_Life_C','/Game/UserInterface/ObjectiveMode/WB_LifeBlock.WB_LifeBlock_C'}
local function node()
    serial=serial+1;local id=serial
    local o={children={},Slot={LayoutData={Anchors={Minimum={X=0,Y=0},Maximum={X=0,Y=0}},Alignment={X=0,Y=0},Offsets={Left=10,Top=20,Right=40,Bottom=40}}}}
    o.GetAddress=function() return id end
    function o:AddChild(c) self.children[#self.children+1]=c;c.parent=self end
    function o:ClearChildren() self.children={} end
    function o:GetChildAt(i) return self.children[i+1] end
    function o:GetParent() return self.parent end
    function o:GetDesiredSize() return {X=40,Y=40} end
    function o:SetVisibility(v) self.visibility=v end
    function o:SetJustification() end
    function o:SetText(v) self.text=v end
    for _,f in ipairs({'Font','ColorAndOpacity','ShadowColorAndOpacity','ShadowOffset'}) do o['Set'..f]=function(self,v) self[f]=v end end
    local slot=o.Slot
    slot.SetLayout=function(self,v) self.LayoutData=v end;slot.SetAutoSize=function(self,v) self.auto=v end
    slot.SetHorizontalAlignment=function(self,v) self.h=v end;slot.SetVerticalAlignment=function(self,v) self.v=v end;slot.SetPadding=function(self,v) self.pad=v end
    return game.stub(KINDS,o)
end
local function heart()
    local h,canvas,image=node(),node(),node()
    canvas:AddChild(image);h.WidgetTree={RootWidget=canvas};return h
end
FText=tostring
StaticConstructObject=function(path) local w=node();created[#created+1]={path=path,widget=w};return w end
StaticFindObject=function() return game.stub('/Script/UMG.WidgetBlueprintLibrary',{Create=function() local h=heart();created[#created+1]={path='heart',widget=h};return h end}) end
local R={on=add(events),post=add(hooks),pre=add({}),valid=function(v) return v and not v.gone and v or nil end,asset=function(p) return p end,assets=function() end}
local health=game.stub('/Script/UMG.TextBlock',{Font={},ColorAndOpacity={},ShadowColorAndOpacity={},ShadowOffset={}})
local function newHud()
    local hud=node()
    hud=game.stub('/Game/UserInterface/HUD/WB_HUD.WB_HUD_C',{WidgetTree={},HudExetension=node(),GetAddress=hud.GetAddress,GetOwningPlayer=function() return 'pc' end,
        HealthBar=game.stub('/Game/UserInterface/HUD/HealthBar/WB_HealthBar.WB_HealthBar_C',{Health=health})})
    return hud
end
local ui=game.stub('/Game/Blueprints/UserInterface/B_IngameUIManager.B_IngameUIManager_C',{})
local ps=game.stub('/Game/Blueprints/Gamemodes/ObjectiveMode/B_ObjectivePlayerState.B_ObjectivePlayerState_C',{Team=0,Lives=10})
local session={mode='modded',role='host',is_creative=false,pc=game.stub('/Script/Engine.PlayerController',{PlayerState=ps}),gi=game.stub('/Game/Blueprints/Core/B_GameInstance.B_GameInstance_C',{IngameUIManager=ui})}
local C={session=function() return session end,state=function() end,side=function(p) return p.Team==0 and 'witch' or p.Team==1 and 'hunter' or nil end}
dofile(base..'Core/tests/lib/scoped.lua')(R,C)
local total,left,ordinary,active,changed=10,10,false,true,nil
local L={HEARTS=5,active=function() return active end,infinite=function() return total=='infinite' end,ordinary=function() return ordinary end,
    total=function() return total end,left=function() return left end,on_change=function(fn) changed=fn end}
dofile(base..'WitchRespawns/hearts.lua')(R,C,L)
-- ------------------------------------------------------------------ Fill a Pot
local BLOCK='/Game/UserInterface/ObjectiveMode/WB_LifeBlock.WB_LifeBlock_C:'
local block=node();block.VerticalBox_0=node();local top=heart();block.VerticalBox_0:AddChild(top)
active=false;fire(BLOCK..'Construct',block);changed()
assert(#created==0 and block.visibility==nil,'No extra lives: the game\'s hearts are left alone');active=true
fire(BLOCK..'Construct',block);assert(#created==0,'The block comes before the HUD')
ui.HUDUserWidget=newHud()
fire(BLOCK..'CreateLiveIcons',block)
local number=created[1].widget
assert(#created==1 and number:GetParent()==top.WidgetTree.RootWidget and number.text=='10' and number.visibility==4 and block.visibility==0,'More than five: a number at the top heart')
assert(number.Font==health.Font and number.Slot.LayoutData.Offsets.Left==-22 and number.Slot.LayoutData.Offsets.Top==40 and number.Slot.auto)
ps.Lives=5;changed();assert(number.visibility==2,'Five are the hearts themselves')
ps.Lives=7;changed();assert(number.text=='7' and number.visibility==4 and #created==1)
total='infinite';changed();assert(block.visibility==1 and number.visibility==2,'Infinite: no hearts')
total=10;ps.Team=1;changed();assert(block.visibility==1,'A hunter has none');ps.Team=0
changed();active=false;changed();assert(block.visibility==0 and number.visibility==2,'The rule taken back: the game\'s hearts again')
-- ------------------------------------------------------------------ the other modes
active,ordinary,total,left=true,true,2,2
local hud=ui.HUDUserWidget
local n=#created;changed()
local box=hud.HudExetension.children[1]
assert(#hud.HudExetension.children==1 and #box.children==2 and box.visibility==4 and box.Slot.pad.Left==85 and box.Slot.pad.Bottom==54,'A column of its own where Fill a Pot has it')
assert(box.children[1].Life==true and box.children[2].Life==true)
left=1;changed();assert(box.children[1].Life==false and box.children[2].Life==true and #hud.HudExetension.children==1,'One used: the top one empties')
total,left=8,8;changed();assert(#box.children==5,'Five hearts at most');local many=created[#created].widget;assert(many.text=='8')
left=3;changed();assert(many.visibility==2 and box.children[2].Life==false and box.children[3].Life==true)
ps.Team=2;changed();assert(box.visibility==1,'Dead or a hunter: none');ps.Team=0
total='infinite';changed();assert(box.visibility==1);total,left=1,1
-- (a new HUD - her new body: a column of its own again)
hud=newHud();ui.HUDUserWidget=hud;fire('/Script/Engine.Controller:Possess');assert(#hud.HudExetension.children==1)
total=0;changed();assert(hud.HudExetension.children[1].visibility==1,'No extra lives: none')
print('PASS Witch respawns: the hearts of extra lives')
