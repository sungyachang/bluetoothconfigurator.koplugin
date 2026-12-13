-- One router per Android backend, shared by Reader and File Manager instances.
local Router = {}
Router.__index = Router

function Router:cancel()
    self.generation = self.generation + 1
    if self.detector then self.detector:reset() end
    -- Retain consumed downs until release, even if a menu has just closed.
    for id in pairs(self.pressed) do self.pressed[id] = true end
end

function Router:configure(ui, base, contexts, timing)
    self:cancel()
    self.resolver.ui, self.resolver.base = ui, base
    self.resolver:refresh()
    self.index = {}
    for context, bindings in pairs(contexts) do
        local codes = {}
        self.index[context] = codes
        for _, binding in ipairs(bindings) do
            local code = binding.keycode
            local timed = self.Detector.hasActions(binding.long_press_actions)
                or self.Detector.hasActions(binding.double_click_actions)
            if code and (timed or self.Detector.hasActions(binding.actions)) then
                codes[code] = codes[code] or {}
                table.insert(codes[code], {binding=binding, timed=timed})
            end
        end
    end
    self.detector = self.Detector.new(timing, self.manager, self.input.nowMs,
        function(actions) self:queue(actions) end)
end

function Router:lookup(context, code, info)
    local rows = self.index[context] and self.index[context][code]
    if not rows then return end
    for _, scope in ipairs({"device", "controllers", false}) do
        for _, row in ipairs(rows) do
            if (row.binding.scope or false) == scope and self.matches(row.binding, info) then
                return row
            end
        end
    end
end

function Router:blocked()
    return self.device.input._key_ev_handler or self.input.capture_callback
        or self.input.debug_callback or self.suspended
end

function Router:queue(actions)
    local token = self.generation
    self.manager:scheduleIn(0, function()
        if token ~= self.generation then return end
        local context, target = self.resolver:refresh()
        if token ~= self.generation or self:blocked() then return end
        if self.manager.event_hook then self.manager.event_hook:execute("InputEvent") end
        if token ~= self.generation then return end
        if context == "navigation" then
            self.native.dispatch(target, actions.native_key)
        elseif context ~= "blocked" then
            self.execute({actions=actions})
        end
    end)
end

function Router:route(code, info, id, down, time, repeats, canceled)
    local context = self.resolver:refresh()
    if self:blocked() then self:cancel() end
    local row = self.pressed[id]
    if down and repeats == 0 then
        -- Unbound downs have no owner. Their repeats and releases always pass.
        row = self:lookup(context, code, info)
        if row and self:blocked() then row = true end
        self.pressed[id] = row
    elseif not down then
        self.pressed[id] = nil
    end
    if not row then return code end
    if row == true then return false end -- canceled owner
    if row.timed then
        if not down or repeats == 0 then
            self.detector:event(id, row.binding, down, time, canceled)
        end
    elseif down then
        self:queue(row.binding.actions)
    end
    return false
end

function Router.new(options)
    local self = setmetatable(options, Router)
    self.generation, self.pressed = 0, {}
    local ok, browser = pcall(require, "ui/widget/bookmarkbrowser")
    self.resolver = self.Resolver.new(self.manager, self.ui, self.base,
        function() self:cancel() end, ok and browser)
    self.route_key = function(...) return self:route(...) end
    self.cancel_gestures = function() self:cancel() end
    self.input.route_key = self.route_key
    self.input.cancel_gestures = self.cancel_gestures
    return self
end

function Router:close()
    self:cancel()
    self.resolver:close()
    if self.input.route_key == self.route_key then self.input.route_key = nil end
    if self.input.cancel_gestures == self.cancel_gestures then self.input.cancel_gestures = nil end
end

return Router
