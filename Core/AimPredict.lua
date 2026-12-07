local AimPredict = {}

function AimPredict.partVelocity(part)
    if not part or not part:IsA("BasePart") then
        return Vector3.zero
    end
    local ok, vel = pcall(function()
        return part.AssemblyLinearVelocity
    end)
    if ok and typeof(vel) == "Vector3" then
        return vel
    end
    return Vector3.zero
end

function AimPredict.leadPosition(part, origin, leadMs, bulletSpeed)
    if not part or typeof(origin) ~= "Vector3" then
        return part and part.Position or nil
    end
    local pos = part.Position
    local ms = math.clamp(tonumber(leadMs) or 0, 0, 400)
    if ms <= 0 then
        return pos
    end
    local vel = AimPredict.partVelocity(part)
    if vel.Magnitude < 0.5 then
        return pos
    end
    local dist = (pos - origin).Magnitude
    local speed = math.clamp(tonumber(bulletSpeed) or 2800, 400, 8000)
    local travel = dist / speed
    local t = ms / 1000 + travel
    return pos + vel * t
end

return AimPredict