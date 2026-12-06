local WeaponStyle = {}
WeaponStyle.__index = WeaponStyle

local RENDER_STEP = "AuditWeaponMaterial"

function WeaponStyle.new(app)
    return setmetatable({
        app = app,
        _renderBound = false,
    }, WeaponStyle)
end

function WeaponStyle:_weaponParts()
    local util = self.app.viewmodelUtil
    if util and util.weaponParts then
        return util.weaponParts(workspace.CurrentCamera)
    end
    return {}
end

function WeaponStyle:_rememberBase(part)
    if part:GetAttribute("AuditBaseMaterial") == nil then
        part:SetAttribute("AuditBaseMaterial", part.Material.Name)
    end
    if part:GetAttribute("AuditBaseColorR") == nil then
        part:SetAttribute("AuditBaseColorR", part.Color.R)
        part:SetAttribute("AuditBaseColorG", part.Color.G)
        part:SetAttribute("AuditBaseColorB", part.Color.B)
    end
    local sa = part:FindFirstChildOfClass("SurfaceAppearance")
    if sa and sa:GetAttribute("AuditSaEnabled") == nil then
        sa:SetAttribute("AuditSaEnabled", sa.Parent ~= nil)
    end
end

function WeaponStyle:_restorePart(part)
    local baseM = part:GetAttribute("AuditBaseMaterial")
    if type(baseM) == "string" and Enum.Material[baseM] then
        part.Material = Enum.Material[baseM]
    end
    local r = part:GetAttribute("AuditBaseColorR")
    local g = part:GetAttribute("AuditBaseColorG")
    local b = part:GetAttribute("AuditBaseColorB")
    if type(r) == "number" and type(g) == "number" and type(b) == "number" then
        part.Color = Color3.new(r, g, b)
    end
    local sa = part:FindFirstChildOfClass("SurfaceAppearance")
    if sa and sa:GetAttribute("AuditSaEnabled") == true then
        sa.Parent = part
    end
end

function WeaponStyle:_applySurface(part, matName)
    local sa = part:FindFirstChildOfClass("SurfaceAppearance")
    if sa and matName ~= "Default" then
        sa.Parent = nil
    end
end

function WeaponStyle:_apply(cfg)
    pcall(function()
        local parts = self:_weaponParts()
        for _, part in ipairs(parts) do
            self:_rememberBase(part)
            if not cfg or not cfg.enabled then
                self:_restorePart(part)
            else
                local matName = cfg.material
                if type(matName) ~= "string" or matName == "" or matName == "Default" then
                    self:_restorePart(part)
                else
                    local enumMat = Enum.Material[matName]
                    if enumMat then
                        self:_applySurface(part, matName)
                        part.Material = enumMat
                        local mp = self.app.materialPresets
                        local tint = mp and mp.tintFor(matName, part.Color) or part.Color
                        part.Color = tint
                    end
                end
            end
        end
    end)
end

function WeaponStyle:_unbindRender()
    if not self._renderBound then
        return
    end
    self._renderBound = false
    pcall(function()
        self.app.services.RunService:UnbindFromRenderStep(RENDER_STEP)
    end)
end

function WeaponStyle:start()
    self:_unbindRender()
    local rs = self.app.services.RunService
    self._renderBound = true
    rs:BindToRenderStep(RENDER_STEP, Enum.RenderPriority.Last.Value + 1, function()
        local live = self.app.config.weapon
        if live and live.enabled then
            self:_apply(live)
        end
    end)
    self:_apply(self.app.config.weapon)
end

function WeaponStyle:stop()
    self:_unbindRender()
    self:_apply({ enabled = false })
end

return WeaponStyle