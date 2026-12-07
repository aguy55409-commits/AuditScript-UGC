--[[ Synthetic mouse1 for triggerbot — uses executor hooks or VirtualInputManager. ]]

local VirtualInput = {}

local function genvFn(name)
    local g = getgenv and getgenv()
    if g and type(g[name]) == "function" then
        return g[name]
    end
    local v = rawget(_G, name)
    if type(v) == "function" then
        return v
    end
    return nil
end

local function viewportCenter()
    local cam = workspace.CurrentCamera
    if not cam then
        return 0, 0
    end
    local vs = cam.ViewportSize
    return vs.X * 0.5, vs.Y * 0.5
end

function VirtualInput.setMouseButton1(down)
    down = down == true
    if down then
        local press = genvFn("mouse1press")
        if press then
            return pcall(press) == true
        end
    else
        local release = genvFn("mouse1release")
        if release then
            return pcall(release) == true
        end
    end

    local vim = game:GetService("VirtualInputManager")
    if not vim or type(vim.SendMouseButtonEvent) ~= "function" then
        return false
    end
    local x, y = viewportCenter()
    local ok = pcall(function()
        vim:SendMouseButtonEvent(x, y, 0, down, game, 0)
    end)
    return ok == true
end

function VirtualInput.click()
    local click = genvFn("mouse1click")
    if click then
        return pcall(click) == true
    end
    if not VirtualInput.setMouseButton1(true) then
        return false
    end
    task.wait(0.03)
    return VirtualInput.setMouseButton1(false)
end

function VirtualInput.releaseIfHeld(wasHeld)
    if wasHeld then
        VirtualInput.setMouseButton1(false)
    end
end

function VirtualInput.tapKey(keyCode)
    if typeof(keyCode) ~= "EnumItem" then
        return false
    end
    local press = genvFn("keypress")
    if press then
        local vk = keyCode.Value
        return pcall(press, vk) == true
    end
    local UIS = game:GetService("UserInputService")
    pcall(function()
        UIS:SendKeyEvent(true, keyCode, false, game)
        UIS:SendKeyEvent(false, keyCode, false, game)
    end)
    return true
end

return VirtualInput