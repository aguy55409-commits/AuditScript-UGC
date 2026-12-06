--[[ Executor-safe function hooks (table assign + hookfunction when available). ]]

local HookUtil = {}

function HookUtil.isCallable(fn)
    return type(fn) == "function"
end

function HookUtil.replace(owner, key, handler)
    if owner == nil or key == nil or type(handler) ~= "function" then
        return nil, nil
    end
    local orig = owner[key]
    if not HookUtil.isCallable(orig) then
        return nil, nil
    end

    local function dispatch(...)
        return handler(orig, ...)
    end

    local replacement = dispatch
    if newcclosure then
        replacement = newcclosure(dispatch)
    end

    local restore = nil
    local installed = replacement

    if hookfunction then
        local ok, hooked = pcall(hookfunction, orig, replacement)
        if ok and hooked then
            installed = hooked
            owner[key] = hooked
        else
            owner[key] = replacement
        end
    else
        owner[key] = replacement
    end

    restore = function()
        if hookfunction then
            pcall(function()
                hookfunction(installed, orig)
            end)
        end
        owner[key] = orig
    end

    return orig, restore
end

return HookUtil