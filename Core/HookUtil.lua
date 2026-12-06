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
    if hookfunction then
        local hooked = hookfunction(orig, replacement)
        owner[key] = hooked or replacement
        restore = function()
            pcall(function()
                hookfunction(hooked or replacement, orig)
            end)
            owner[key] = orig
        end
    else
        owner[key] = replacement
        restore = function()
            owner[key] = orig
        end
    end

    return orig, restore
end

return HookUtil