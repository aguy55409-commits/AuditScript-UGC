local Viewmodel = {}
Viewmodel.__index = Viewmodel

local RENDER_STEP = "AuditViewmodelOffset"

function Viewmodel.new(app)
    return setmetatable({
        app = app,
        _bound = false,
        _scaleByRoot = {},
    }, Viewmodel)
end

function Viewmodel:_findRoots()
    local cam = workspace.CurrentCamera
    if not cam then
        return {}
    end
    local roots = {}
    for _, child in ipairs(cam:GetChildren()) do
        if child:IsA("Model") then
            local n = string.lower(child.Name)
            if string.find(n, "viewmodel", 1, true) or child.Name == "AbilityArms" then
                roots[#roots + 1] = child
            end
        end
    end
    return roots
end

function Viewmodel:_ensureTransAttr(part)
    if part:GetAttribute("AuditVmBaseTrans") == nil then
        part:SetAttribute("AuditVmBaseTrans", part.Transparency)
    end
end

function Viewmodel:_apply(cfg)
    local roots = self:_findRoots()
    if #roots == 0 then
        return false
    end
    local ox = cfg.offsetX or 0
    local oy = cfg.offsetY or 0
    local oz = cfg.offsetZ or 0
    local px = math.rad(cfg.rotPitch or 0)
    local ry = math.rad(cfg.rotYaw or 0)
    local rz = math.rad(cfg.rotRoll or 0)
    local scale = math.clamp(cfg.scale or 1, 0.2, 3)
    local extra = CFrame.new(ox, oy, oz) * CFrame.Angles(px, ry, rz)
    local alpha = math.clamp(cfg.transparency or 0, 0, 1)

    for _, root in ipairs(roots) do
        if root:IsA("Model") then
            local prev = self._scaleByRoot[root] or 1
            if math.abs(scale - prev) > 0.02 then
                pcall(function()
                    root:ScaleTo(scale)
                end)
                self._scaleByRoot[root] = scale
            end
            local pivot = root:GetPivot()
            pcall(function()
                root:PivotTo(pivot * extra)
            end)
        end
        for _, d in ipairs(root:GetDescendants()) do
            if d:IsA("BasePart") then
                self:_ensureTransAttr(d)
                if cfg.hideArms then
                    local ln = string.lower(d.Name)
                    if string.find(ln, "arm", 1, true) or string.find(ln, "hand", 1, true) then
                        d.Transparency = 1
                    end
                end
                if alpha > 0 then
                    local b = d:GetAttribute("AuditVmBaseTrans")
                    if type(b) == "number" then
                        d.Transparency = math.clamp(b + alpha * (1 - b), 0, 1)
                    else
                        d.Transparency = alpha
                    end
                else
                    local b = d:GetAttribute("AuditVmBaseTrans")
                    if type(b) == "number" then
                        d.Transparency = b
                    end
                end
            end
        end
    end
    return true
end

function Viewmodel:_reset()
    self._scaleByRoot = {}
end

function Viewmodel:start()
    self:stop()
    local cfg = self.app.config.viewmodel
    if not cfg or not cfg.enabled then
        return
    end
    local rs = self.app.services.RunService
    if not self._bound then
        self._bound = true
        rs:BindToRenderStep(RENDER_STEP, Enum.RenderPriority.Last.Value, function()
            local live = self.app.config.viewmodel
            if live and live.enabled then
                self:_apply(live)
            end
        end)
    end
end

function Viewmodel:stop()
    if self._bound then
        self._bound = false
        pcall(function()
            self.app.services.RunService:UnbindFromRenderStep(RENDER_STEP)
        end)
    end
    self:_reset()
end

return Viewmodel