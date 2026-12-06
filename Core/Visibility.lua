local Visibility = {}

function Visibility.rayVisible(origin, targetPos, ignoreList)
    local dir = targetPos - origin
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = ignoreList or {}
    params.IgnoreWater = true
    local hit = workspace:Raycast(origin, dir, params)
    if not hit then
        return true
    end
    local along = (hit.Position - origin).Magnitude
    local dist = dir.Magnitude
    return along >= dist - 1.5
end

function Visibility.canSeeCharacter(localChar, targetChar, extraIgnore)
    if not localChar or not targetChar then
        return false
    end
    local cam = workspace.CurrentCamera
    local from = cam and cam.CFrame.Position or localChar:GetPivot().Position
    local head = targetChar:FindFirstChild("Head")
    local hrp = targetChar:FindFirstChild("HumanoidRootPart")
    local aim = (head and head.Position) or (hrp and hrp.Position)
    if not aim then
        return false
    end
    local ignore = { localChar, targetChar, cam }
    if extraIgnore then
        for _, x in ipairs(extraIgnore) do
            ignore[#ignore + 1] = x
        end
    end
    return Visibility.rayVisible(from, aim, ignore)
end

return Visibility