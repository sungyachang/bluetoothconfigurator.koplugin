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
