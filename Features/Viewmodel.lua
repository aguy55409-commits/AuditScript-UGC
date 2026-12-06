local Viewmodel = {}
Viewmodel.__index = Viewmodel

local NAME_HINTS = {
    "BanditViewmodel",
    "ViewModel",
    "Viewmodel",
    "viewmodel",
    "AbilityArms",
    "Weapon",
    "Gun",
    "FPWeapon",
    "FirstPerson",
    "HeldWeapon",
    "CurrentWeapon",
}

function Viewmodel.new(app)
    return setmetatable({
        app = app,
        _conn = nil,
        _bases = {},
        _lastScale = nil,
        _wpRestore = nil,
    }, Viewmodel)
end

function Viewmodel:_findRoots()
    local cam = workspace.CurrentCamera
    if not cam then
        return {}
    end
    local roots = {}
    for _, hint in ipairs(NAME_HINTS) do
        local inst = cam:FindFirstChild(hint)
        if inst and (inst:IsA("Model") or inst:IsA("Folder")) then
            roots[#roots + 1] = inst
        end
    end
    for _, child in ipairs(cam:GetChildren()) do
        if child:IsA("Model") then
            local n = string.lower(child.Name)
            if string.find(n, "viewmodel", 1, true) or child.Name == "AbilityArms" then
                roots[#roots + 1] = child
            elseif not string.find(n, "blur", 1, true)
                and not string.find(n, "effect", 1, true)
                and not string.find(n, "pickup", 1, true)
                and not string.find(n, "listener", 1, true)
            then
                roots[#roots + 1] = child
            end
        end
    end
    local seen = {}
    local out = {}
    for _, r in ipairs(roots) do
        if not seen[r] then
            seen[r] = true
            out[#out + 1] = r
        end
    end
    return out
end

function Viewmodel:_rememberBases(roots)
    for _, root in ipairs(roots) do
        if not self._bases[root] then
            self._bases[root] = root:GetPivot()
            for _, d in ipairs(root:GetDescendants()) do
                if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
                    if d:GetAttribute("AuditVmBaseTrans") == nil then
                        d:SetAttribute("AuditVmBaseTrans", d.Transparency)
                    end
                end
            end
        end
    end
end

function Viewmodel:_apply(cfg)
    local roots = self:_findRoots()
    if #roots == 0 then
        return false
    end
    self:_rememberBases(roots)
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
        local base = self._bases[root]
        if base then
            if root:IsA("Model") and math.abs(scale - (self._lastScale or 1)) > 0.02 then
                pcall(function()
                    root:ScaleTo(scale)
                end)
                self._lastScale = scale
                self._bases[root] = root:GetPivot()
                base = self._bases[root]
            end
            pcall(function()
                root:PivotTo(base * extra)
            end)
        end
        if cfg.hideArms then
            for _, d in ipairs(root:GetDescendants()) do
                local ln = string.lower(d.Name)
                if d:IsA("BasePart") and (string.find(ln, "arm", 1, true) or string.find(ln, "hand", 1, true)) then
                    d.Transparency = 1
                end
            end
        end
        for _, d in ipairs(root:GetDescendants()) do
            if d:IsA("BasePart") and alpha > 0 then
                local b = d:GetAttribute("AuditVmBaseTrans")
                if type(b) == "number" then
                    d.Transparency = math.clamp(b + alpha * (1 - b), 0, 1)
                else
                    d.Transparency = alpha
                end
            elseif d:IsA("BasePart") and alpha <= 0 then
                local b = d:GetAttribute("AuditVmBaseTrans")
                if type(b) == "number" then
                    d.Transparency = b
                end
            end
        end
    end
    return true
end

function Viewmodel:_reset()
    for root, base in pairs(self._bases) do
        if root.Parent then
            pcall(function()
                root:PivotTo(base)
            end)
            for _, d in ipairs(root:GetDescendants()) do
                if d:IsA("BasePart") then
                    local b = d:GetAttribute("AuditVmBaseTrans")
                    if type(b) == "number" then
                        d.Transparency = b
                    end
                end
            end
        end
    end
    self._bases = {}
    self._lastScale = nil
end

function Viewmodel:_installPresentationHook()
    if self._wpRestore then
        return
    end
    local RS = game:GetService("ReplicatedStorage")
    local shared = RS:FindFirstChild("Shared")
    local logic = shared and shared:FindFirstChild("Logic")
    local wpScript = logic and logic:FindFirstChild("WeaponPresentation")
    if not wpScript then
        return
    end
    local ok, wp = pcall(require, wpScript)
    if not ok or type(wp) ~= "table" or type(wp.update) ~= "function" then
        return
    end
    local orig = wp.update
    local viewmodel = self
    wp.update = function(...)
        local ret = orig(...)
        local cfg = viewmodel.app.config.viewmodel
        if cfg and cfg.enabled then
            viewmodel:_apply(cfg)
        end
        return ret
    end
    self._wpRestore = function()
        wp.update = orig
    end
end

function Viewmodel:_uninstallPresentationHook()
    if self._wpRestore then
        pcall(self._wpRestore)
        self._wpRestore = nil
    end
end

function Viewmodel:start()
    self:stop()
    local cfg = self.app.config.viewmodel
    if not cfg or not cfg.enabled then
        return
    end
    self:_installPresentationHook()
    self._conn = self.app.services.RunService.RenderStepped:Connect(function()
        local live = self.app.config.viewmodel
        if live and live.enabled then
            self:_apply(live)
        end
    end)
end

function Viewmodel:stop()
    self:_uninstallPresentationHook()
    if self._conn then
        self._conn:Disconnect()
        self._conn = nil
    end
    self:_reset()
end

return Viewmodel