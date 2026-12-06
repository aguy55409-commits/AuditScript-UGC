--[[ Client ray pierce for wallbang — workspace:Raycast / Blockcast via namecall or table hook. ]]

local PierceRaycast = {
    _active = false,
    _depth = 0,
    _restore = nil,
    _origRaycast = nil,
}

local MAX_PIERCE = 20

function PierceRaycast.setActive(on)
    PierceRaycast._active = on == true
end

function PierceRaycast.isActive()
    if PierceRaycast._active or PierceRaycast._depth > 0 then
        return true
    end
    local audit = getgenv().BetaAudit
    local cfg = audit and audit.config and audit.config.aim
    if not cfg or not cfg.wallbang then
        return false
    end
    local pp = audit.placeProfile
    return pp and pp._inPredictShot == true
end

local function humanoidFromHit(hit)
    local inst = hit and hit.Instance
    if not inst then
        return nil
    end
    local model = inst:FindFirstAncestorOfClass("Model")
    if not model then
        return nil
    end
    local hum = model:FindFirstChildOfClass("Humanoid")
    if hum and hum.Health > 0 then
        return model
    end
    return nil
end

function PierceRaycast.getRawRaycast()
    local g = getgenv()
    g.AUDIT_ORIG = g.AUDIT_ORIG or {}
    if type(g.AUDIT_ORIG.raycast) ~= "function" then
        g.AUDIT_ORIG.raycast = workspace.Raycast
    end
    return g.AUDIT_ORIG.raycast
end

function PierceRaycast.castPierce(origin, direction, maxRange, lpChar)
    if typeof(origin) ~= "Vector3" or typeof(direction) ~= "Vector3" then
        return nil
    end
    local dist = maxRange or direction.Magnitude
    if dist < 0.05 then
        return nil
    end
    local dir = direction.Magnitude > 0.05 and direction.Unit * dist or direction
    local orig = PierceRaycast.getRawRaycast()
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = lpChar and { lpChar } or {}
    local function ray(o, d, p)
        return orig(workspace, o, d, p)
    end
    PierceRaycast._depth += 1
    local hit = PierceRaycast.pierceCast(ray, origin, dir, params, lpChar)
    PierceRaycast._depth -= 1
    return hit
end

function PierceRaycast.pierceCast(origFn, origin, direction, params, lpChar)
    PierceRaycast._depth += 1
    local ok, result = pcall(function()
        local dir = direction
        local dist = dir.Magnitude
        if dist < 0.05 then
            return origFn(origin, direction, params)
        end
        local unit = dir.Unit
        local pos = origin
        local left = dist
        for _ = 1, MAX_PIERCE do
            local hit = origFn(pos, unit * left, params)
            if not hit then
                return nil
            end
            local inst = hit.Instance
            local humChar = humanoidFromHit(hit)
            if humChar then
                if lpChar and humChar == lpChar then
                    pos = hit.Position + unit * 0.06
                else
                    return hit
                end
            elseif inst and lpChar and inst:IsDescendantOf(lpChar) then
                pos = hit.Position + unit * 0.06
            else
                local traveled = math.max((hit.Position - pos).Magnitude, 0.01)
                left -= traveled
                if left <= 0.1 then
                    return hit
                end
                pos = hit.Position + unit * 0.12
            end
        end
        return origFn(origin, direction, params)
    end)
    PierceRaycast._depth -= 1
    if ok then
        return result
    end
    return origFn(origin, direction, params)
end

local function shouldIntercept(self, method)
    if not PierceRaycast.isActive() then
        return false
    end
    if method ~= "Raycast" and method ~= "Blockcast" and method ~= "Spherecast" then
        return false
    end
    if typeof(self) ~= "Instance" then
        return false
    end
    if self == workspace then
        return true
    end
    local cls = self.ClassName
    return cls == "Workspace" or cls == "WorldRoot"
end

function PierceRaycast.install()
    if PierceRaycast._restore then
        return true
    end
    local g = getgenv()
    g.AUDIT_ORIG = g.AUDIT_ORIG or {}
    local lp = game:GetService("Players").LocalPlayer

    local hm = hookmetamethod or (g and g.hookmetamethod)
    if type(hm) == "function" and type(getnamecallmethod) == "function" then
        local oldNc
        oldNc = hm(game, "__namecall", function(self, ...)
            local method = getnamecallmethod()
            if shouldIntercept(self, method) then
                local args = { ... }
                local origin, direction, params = args[1], args[2], args[3]
                if typeof(origin) == "Vector3" and typeof(direction) == "Vector3" then
                    local origCall = function(o, d, p)
                        return oldNc(self, o, d, p)
                    end
                    local char = lp and lp.Character
                    return PierceRaycast.pierceCast(origCall, origin, direction, params, char)
                end
            end
            return oldNc(self, ...)
        end)
        PierceRaycast._restore = function()
            if oldNc then
                pcall(hm, game, "__namecall", oldNc)
            end
            PierceRaycast._restore = nil
        end
        return true
    end

    local orig = g.AUDIT_ORIG.raycast
    if type(orig) ~= "function" then
        orig = workspace.Raycast
        g.AUDIT_ORIG.raycast = orig
    end
    PierceRaycast._origRaycast = orig
    local function hooked(origin, direction, params)
        if not PierceRaycast.isActive() then
            return orig(origin, direction, params)
        end
        local char = lp and lp.Character
        return PierceRaycast.pierceCast(orig, origin, direction, params, char)
    end
    local pinOk = pcall(function()
        workspace.Raycast = hooked
    end)
    if not pinOk then
        local hf = g.hookfunction
        if type(hf) == "function" then
            pcall(function()
                g.AUDIT_ORIG.raycastHooked = hf(workspace.Raycast, hooked)
            end)
        else
            return false
        end
    end
    PierceRaycast._restore = function()
        pcall(function()
            workspace.Raycast = orig
        end)
        PierceRaycast._restore = nil
    end
    return true
end

function PierceRaycast.release()
    PierceRaycast.setActive(false)
    if PierceRaycast._restore then
        pcall(PierceRaycast._restore)
    end
end

return PierceRaycast