--[[
  AuditScript entry — downloads latest from GitHub main, then runs init.

  loadstring(game:HttpGet("https://raw.githubusercontent.com/aguy55409-commits/AuditScript-UGC/main/entry.lua?nocache=" .. tostring(os.time()) .. "_" .. tostring(math.random(1, 1e9))))()
]]

local REPO = "aguy55409-commits/AuditScript-UGC"
local BRANCH = "main"
local LOCAL_ROOT = "AuditScript"

local function forceRestoreAuditHooks()
    local g = getgenv()
    pcall(function()
        local shared = game:GetService("ReplicatedStorage"):FindFirstChild("Shared")
        if not shared then
            return
        end
        local req = g.AUDIT_REQUIRE or require or (getrenv and getrenv().require)
        if not req then
            return
        end
        local net = req(shared.Net)
        local cws = req(shared.Logic.ClientWeaponState)
        local o = g.AUDIT_ORIG
        if type(o) == "table" then
            if type(o.netEvent) == "function" then
                net.event = o.netEvent
            end
            if type(o.predictShot) == "function" then
                cws.predictShot = o.predictShot
            end
        end
    end)
    g.AUDIT_ORIG = nil
end

forceRestoreAuditHooks()

local Http = game:GetService("HttpService")

local function bust(url)
    local sep = string.find(url, "?", 1, true) and "&" or "?"
    return url
        .. sep
        .. "auditcache="
        .. tostring(os.time())
        .. "_"
        .. tostring(math.random(1, 1e9))
end

local function httpGet(url)
    local target = bust(url)
    local req = (syn and syn.request)
        or (http and http.request)
        or (fluxus and fluxus.request)
        or request
    if req then
        local ok, res = pcall(function()
            return req({
                Url = target,
                Method = "GET",
                Headers = {
                    ["Cache-Control"] = "no-cache, no-store, must-revalidate",
                    Pragma = "no-cache",
                },
            })
        end)
        if ok and res and res.Body and #res.Body > 0 then
            return res.Body
        end
    end
    if game.HttpGet then
        return game:HttpGet(target)
    end
    return game:HttpGetAsync(target)
end

local function latestCommitRef()
    local ok, json = pcall(function()
        return httpGet("https://api.github.com/repos/" .. REPO .. "/commits/" .. BRANCH)
    end)
    if not ok or type(json) ~= "string" or json == "" then
        return BRANCH
    end
    local data = nil
    pcall(function()
        data = Http:JSONDecode(json)
    end)
    if data and type(data.sha) == "string" and #data.sha >= 7 then
        return data.sha
    end
    return BRANCH
end

local function rawFileUrl(gitRef, relPath)
    return string.format(
        "https://raw.githubusercontent.com/%s/%s/%s",
        REPO,
        gitRef,
        relPath
    )
end

local function ensureTree()
    if not isfolder(LOCAL_ROOT) then
        makefolder(LOCAL_ROOT)
    end
    for _, sub in ipairs({ "Core", "Config", "Features", "UI", "dev" }) do
        local p = LOCAL_ROOT .. "/" .. sub
        if not isfolder(p) then
            makefolder(p)
        end
    end
end

local function writeLocal(rel, body)
    if type(body) ~= "string" or body == "" then
        return false
    end
    writefile(LOCAL_ROOT .. "/" .. rel, body)
    return true
end

local function deployFromManifest(gitRef)
    local manifestSrc = httpGet(rawFileUrl(gitRef, "deploy_manifest.json"))
    if type(manifestSrc) ~= "string" or #manifestSrc < 4 then
        return false, "no manifest"
    end
    local manifest = nil
    local decodeOk = pcall(function()
        manifest = Http:JSONDecode(manifestSrc)
    end)
    if not decodeOk or type(manifest) ~= "table" or type(manifest.files) ~= "table" then
        return false, "bad manifest"
    end
    local version = manifest.version or "latest"
    getgenv().AUDIT_VERSION = version
    getgenv().AUDIT_GIT_REF = gitRef
    ensureTree()
    for _, rel in ipairs(manifest.files) do
        if type(rel) ~= "string" or rel == "" then
            return false, "bad manifest entry"
        end
        local body = httpGet(rawFileUrl(gitRef, rel))
        if not writeLocal(rel, body) then
            return false, "empty file: " .. rel
        end
    end
    writefile(LOCAL_ROOT .. "/VERSION.txt", tostring(version))
    return true, version
end

local function unloadPreviousAudit()
    forceRestoreAuditHooks()
    local g = getgenv()
    if g.BetaAudit and g.BetaAudit.placeProfile and g.BetaAudit.placeProfile.dispose then
        pcall(function()
            g.BetaAudit.placeProfile.dispose()
        end)
    end
    g.BetaAudit = nil
end

local function runInit()
    unloadPreviousAudit()
    getgenv().AUDIT_ROOT = LOCAL_ROOT
    getgenv().AUDIT_LOAD = loadstring or load
    getgenv().AUDIT_REQUIRE = require or (getrenv and getrenv().require)
    if not readfile then
        error("[Audit] readfile required after deploy")
    end
    local initPath = LOCAL_ROOT .. "/init.lua"
    local src = readfile(initPath)
    if not src or src == "" then
        error("[Audit] init.lua missing after deploy")
    end
    local loader = getgenv().AUDIT_LOAD or loadstring or load
    if not loader then
        error("[Audit] loadstring/load required")
    end
    local chunk, err = loader(src, initPath)
    if not chunk then
        error("[Audit] failed to compile init.lua: " .. tostring(err))
    end
    chunk()
end

local gitRef = latestCommitRef()
getgenv().AUDIT_GIT_REF = gitRef
print("[Audit] auto-update from", REPO, "@" .. tostring(gitRef))

local ok, detail = deployFromManifest(gitRef)
if not ok and gitRef ~= BRANCH then
    ok, detail = deployFromManifest(BRANCH)
    if ok then
        gitRef = BRANCH
        getgenv().AUDIT_GIT_REF = gitRef
    end
end

if not ok then
    error("[Audit] deploy failed: " .. tostring(detail))
end

print("[Audit] deployed", tostring(detail))
runInit()