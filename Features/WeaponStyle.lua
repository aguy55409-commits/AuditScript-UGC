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

function WeaponStyle:_weaponColor(cfg, fallback)
    if cfg.useCustomColor then
        local r = (cfg.colorR or 120) / 255
        local g = (cfg.colorG or 220) / 255
        local b = (cfg.colorB or 255) / 255
        return Color3.new(math.clamp(r, 0, 1), math.clamp(g, 0, 1), math.clamp(b, 0, 1))
    end
    local mp = self.app.materialPresets
    local matName = cfg.material
    if mp and type(matName) == "string" then
        return mp.tintFor(matName, fallback)
    end
    return fallback
end

function WeaponStyle:_rememberBase(part)
    if part:GetAttribute("AuditBaseTrans") == nil then
        part:SetAttribute("AuditBaseTrans", part.Transparency)
    end
    if part:GetAttribute("AuditBaseLTM") == nil then
        part:SetAttribute("AuditBaseLTM", part.LocalTransparencyModifier)
    end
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
    local baseT = part:GetAttribute("AuditBaseTrans")
    if type(baseT) == "number" then
        part.Transparency = baseT
    end
    local baseLtm = part:GetAttribute("AuditBaseLTM")
    if type(baseLtm) == "number" then
        part.LocalTransparencyModifier = baseLtm
    end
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
        local wantTrans = math.clamp(cfg.transparency or 0, 0, 1)
        for _, part in ipairs(parts) do
            self:_rememberBase(part)
            if not cfg.enabled then
                self:_restorePart(part)
            else
                part.Transparency = wantTrans
                if wantTrans > 0 then
                    part.LocalTransparencyModifier = wantTrans
                else
                    local baseLtm = part:GetAttribute("AuditBaseLTM")
                    part.LocalTransparencyModifier = type(baseLtm) == "number" and baseLtm or 0
                end
                local matName = cfg.material
                if type(matName) == "string" and matName ~= "" and matName ~= "Default" then
                    local enumMat = Enum.Material[matName]
                    if enumMat then
                        self:_applySurface(part, matName)
                        part.Material = enumMat
                    end
                end
                part.Color = self:_weaponColor(cfg, part.Color)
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