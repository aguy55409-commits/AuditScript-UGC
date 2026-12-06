local ReportLog = {}
ReportLog.__index = ReportLog

function ReportLog.new()
    return setmetatable({
        _lines = {},
        _max = 500,
    }, ReportLog)
end

function ReportLog:add(category, message)
    local line = string.format("[%s] %s — %s", os.date("%H:%M:%S"), tostring(category), tostring(message))
    table.insert(self._lines, line)
    if #self._lines > self._max then
        table.remove(self._lines, 1)
    end
    print("[AuditReport]", line)
end

function ReportLog:summary(config)
    local cfg = config or {}
    local place = cfg.place or {}
    local lines = {
        "=== Beta Security Audit Session ===",
        "Game: " .. tostring(place.gameName or "?"),
        "PlaceId: " .. tostring(game.PlaceId),
        "Lines: " .. tostring(#self._lines),
        "",
    }
    for _, ln in ipairs(self._lines) do
        lines[#lines + 1] = ln
    end
    return table.concat(lines, "\n")
end

function ReportLog:clear()
    self._lines = {}
end

return ReportLog