-- Decompiled live via Potassium (PlaceId 126053292546368).

local u1 = require("./Env");
local u2 = require("./Rng");

return table.freeze({
    compute = function(p3: vector, p4: number, p5: number, p6: number, p7: number, p8: number, p9: number, p10: number)
        local v11 = u1.lookAt(u1.Vector3.zero, p3) * u1.CFrame.Angles(0, math.rad(-p5), 0) * u1.CFrame.Angles(math.rad(p4), 0, 0);
        local math_rad_ret = math.rad(p6);
        local math_tan_ret = math.tan(math_rad_ret);
        local math_rad_ret2 = math.rad(p7);
        local math_tan_ret2 = math.tan(math_rad_ret2);
        local v12 = u2.new(p9, p10);
        local v13 = {};

        for i = 1, math.max(1, p8) do
            local v14 = u2.next(v12) * 3.141592653589793 * 2;
            local v15 = u2.next(v12);
            local math_sqrt_ret = math.sqrt(v15);
            local v16 = v11.RightVector * (math.cos(v14) * math_sqrt_ret * math_tan_ret) + v11.UpVector * (math.sin(v14) * math_sqrt_ret * math_tan_ret2);
            table.insert(v13, (v11.LookVector + v16).Unit);
        end

        return v13;
    end
});