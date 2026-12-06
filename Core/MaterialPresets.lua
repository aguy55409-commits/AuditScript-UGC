local MaterialPresets = {}

MaterialPresets.NAMES = {
    "Default",
    "Highlight",
    "Neon",
    "Glass",
    "ForceField",
    "Ice",
    "SmoothPlastic",
    "Metal",
    "DiamondPlate",
    "Granite",
    "Marble",
    "Slate",
    "Concrete",
    "Plastic",
    "Foil",
    "Fabric",
    "Wood",
    "CorrodedMetal",
    "Grass",
    "Sand",
}

MaterialPresets.WEAPON_NAMES = {
    "Default",
    "Neon",
    "Glass",
    "ForceField",
    "Ice",
    "SmoothPlastic",
    "Metal",
    "DiamondPlate",
    "Foil",
    "Plastic",
    "Marble",
    "Granite",
}

MaterialPresets.TINT = {
    Neon = Color3.fromRGB(120, 220, 255),
    Glass = Color3.fromRGB(200, 235, 255),
    ForceField = Color3.fromRGB(160, 200, 255),
    Metal = Color3.fromRGB(190, 195, 205),
    Ice = Color3.fromRGB(200, 240, 255),
    SmoothPlastic = Color3.fromRGB(220, 225, 235),
    DiamondPlate = Color3.fromRGB(170, 180, 195),
    Foil = Color3.fromRGB(210, 215, 225),
    Plastic = Color3.fromRGB(200, 210, 220),
    Marble = Color3.fromRGB(230, 230, 235),
    Granite = Color3.fromRGB(150, 150, 160),
    Slate = Color3.fromRGB(130, 140, 150),
    Concrete = Color3.fromRGB(160, 165, 170),
    CorrodedMetal = Color3.fromRGB(140, 120, 100),
    Wood = Color3.fromRGB(160, 120, 80),
    Fabric = Color3.fromRGB(200, 100, 120),
    Grass = Color3.fromRGB(80, 160, 70),
    Sand = Color3.fromRGB(210, 190, 130),
}

function MaterialPresets.toEnum(name)
    if type(name) ~= "string" or name == "" or name == "Default" or name == "Highlight" then
        return nil
    end
    return Enum.Material[name]
end

function MaterialPresets.tintFor(name, fallback)
    if type(name) ~= "string" then
        return fallback
    end
    return MaterialPresets.TINT[name] or fallback
end

return MaterialPresets