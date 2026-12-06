--[[ Module table hooks only — no hookfunction (causes C stack overflow in this game). ]]

local HookUtil = {}

function HookUtil.replace(owner, key, handler)
    if owner == nil or key == nil or type(handler) ~= "function" then
        return nil, nil
    end
    local orig = owner[key]
    if type(orig) ~= "function" then
        return nil, nil
    end

    local function replacement(...)
        return handler(orig, ...)
    end

    owner[key] = replacement

    local function restore()
        owner[key] = orig
    end

    return orig, restore
end

return HookUtil