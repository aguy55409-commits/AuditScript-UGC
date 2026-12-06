-- Decompiled with Potassium's decompiler.

require("../Config/WeaponConfig");
local v6 = {
    band = function(p1: number, p2: boolean, p3: boolean?, p4: boolean?, p5: number?) -- Line: 22, Name: band
        return p4 and "Still" or (p5 == nil and (p2 and (p1 < 6.63025 and "Still" or (p3 and "Walk" or (p1 <= 12.055 and "Walk" or "Run"))) or "Air") or (p5 < 6.63025 and "Still" or "Walk"));
    end
};

local function movementError(p7: any, p8: string) -- Line: 45
    if p8 == "Air" then
        return p7.air;
    end;

    if p8 == "Run" then
        return p7.run;
    end;

    return p8 ~= "Walk" and 0 or p7.walk;
end;

function v6.statsFor(p9: any, p10: any, p11: boolean?) -- Line: 58
    if p10 then
        return p10.spread;
    end;

    local ads = p9.ads;

    if p11 and (ads and ads.spread) then
        return ads.spread;
    end;

    return p9.spread;
end;

function v6.totalError(p12: any, p13: string, p14: boolean, p15: number) -- Line: 74
    local v16;

    if p13 == "Air" then
        v16 = p12.air;
    elseif p13 == "Run" then
        v16 = p12.run;
    else
        v16 = p13 ~= "Walk" and 0 or p12.walk;
    end;

    local v17 = p12.base * (p14 and 0.8 or 1) + v16 * (p14 and 0.5 or 1);

    return v17 + p15 * 0.15, v17 + p15 * 0.25;
end;

function v6.shotBloom(p18: any, p19: number, p20: number) -- Line: 89
    local v21 = p18.bloomStart or 1;

    if p20 < v21 - 1 then
        return 0, 0;
    end;

    local v22 = v21 > p20 and 0 or p19;

    return v22, math.min(p18.bloomMax, v22 + p18.bloomPerShot);
end;

function v6.bloomAt(p23: any, p24: number, p25: number) -- Line: 100
    local math_clamp_ret = math.clamp(p25 - (p23.burstReset or 0.35), 0, 60);

    return math.max(0, p24 - p23.bloomRecovery * math_clamp_ret);
end;

return table.freeze(v6);
-- Decompiled with Potassium's decompiler.

require("../Config/WeaponConfig");
local v6 = {
    band = function(p1: number, p2: boolean, p3: boolean?, p4: boolean?, p5: number?) -- Line: 22, Name: band
        return p4 and "Still" or (p5 == nil and (p2 and (p1 < 6.63025 and "Still" or (p3 and "Walk" or (p1 <= 12.055 and "Walk" or "Run"))) or "Air") or (p5 < 6.63025 and "Still" or "Walk"));
    end
};

local function movementError(p7: any, p8: string) -- Line: 45
    if p8 == "Air" then
        return p7.air;
    end;

    if p8 == "Run" then
        return p7.run;
    end;

    return p8 ~= "Walk" and 0 or p7.walk;
end;

function v6.statsFor(p9: any, p10: any, p11: boolean?) -- Line: 58
    if p10 then
        return p10.spread;
    end;

    local ads = p9.ads;

    if p11 and (ads and ads.spread) then
        return ads.spread;
    end;

    return p9.spread;
end;

function v6.totalError(p12: any, p13: string, p14: boolean, p15: number) -- Line: 74
    local v16;

    if p13 == "Air" then
        v16 = p12.air;
    elseif p13 == "Run" then
        v16 = p12.run;
    else
        v16 = p13 ~= "Walk" and 0 or p12.walk;
    end;

    local v17 = p12.base * (p14 and 0.8 or 1) + v16 * (p14 and 0.5 or 1);

    return v17 + p15 * 0.15, v17 + p15 * 0.25;
end;

function v6.shotBloom(p18: any, p19: number, p20: number) -- Line: 89
    local v21 = p18.bloomStart or 1;

    if p20 < v21 - 1 then
        return 0, 0;
    end;

    local v22 = v21 > p20 and 0 or p19;

    return v22, math.min(p18.bloomMax, v22 + p18.bloomPerShot);
end;

function v6.bloomAt(p23: any, p24: number, p25: number) -- Line: 100
    local math_clamp_ret = math.clamp(p25 - (p23.burstReset or 0.35), 0, 60);

    return math.max(0, p24 - p23.bloomRecovery * math_clamp_ret);
end;

return table.freeze(v6);
