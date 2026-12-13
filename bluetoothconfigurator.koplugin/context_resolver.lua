-- Track the same non-toast foreground window that UIManager:sendEvent sees.
local Resolver = {}
Resolver.__index = Resolver

function Resolver:resolve()
    local ui = self.ui
    local stack = self.manager._window_stack
    local top
    for i = #stack, 1, -1 do
        local widget = stack[i].widget
        if not widget.toast then
            top = widget
            break
        end
    end
    if not top then return "blocked" end
    if top == ui or top == ui.dialog then return self.base, top end

    local toc = ui.toc and ui.toc.toc_menu
    if toc and (top == toc or top == toc.show_parent) then
        return "navigation", top, toc
    end
    local legacy = ui.bookmark and ui.bookmark.bookmark_menu
    if top == legacy then return "navigation", top, legacy[1] or legacy end
    local collections = ui.collections
    if self.bookmarks[top] or (ui.history and top == ui.history.booklist_menu)
            or (collections and (top == collections.booklist_menu or top == collections.coll_list)) then
        return "navigation", top, top
    end
    return "blocked", top
end

function Resolver:refresh()
    local context, window, target = self:resolve()
    if context ~= self.context or window ~= self.window or target ~= self.target then
        self.context, self.window, self.target = context, window, target
        self.changed()
    end
    return context, target
end

-- Observe even a dialog opened and closed between two input polls.
local function observe(self, object, name, after)
    local original = object and object[name]
    if type(original) ~= "function" then return end
    local function wrapper(receiver, ...)
        local function finish(...)
            if not self.closed then
                if after then after(receiver) end
                self:refresh()
            end
            return ...
        end
        return finish(original(receiver, ...))
    end
    object[name] = wrapper
    table.insert(self.restore, function()
        if object[name] == wrapper then object[name] = original end
    end)
end

function Resolver.new(manager, ui, base, changed, browser)
    local self = setmetatable({
        manager = manager, ui = ui, base = base, changed = changed,
        bookmarks = setmetatable({}, {__mode = "k"}), restore = {},
    }, Resolver)
    for _, name in ipairs({"show", "showBelow", "close"}) do
        observe(self, manager, name)
    end
    -- Recent BookmarkBrowser instances are local to the caller, not stored on ReaderUI.
    observe(self, browser, "show", function(instance)
        if instance.bm_list then self.bookmarks[instance.bm_list] = true end
    end)
    self:refresh()
    return self
end

function Resolver:close()
    self.closed = true
    for _, restore in ipairs(self.restore) do restore() end
    self.restore = {}
    self.ui, self.target, self.window, self.changed = nil, nil, nil, nil
end

return Resolver
