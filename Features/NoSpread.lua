local NoSpread = {}
NoSpread.__index = NoSpread

function NoSpread.new(app)
    return setmetatable({ app = app }, NoSpread)
end

function NoSpread:_enabled()
    local cfg = self.app.config and self.app.config.aim
    return cfg and cfg.noSpread == true
end

function NoSpread:start()
    self:stop()
    if not self:_enabled() then
        return
    end
    local hook = self.app.noSpreadHook
    if hook and hook.install then
        pcall(hook.install)
    end
end

function NoSpread:stop()
    local hook = self.app.noSpreadHook
    if hook and hook.uninstall then
        pcall(hook.uninstall)
    end
end

return NoSpread