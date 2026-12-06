local Visibility = {}

local function appendIgnore(list, inst)
    if inst then
        list[#list + 1] = inst
    end
end

local function buildIgnore(localChar, targetChar, cam)
    local ignore = { localChar, targetChar }
    appendIgnore(ignore, cam)
    if cam then
        for _, child in ipairs(cam:GetChildren()) do
            ignore[#ignore + 1] = child
        end
    end
    return ignore
end

function Visibility.rayVisible(origin, targetPos, ignoreList)
    local delta = targetPos - origin
    local dist = delta.Magnitude
    if dist < 0.05 then
        return true
    end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = ignoreList or {}
    params.IgnoreWater = true
    local hit = workspace:Raycast(origin, delta, params)
    if not hit then
        return true
    end
    return (hit.Position - origin).Magnitude >= dist - 1.25
end

function Visibility.canSeePartFromCamera(_localChar, targetChar, targetPart)
    local cam = workspace.CurrentCamera
    if not cam or not targetChar or not targetPart then
        return false
    end
    local ignore = { targetChar, cam }
    for _, child in ipairs(cam:GetChildren()) do
        ignore[#ignore + 1] = child
    end
    local lp = game.Players.LocalPlayer
    if lp and lp.Character then
        ignore[#ignore + 1] = lp.Character
    end
    return Visibility.rayVisible(cam.CFrame.Position, targetPart.Position, ignore)
end

function Visibility.canSeeCharacterPart(localChar, targetChar, targetPart)
    if not localChar or not targetChar or not targetPart then
        return false
    end
    local fromPart = localChar:FindFirstChild("Head") or localChar:FindFirstChild("HumanoidRootPart")
    if not fromPart then
        return false
    end
    local cam = workspace.CurrentCamera
    local ignore = buildIgnore(localChar, targetChar, cam)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = ignore
    params.IgnoreWater = true
    local origin = fromPart.Position
    local delta = targetPart.Position - origin
    local dist = delta.Magnitude
    if dist < 0.05 then
        return true
    end
    local hit = workspace:Raycast(origin, delta, params)
    if not hit then
        return true
    end
    if hit.Instance:IsDescendantOf(targetChar) then
        return true
    end
    return false
end

function Visibility.canSeeCharacter(localChar, targetChar, extraIgnore)
    if not localChar or not targetChar then
        return false
    end
    local head = targetChar:FindFirstChild("Head")
    local torso = targetChar:FindFirstChild("UpperTorso") or targetChar:FindFirstChild("Torso")
    local part = head or torso or targetChar:FindFirstChild("HumanoidRootPart")
    if not part then
        return false
    end
    local ignore = buildIgnore(localChar, targetChar, workspace.CurrentCamera)
    if extraIgnore then
        for _, x in ipairs(extraIgnore) do
            ignore[#ignore + 1] = x
        end
    end
    local fromPart = localChar:FindFirstChild("Head") or localChar:FindFirstChild("HumanoidRootPart")
    if not fromPart then
        return false
    end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = ignore
    params.IgnoreWater = true
    local origin = fromPart.Position
    local delta = part.Position - origin
    local dist = delta.Magnitude
    if dist < 0.05 then
        return true
    end
    local hit = workspace:Raycast(origin, delta, params)
    if not hit then
        return true
    end
    return hit.Instance:IsDescendantOf(targetChar)
end

return Visibility