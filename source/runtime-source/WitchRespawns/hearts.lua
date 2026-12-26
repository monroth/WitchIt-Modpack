-- What a witch's HUD shows of her lives while Extra lives are in force. In Fill a Pot the game's column of hearts,
-- with a number at its top heart when she has more than it holds, and none of it when her lives are infinite; in the
-- other modes the same column in the same place (the game has none there): the times she still comes back.
return function(R,C,L)
    local UI='/Game/UserInterface/'
    local HEART=UI..'ObjectiveMode/WB_Life.WB_Life_C'
    R.assets({HEART})
    local MANAGER='/Game/Blueprints/UserInterface/B_IngameUIManager.B_IngameUIManager_C'
    local function new(path,outer) return StaticConstructObject(R.asset(path),outer) end
    local function hudOf()
        local s=C.session()
        local ui=s.gi and R.valid(s.gi.IngameUIManager)
        return ui and R.valid(ui.HUDUserWidget),s.pc and R.valid(s.pc) and R.valid(s.pc.PlayerState)
    end
    -- The number at a column's top heart: in the game's health font, centred six pixels left of the heart. By heart: a
    -- heart can outlive a world, so this table does too. more: nil hides it.
    local numbers={}
    local function number(heart,hud,more)
        local key=heart:GetAddress()
        local text=R.valid(numbers[key])
        if not more then if text then text:SetVisibility(2) end return end
        local image=R.valid(heart.WidgetTree.RootWidget) and R.valid(heart.WidgetTree.RootWidget:GetChildAt(0))
        if not image then return end
        if not text then
            text=new('/Script/UMG.TextBlock',heart.WidgetTree)
            numbers[key]=text
            image:GetParent():AddChild(text)
            text:SetJustification(1)
        end
        local source=hud.HealthBar.Health
        text:SetFont(source.Font);text:SetColorAndOpacity(source.ColorAndOpacity)
        text:SetShadowColorAndOpacity(source.ShadowColorAndOpacity);text:SetShadowOffset(source.ShadowOffset)
        local sourceSlot,slot=image.Slot,text.Slot
        local src,dst=sourceSlot.LayoutData,slot.LayoutData
        local stretchX=src.Anchors.Minimum.X~=src.Anchors.Maximum.X
        local stretchY=src.Anchors.Minimum.Y~=src.Anchors.Maximum.Y
        local size=image:GetDesiredSize()
        local width,height=src.Offsets.Right,src.Offsets.Bottom
        if width<=0 or sourceSlot.bAutoSize and size.X>0 then width=size.X end
        if height<=0 or sourceSlot.bAutoSize and size.Y>0 then height=size.Y end
        dst.Anchors.Minimum.X=src.Anchors.Minimum.X
        dst.Anchors.Minimum.Y=(src.Anchors.Minimum.Y+src.Anchors.Maximum.Y)/2
        dst.Anchors.Maximum.X=dst.Anchors.Minimum.X;dst.Anchors.Maximum.Y=dst.Anchors.Minimum.Y
        dst.Alignment.X=.5;dst.Alignment.Y=.5
        dst.Offsets.Left=src.Offsets.Left-(stretchX and 0 or width*src.Alignment.X)-6-52/2
        dst.Offsets.Top=stretchY and (src.Offsets.Top-src.Offsets.Bottom)/2 or src.Offsets.Top+height*(.5-src.Alignment.Y)
        dst.Offsets.Right=0;dst.Offsets.Bottom=0
        slot:SetLayout(dst);slot:SetAutoSize(true)
        text:SetText(FText(tostring(more)));text:SetVisibility(4)
    end

    -- Fill a Pot's own column (WB_LifeBlock).
    local block
    local function paintBlock()
        if not R.valid(block) then return end
        local hud,ps=hudOf()
        -- (the block's hearts and the HUD come after it: drawn again once they are there)
        local top=R.valid(block.VerticalBox_0:GetChildAt(0))
        if not ps then return end
        local witch=C.side(ps)=='witch'
        block:SetVisibility((L.infinite() or not witch) and 1 or 0)
        if not (top and hud) then return end
        local more=L.active() and not L.infinite() and witch and not ps.IsPendingDisconnect and ps.Lives>L.HEARTS and ps.Lives or nil
        C.state('WitchRespawns','Lives number',more and 'shown' or 'hidden')
        number(top,hud,more)
    end
    -- The column of the other modes.
    local column   -- {hud, box, hearts}
    local function paintColumn()
        local hud,ps=hudOf()
        local total=L.active() and L.ordinary() and L.total() or 0
        local shown=hud and ps and total~='infinite' and total>0 and C.side(ps)=='witch'
        if column and not (hud and R.valid(column.box) and column.hud==hud:GetAddress()) then column=nil end
        C.state('WitchRespawns','Hearts',shown and 'shown' or 'none')
        if not shown then if column then column.box:SetVisibility(1) end return end
        if not column then
            local box=new('/Script/UMG.VerticalBox',hud.WidgetTree)
            hud.HudExetension:AddChild(box)
            local slot=box.Slot
            slot:SetHorizontalAlignment(1);slot:SetVerticalAlignment(3);slot:SetPadding({Left=85,Top=0,Right=0,Bottom=54})
            column={hud=hud:GetAddress(),box=box,hearts={}}
        end
        local count=math.min(L.HEARTS,total)
        if #column.hearts~=count then
            column.box:ClearChildren();column.hearts={}
            for i=1,count do
                local heart=StaticFindObject('/Script/UMG.Default__WidgetBlueprintLibrary'):Create(hud,R.asset(HEART),hud:GetOwningPlayer())
                column.box:AddChild(heart);column.hearts[i]=heart
            end
        end
        local left=L.left(ps)
        for i,heart in ipairs(column.hearts) do heart.Life=count-i<left end   -- (as the game's: the top ones empty first)
        number(column.hearts[1],hud,left>L.HEARTS and left or nil)
        column.box:SetVisibility(4)
    end
    local touched
    local function paint()
        -- (nothing of this until there are extra lives; once there were, their end is drawn too)
        if not (L.active() or touched) then return end
        touched=L.active()
        if L.ordinary() then paintColumn() else paintBlock() end
    end
    local on=C.scoped(function(s) return s.mode~='vanilla' and not s.is_creative end,'hearts')
    for _,method in ipairs({'Construct','CreateLiveIcons','MaxLivesChanged'}) do
        on.post(UI..'ObjectiveMode/WB_LifeBlock.WB_LifeBlock_C:'..method,function(w) block=w;paint() end)
    end
    -- (when what they show changes: the HUD, her body, her side (a death and a return change it too), the round, the rule)
    on.post(MANAGER..':ShowHUD',paint)
    on.post('/Script/Engine.Controller:Possess',paint)
    on.post('/Game/Blueprints/Core/B_GameState.B_GameState_C:OnPlayerChangedTeamMulti',paint)
    on.post('/Game/Blueprints/Player/B_PlayerState.B_PlayerState_C:OnRep_Team',paint)
    on.session(paint)
    L.on_change(paint)
    R.on('world_end',function() block,column,touched=nil,nil,nil end)
end
