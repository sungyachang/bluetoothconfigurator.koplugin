local path = "bluetoothconfigurator.koplugin/"
local Resolver = dofile(path .. "context_resolver.lua")
local manager = { _window_stack = {} }
function manager:show(widget)
    table.insert(self._window_stack, {widget=widget})
    return true, nil, widget
end
function manager:close() table.remove(self._window_stack) end
local browser = {bm_list={}}
function browser:show() manager:show(self.bm_list) end
local original, showBookmarks = manager.show, browser.show
local parent, history, books, collections = {}, {}, {}, {}
local toc = {show_parent=parent}
local ui = {toc={toc_menu=toc}, history={booklist_menu=history},
    collections={booklist_menu=books, coll_list=collections}, bookmark={bookmark_menu={{}}}}
manager:show(ui)
local changes = 0
local resolver = Resolver.new(manager, ui, "reader", function() changes=changes+1 end, browser)
assert(resolver.context == "reader")
local ok, empty, shown = manager:show(parent)
assert(ok and empty == nil and shown == parent and resolver.target == toc)
manager:show({toast=true})
manager:close()
assert(changes == 2)
manager:show(collections)
assert(resolver.target == collections)
manager:show(books)
assert(resolver.target == books)
manager:show({name="history", modal=true})
assert(resolver.context == "blocked")
manager:close()
assert(resolver.target == books)
manager:close()
manager:close()
assert(resolver.target == toc)
manager:close()
assert(resolver.context == "reader")
browser:show()
assert(resolver.target == browser.bm_list)
manager:close()
manager:show(ui.bookmark.bookmark_menu)
assert(resolver.target == ui.bookmark.bookmark_menu[1])
manager:close()
resolver.base = "filemanager"
assert(resolver:refresh() == "filemanager")
manager:show(history)
assert(resolver.target == history)
manager:close()
assert(resolver.context == "filemanager")
resolver:close()
assert(manager.show == original and browser.show == showBookmarks)
print("Foreground resolution passed")

local Native = dofile(path .. "native_key_dispatcher.lua")
package.loaded["device/key"] = {new=function(_, code, mods)
    assert(not next(mods))
    return {key=code, match=function(_, seq) return seq[1] == code end}
end}
package.loaded["ui/event"] = {new=function(_, name, key)
    assert(name == "KeyPress")
    return {args={key}}
end}
local warnings = 0
package.loaded.logger = {warn=function() warnings=warnings+1 end}
local item = {dimen={}}
local menu = {layout={{item}}, selected={x=1,y=1}, key_events={}, FORCED_FOCUS=4}
local events = {}
function menu:moveFocusTo(x,y,flags)
    assert(flags==4)
    self.selected={x=x,y=y}
end
function menu:handleEvent(event)
    table.insert(events, event.args[1].key)
    Native.dispatch(self, "Down")
end
function menu:onFocusMove(delta) table.insert(events, delta[1].."/"..delta[2]) end
for _, method in ipairs({"onPress","onClose","onPrevPage","onNextPage","onHold"}) do
    menu[method] = function() table.insert(events, method) end
end
local function exercise()
    events = {}
    for _, action in ipairs(Native.actions) do Native.dispatch(menu, action.actions.native_key) end
    return table.concat(events, ",")
end
assert(exercise()=="0/-1,0/1,-1/0,1/0,onPress,onClose,onPrevPage,onNextPage,onHold")
for _, action in ipairs(Native.actions) do
    local code = action.actions.native_key
    menu.key_events[code]={{code}}
end
menu.selected.y = 99
assert(exercise()=="Up,Down,Left,Right,Press,Back,LPgBack,LPgFwd,ContextMenu")
assert(menu.selected.y == 1 and warnings == 0)
menu.layout = {}
Native.dispatch(menu, "Press")
menu.key_events_enabled = false
Native.dispatch(menu, "Back")
assert(#events == 9)
menu.key_events_enabled = true
menu.handleEvent = function() error("test") end
Native.dispatch(menu, "Back")
assert(warnings == 1 and not Native.busy)
print("Native key dispatch passed")
