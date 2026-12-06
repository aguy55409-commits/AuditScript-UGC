local ViewmodelOffset = {}
ViewmodelOffset.__index = ViewmodelOffset

local RENDER_STEP = "AuditViewmodelOffset"

function ViewmodelOffset.new(app)
    return setmetatable({
        app = app,
        _bound = false,
        _bases = {},
    }, ViewmodelOffset)
end

function ViewmodelOffset:_util()
    return self.app.viewmodelUtil
end

function ViewmodelOffset:_rememberModel(model, cam)
    local key = model
    if self._bases[key] then
        return
    end
    local rel = cam.CFrame:ToObjectSpace(model:GetPivot())
    self._bases[key] = rel
end

function ViewmodelOffset:_unbind()
    if not self._bound then
        return
    end
    self._bound = false
    pcall(function()
        self.app.services.RunService:UnbindFromRenderStep(RENDER_STEP)
    end)
end

function ViewmodelOffset:_apply(cfg)
    local cam = workspace.CurrentCamera
    local util = self:_util()
    if not cam or not util or not util.viewmodelModels then
        return
    end
    local ox = cfg.offsetX or 0
    local oy = cfg.offsetY or 0
    local oz = cfg.offsetZ or 0
    local pitch = math.rad(cfg.pitch or 0)
    local yaw = math.rad(cfg.yaw or 0)
    local roll = math.rad(cfg.roll or 0)
    local scale = math.clamp((cfg.scale or 100) / 100, 0.5, 1.5)
    local offset = CFrame.new(ox, oy, oz) * CFrame.Angles(pitch, yaw, roll)
    for _, model in ipairs(util.viewmodelModels(cam)) do
        self:_rememberModel(model, cam)
        local rel = self._bases[model]
        if rel then
            local target = cam.CFrame * offset * rel
            if scale ~= 1 then
                pcall(function()
                    model:ScaleTo(scale)
                end)
            end
            pcall(function()
                model:PivotTo(target)
            end)
        end
    end
end

function ViewmodelOffset:_restore()
    local cam = workspace.CurrentCamera
    local util = self:_util()
    if not cam or not util then
        return
    end
    for model, rel in pairs(self._bases) do
        if model and model.Parent then
            pcall(function()
                model:PivotTo(cam.CFrame * rel)
            end)
        end
    end
    self._bases = {}
end

function ViewmodelOffset:start()
    self:_unbind()
    local cfg = self.app.config.viewmodel
    if not cfg or not cfg.offsetEnabled then
        return
    end
    self._bound = true
    self.app.services.RunService:BindToRenderStep(RENDER_STEP, Enum.RenderPriority.Camera.Value + 2, function()
        local live = self.app.config.viewmodel
        if live and live.offsetEnabled then
            self:_apply(live)
        end
    end)
end

function ViewmodelOffset:stop()
    self:_unbind()
    self:_restore()
end

return ViewmodelOffset