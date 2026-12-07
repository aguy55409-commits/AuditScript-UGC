local UITheme = {}

function UITheme.apply(Library)
    if not Library then
        return
    end
    local accent = Color3.fromRGB(64, 198, 255)
    local bg = Color3.fromRGB(14, 16, 22)
    local elem = Color3.fromRGB(22, 26, 36)
    if Library.AccentColor ~= nil then
        Library.AccentColor = accent
    end
    if Library.SetAccentColor then
        pcall(function()
            Library:SetAccentColor(accent)
        end)
    end
    pcall(function()
        if Library.UpdateColorsUsingRegistry then
            Library:UpdateColorsUsingRegistry()
        end
    end)
    if Library.FontColor then
        Library.FontColor = Color3.fromRGB(230, 236, 245)
    end
    if Library.MainColor then
        Library.MainColor = elem
    end
    if Library.BackgroundColor then
        Library.BackgroundColor = bg
    end
end

return UITheme