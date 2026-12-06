local WeaponStyle = {}
WeaponStyle.__index = WeaponStyle

local RENDER_STEP = "AuditWeaponStyle"

local MATERIAL_TINT = {
    Neon = Color3.fromRGB(120, 220, 255),
    Glass = Color3.fromRGB(200, 235, 255),
    ForceField = Color3.fromRGB(160, 200, 255),
    Metal = Color3.fromRGB(190, 195, 205),
}

function WeaponStyle.new(app)
    return setmetatable({
        app = app,
        _renderBound = false,
        _wpHooked = false,
        _wpRestore = {},
        _viewmodelUtil = nil,
    }, WeaponStyle)
end

function WeaponStyle:_vmUtil()
    if self._viewmodelUtil then
        return self._viewmodelUtil
    end
    local audit = getgenv().BetaAudit
    if audit and audit.viewmodelUtil then
        self._viewmodelUtil = audit.viewmodelUtil
        return self._viewmodelUtil
    end
    return nil
end

function WeaponStyle:_weaponParts()
    local util = self:_vmUtil()
    if util and util.weaponParts then
        return util.weaponParts(workspace.CurrentCamera)
    end
    return {}
end

function WeaponStyle:_gameRequire(modScript)
    if not modScript then
        return nil
    end
    local req = (getgenv and getgenv().AUDIT_REQUIRE)
        or require
        or (getrenv and getrenv().require)
    if not req then
        return nil
    end
    local ok, mod = pcall(req, modScript)
    if ok then
        return mod
    end
    return nil
end

function WeaponStyle:_weaponPresentation()
    local rs = game:GetService("ReplicatedStorage")
    local shared = rs:FindFirstChild("Shared")
    local logic = shared and shared:FindFirstChild("Logic")
    local mod = logic and logic:FindFirstChild("WeaponPresentation")
    return self:_gameRequire(mod)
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
    if part:GetAttribute("AuditBaseColor") == nil then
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
    if not cfg then
        return
    end
    local parts = self:_weaponParts()
    local wantTrans = math.clamp(cfg.transparency or 0, 0, 1)
    for _, part in ipairs(parts) do
        self:_rememberBase(part)
        if not cfg.enabled then
            self:_restorePart(part)
        else
            part.Transparency = wantTrans
            part.LocalTransparencyModifier = wantTrans
            local matName = cfg.material
            if type(matName) == "string" and matName ~= "" and matName ~= "Default" then
                local enumMat = Enum.Material[matName]
                if enumMat then
                    self:_applySurface(part, matName)
                    part.Material = enumMat
                    local tint = MATERIAL_TINT[matName]
                    if tint then
                        part.Color = tint
                    end
                end
            else
                local baseM = part:GetAttribute("AuditBaseMaterial")
                if type(baseM) == "string" and Enum.Material[baseM] then
                    part.Material = Enum.Material[baseM]
                end
                local baseT = part:GetAttribute("AuditBaseTrans")
                if type(baseT) == "number" then
                    part.Transparency = baseT
                end
                part.LocalTransparencyModifier = wantTrans
            end
        end
    end
end

function WeaponStyle:_hookWpFn(wp, key)
    if type(wp[key]) ~= "function" then
        return
    end
    if self._wpRestore[key] then
        return
    end
    local oldFn = wp[key]
    local selfRef = self
    local function wrapped(...)
        local ret = oldFn(...)
        local live = selfRef.app.config.weapon
        if live and live.enabled then
            selfRef:_apply(live)
        end
        return ret
    end
    local replacement = wrapped
    if newcclosure then
        replacement = newcclosure(wrapped)
    end
    if hookfunction then
        pcall(hookfunction, oldFn, replacement)
        wp[key] = replacement
        self._wpRestore[key] = function()
            pcall(function()
                hookfunction(replacement, oldFn)
            end)
            wp[key] = oldFn
        end
    else
        wp[key] = replacement
        self._wpRestore[key] = function()
            wp[key] = oldFn
        end
    end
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

function WeaponStyle:_unhookPresentation()
    for _, restore in pairs(self._wpRestore) do
        pcall(restore)
    end
    self._wpRestore = {}
    self._wpHooked = false
end

function WeaponStyle:_hookPresentation()
    if self._wpHooked then
        return
    end
    local wp = self:_weaponPresentation()
    if type(wp) ~= "table" then
        return
    end
    self._wpHooked = true
    self:_hookWpFn(wp, "update")
    self:_hookWpFn(wp, "fraction")
end

function WeaponStyle:start()
    self:_unbindRender()
    self:_hookPresentation()
    local cfg = self.app.config.weapon
    if not cfg then
        return
    end
    local rs = self.app.services.RunService
    self._renderBound = true
    rs:BindToRenderStep(RENDER_STEP, Enum.RenderPriority.Last.Value + 1, function()
        local live = self.app.config.weapon
        if live and live.enabled then
            self:_apply(live)
        end
    end)
    self:_apply(cfg)
end

function WeaponStyle:stop()
    self:_unbindRender()
    self:_unhookPresentation()
    self:_apply({ enabled = false })
end

return WeaponStyle