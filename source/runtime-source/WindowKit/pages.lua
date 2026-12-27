-- A tool's page in a window, as prototype2.html draws it (user 11-20; from Creative Tools here, user 26.12: other
-- mods' tools look the same):
--   W.tabs    a strip of tabs, each as wide as its caption, the open one lit
--   W.grid    fields two to a row: the label, then the field (the number on its right, its unit inside)
--   W.tick    a tick box and its caption (a switch)
--   W.ticks   a page's switches: tick boxes in a line, always in sight
return function(R, C, U, I, W)
    local DIM = {SpecifiedColor = {R = .7, G = .65, B = .84, A = 1}, ColorUseRule = 0}   -- (labels: dimmer than values)

    -- (tabs as tabs, not buttons: plain names, the open one bright and underlined - user 11-20, every tab, switch
    -- and action was the same purple button)
    -- (page: a tab can be pulled out into a window of its own - page.pull(name, mouse); page.out(name) is that
    -- window while it is out: the tab is faint and a click brings the window up; user 11-20)
    function W.tabs(parent, list, now, pick, page)
        -- (a row that wraps: a tab never cut at the window's edge - live VM2 11-20, Brush's Replace was out of sight)
        local row = I.native(parent, 'WrapBox')
        for _, name in ipairs(list) do
            local out = page and page.out(name)
            local function click() if out then out.raise() elseif name ~= now then pick(name) end end
            local b = W.tab(row, {label = name, active = name == now, apart = out ~= nil, on_click = click,
                on_pull = page and function(mouse) if out then out.raise() else page.pull(name, mouse) end end})
            b.Slot:SetPadding({Left = 0, Top = 0, Right = 4, Bottom = 10})   -- (folder tabs side by side, as prototype2)
        end
        return row
    end

    -- cells: {{label, value, on_change(v), unit=, step=, digits=, min=, max=}, ...} two to a row.
    -- As the prototype: a grid - each label column as wide as its longest label, the labels dim and
    -- against their fields, each field filling its column, the number on the right with its unit inside
    -- the field (user 11-20: fixed 120 px labels left the fields too narrow, numbers and labels cut).
    function W.grid(parent, cells)
        local grid = I.native(parent, 'GridPanel')
        grid:SetColumnFill(1, 1); grid:SetColumnFill(3, 1)
        local fields = {}
        for j, c in ipairs(cells) do
            local row, col = (j - 1) // 2, ((j - 1) % 2) * 2
            local text = U.text(grid, {text = c[1], wrap = false})
            text.Slot:SetRow(row); text.Slot:SetColumn(col)
            text:SetColorAndOpacity(DIM)
            text.Slot:SetVerticalAlignment(2); text.Slot:SetHorizontalAlignment(3)
            text.Slot:SetPadding({Left = col == 0 and 0 or 14, Top = 4, Right = 10, Bottom = 4})
            local cell = I.native(grid, 'SizeBox')
            cell.Slot:SetRow(row); cell.Slot:SetColumn(col + 1)
            cell.Slot:SetHorizontalAlignment(0); cell.Slot:SetPadding({Left = 0, Top = 4, Right = 0, Bottom = 4})
            fields[j] = W.number(cell, {value = c[2], step = c.step or 1, min = c.min, max = c.max, digits = c.digits or 0,
                on_change = c[3], plain = true, unit = c.unit})
        end
        return fields
    end

    -- value() reads the switch's setting (the one truth: the box shows it, it keeps no copy); change(on)
    -- sets it. Returns the row and paint() to show the setting again.
    function W.tick(parent, label, value, change)
        -- (the tick box alone, not in a button's frame - user 11-20: a square in a square button; the box and its
        -- name are one thing to click)
        local button = W.bare(parent)
        local row = I.native(button, 'HorizontalBox')
        local size = I.native(row, 'SizeBox')
        size:SetWidthOverride(24); size:SetHeightOverride(24); size.Slot:SetVerticalAlignment(2)
        local image = I.native(size, 'Image')
        local function paint() image:SetBrushFromTexture(R.picture(W.icons .. (value() and 'check_on' or 'check_off') .. '.png'), false) end
        paint()
        local text = U.text(row, {text = '  ' .. label, wrap = false})
        text.Slot:SetVerticalAlignment(2)
        U.on_press(button, function() change(not value()); paint() end)
        return button, paint
    end

    -- items: {{label, value(), change(on)}, ...}: a page's switches as tick boxes in a line, always in sight (user
    -- 11-20: an "Options" button to open one switch - a box in a box in a box). Returns paint() for them all.
    function W.ticks(parent, items)
        local line = I.native(parent, 'HorizontalBox')
        local paints = {}
        for i, it in ipairs(items) do
            local box
            box, paints[i] = W.tick(line, it[1], it[2], it[3])
            box.Slot:SetPadding({Left = 0, Top = 2, Right = 18, Bottom = 2})
        end
        return function() for _, p in ipairs(paints) do p() end end
    end
end
