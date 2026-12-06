[Audit] audit-0.19.3 deployed from AuditScript
-- Decompiled with Potassium's decompiler.

require("../Config/WeaponConfig");
local u1 = {
    None = 0,
    Low = 1,
    Medium = 2,
    High = 3
};
local u2 = {
    None = {
        stopping = 0,
        power = 0
    },
    Low = {
        stopping = 0.5,
        power = 0.8
    },
    Medium = {
        stopping = 1,
        power = 1
    },
    High = {
        stopping = 1.5,
        power = 1.2
    }
};
local u3 = {
    Glass = {
        resistance = 0.2,
        minTier = "Low"
    },
    Fabric = {
        resistance = 0.3333333333333333,
        minTier = "Low"
    },
    Wood = {
        resistance = 0.3333333333333333,
        minTier = "Low"
    },
    WoodPlanks = {
        resistance = 0.3333333333333333,
        minTier = "Low"
    },
    Concrete = {
        resistance = 1,
        minTier = "Medium"
    },
    Brick = {
        resistance = 1,
        minTier = "Medium"
    }
};
local u7 = {
    MAX_WALLS = 2,
    BASE_BUDGET = 1,

    sampleCurve = function(p4: number) -- Line: 53, Name: sampleCurve
        if p4 <= 0 then
            return 1;
        end;

        if p4 <= 1 then
            return 1 - p4 * 0.1;
        end;

        if p4 <= 25 then
            return 0.9 - (p4 - 1) / 24 * 0.3;
        end;

        if p4 <= 50 then
            return 0.6 - (p4 - 25) / 25 * 0.1;
        end;

        if p4 <= 99 then
            return 0.5 - (p4 - 50) / 49 * 0.2;
        end;

        return p4 >= 100 and 0 or (1 - (p4 - 99)) * 0.3;
    end,

    maxThickness = function(p5) -- Line: 73, Name: maxThickness
        -- upvalues: u2 (copy)
        local v6 = u2[p5];

        return (not v6 or v6.stopping <= 0) and 0 or v6.stopping * 1 / 0.3333333333333333;
    end
};

function u7.canPass(p8: string, p9: number, p10: any) -- Line: 81
    -- upvalues: u3 (copy), u2 (copy), u1 (copy), u7 (copy)
    local v11 = u3[p8];
    local v12 = u2[p10];

    if not (v11 and (v12 and u1[p10] >= u1[v11.minTier])) then
        return false, 0;
    end;

    local v13 = v12.stopping * 1;
    local v14 = p9 * v11.resistance;

    if v13 < v14 then
        return false, 0;
    end;

    local math_clamp_ret = math.clamp(v14 / v13 * 100, 0, 100);

    return true, u7.sampleCurve(math_clamp_ret) * v12.power;
end;

return u7;
