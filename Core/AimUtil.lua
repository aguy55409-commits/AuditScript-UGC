local AimUtil = {}

function AimUtil.lookAtPosition(cam, targetPos, template)
    if not cam or not targetPos then
        return template or {}
    end
    local from = cam.CFrame.Position
    local delta = targetPos - from
    if delta.Magnitude < 0.05 then
        return type(template) == "table" and template or {}
    end
    local dir = delta.Unit
    local out = {}
    if type(template) == "table" then
        if table.clone then
            out = table.clone(template)
        else
            for k, v in pairs(template) do
                out[k] = v
            end
        end
    end
    out.x, out.y, out.z = dir.X, dir.Y, dir.Z
    out.lookX, out.lookY, out.lookZ = dir.X, dir.Y, dir.Z
    out.forward = dir
    out.direction = dir
    out.dir = dir
    out.yaw = math.atan2(-dir.X, -dir.Z)
    out.pitch = math.asin(math.clamp(dir.Y, -1, 1))
    return out
end

return AimUtil