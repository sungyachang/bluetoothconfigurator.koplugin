local Native = {}
local keys = {
    {"Up", "Up", "onFocusMove", {0,-1}},
    {"Down", "Down", "onFocusMove", {0,1}},
    {"Left", "Left", "onFocusMove", {-1,0}},
    {"Right", "Right", "onFocusMove", {1,0}},
    {"Enter / Press", "Press", "onPress"},
    {"Back", "Back", "onClose"},
    {"Page Up", "LPgBack", "onPrevPage"},
    {"Page Down", "LPgFwd", "onNextPage"},
    {"Context Menu", "ContextMenu", "onHold"},
}
local by_code = {}
Native.actions = {}
for i, spec in ipairs(keys) do
    by_code[spec[2]] = spec
    Native.actions[i] = {text=spec[1], actions={native_key=spec[2]}}
end

local function mapped(menu, key)
    for _, sequences in pairs(menu.key_events or {}) do
        if not sequences.is_inactive then
            for _, sequence in ipairs(sequences) do
                if key:match(sequence) then return true end
            end
        end
    end
    return false
end

-- Menu rebuilds its layout on page changes. Without a D-pad it can leave
-- selected pointing outside the new layout, or on an inserted title row.
local function focus(menu, reset)
    if not menu.layout or not menu.selected then return end
    local row = menu.layout[menu.selected.y]
    local item = row and row[menu.selected.x]
    if reset or not item then
        local first = menu.item_group and menu.item_group[1]
        local x, y
        if first and menu.getFocusableWidgetXY then x, y = menu:getFocusableWidgetXY(first) end
        if not x and menu.layout[1] and menu.layout[1][1] then x, y = 1, 1 end
        if not x or not menu.moveFocusTo then return end
        menu:moveFocusTo(x, y, menu.FORCED_FOCUS)
        return menu.layout[y][x]
    end
    return item
end

local function deliver(menu, code, spec)
    local paging = code == "LPgBack" or code == "LPgFwd"
    if code ~= "Back" and not paging then
        local item = focus(menu)
        if not item or (not spec[4] and not item.dimen) then return end
    end
    local key = require("device/key"):new(code, {})
    if mapped(menu, key) then
        -- Target only the menu. An unhandled key must never bubble to Reader.
        menu:handleEvent(require("ui/event"):new("KeyPress", key))
    elseif menu[spec[3]] then
        menu[spec[3]](menu, spec[4])
    end
    if paging then focus(menu, true) end
end

function Native.dispatch(menu, code)
    if Native.busy or not menu or menu.key_events_enabled == false or not by_code[code] then return end
    Native.busy = true
    local ok, err = pcall(deliver, menu, code, by_code[code])
    Native.busy = false
    if not ok then require("logger").warn("Bluetooth navigation:", err) end
end

return Native
