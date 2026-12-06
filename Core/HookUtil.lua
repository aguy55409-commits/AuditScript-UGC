--[[ Table replacement plus hookfunction for frozen module exports. ]]

local HookUtil = {}

function HookUtil.hookClosure(orig, handler)
    if type(orig) ~= "function" or type(handler) ~= "function" then
        return nil, nil
    end
    local hf = hookfunction or (getgenv and getgenv().hookfunction)
    if type(hf) ~= "function" then
        return nil, nil
    end
    local old
    old = hf(orig, function(...)
        return handler(old, ...)
    end)
    return orig, function()
        pcall(hf, orig, old)
    end
end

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

    local ok = pcall(function()
        owner[key] = replacement
    end)
    if not ok then
        return nil, nil
    end

    local function restore()
        pcall(function()
            owner[key] = orig
        end)
    end

    return orig, restore
end

return HookUtil