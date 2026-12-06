local WeaponStyle = {}
WeaponStyle.__index = WeaponStyle

local RENDER_STEP = "AuditWeaponStyle"

function WeaponStyle.new(app)
    return setmetatable({
        app = app,
        _bound = false,
    }, WeaponStyle)
end

function WeaponStyle:_weaponParts()
    local cam = workspace.CurrentCamera
    if not cam then
        return {}
    end
    local parts = {}
    for _, child in ipairs(cam:GetChildren()) do
        if child:IsA("Model") then
            local n = string.lower(child.Name)
            if string.find(n, "viewmodel", 1, true) or child.Name == "AbilityArms" then
                for _, d in ipairs(child:GetDescendants()) do
                    if d:IsA("BasePart") or d:IsA("MeshPart") then
                        parts[#parts + 1] = d
                    end
                end
            end
        end
    end
    return parts
end

function WeaponStyle:_rememberBase(part)
    if part:GetAttribute("AuditBaseTrans") == nil then
        part:SetAttribute("AuditBaseTrans", part.Transparency)
    end
    if part:GetAttribute("AuditBaseMaterial") == nil then
        part:SetAttribute("AuditBaseMaterial", part.Material.Name)
    end
end

function WeaponStyle:_restorePart(part)
    local baseT = part:GetAttribute("AuditBaseTrans")
    if type(baseT) == "number" then
        part.Transparency = baseT
    end
    local baseM = part:GetAttribute("AuditBaseMaterial")
    if type(baseM) == "string" and Enum.Material[baseM] then
        part.Material = Enum.Material[baseM]
    end
end

function WeaponStyle:_apply(cfg)
    if not cfg then
        return
    end
    local parts = self:_weaponParts()
    for _, part in ipairs(parts) do
        self:_rememberBase(part)
        if not cfg.enabled then
            self:_restorePart(part)
        else
            part.Transparency = math.clamp(cfg.transparency or 0, 0, 1)
            local matName = cfg.material
            if type(matName) == "string" and matName ~= "" and matName ~= "Default" then
                local enumMat = Enum.Material[matName]
                if enumMat then
                    part.Material = enumMat
                end
            else
                local baseM = part:GetAttribute("AuditBaseMaterial")
                if type(baseM) == "string" and Enum.Material[baseM] then
                    part.Material = Enum.Material[baseM]
                end
            end
        end
    end
end

function WeaponStyle:start()
    self:stop()
    local cfg = self.app.config.weapon
    if not cfg then
        return
    end
    local rs = self.app.services.RunService
    if not self._bound then
        self._bound = true
        rs:BindToRenderStep(RENDER_STEP, Enum.RenderPriority.Last.Value, function()
            local live = self.app.config.weapon
            if live then
                self:_apply(live)
            end
        end)
    end
    self:_apply(cfg)
end

function WeaponStyle:stop()
    if self._bound then
        self._bound = false
        pcall(function()
            self.app.services.RunService:UnbindFromRenderStep(RENDER_STEP)
        end)
    end
    local cfg = self.app.config.weapon
    if cfg then
        cfg.enabled = false
    end
    self:_apply({ enabled = false })
end

return WeaponStyle