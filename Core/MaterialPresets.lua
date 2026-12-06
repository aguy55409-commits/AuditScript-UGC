local MaterialPresets = {}

MaterialPresets.ALL = {
    "Default",
    "Highlight",
    "Neon",
    "Glass",
    "ForceField",
    "Ice",
    "SmoothPlastic",
    "Plastic",
    "Metal",
    "DiamondPlate",
    "CorrodedMetal",
    "Foil",
    "Granite",
    "Marble",
    "Slate",
    "Concrete",
    "Brick",
    "Cobblestone",
    "Rock",
    "Basalt",
    "Limestone",
    "Pavement",
    "Pebble",
    "Asphalt",
    "Sand",
    "Snow",
    "Ground",
    "Grass",
    "LeafyGrass",
    "Glacier",
    "Mud",
    "Salt",
    "Wood",
    "WoodPlanks",
    "Fabric",
    "Leather",
    "Rubber",
    "Cardboard",
    "Carpet",
    "CeramicTiles",
    "ClayRoofTiles",
    "RoofShingles",
    "Plaster",
    "CrackedLava",
}

MaterialPresets.NAMES = MaterialPresets.ALL
MaterialPresets.WEAPON_NAMES = MaterialPresets.ALL

MaterialPresets.TINT = {
    Neon = Color3.fromRGB(120, 220, 255),
    Glass = Color3.fromRGB(200, 235, 255),
    ForceField = Color3.fromRGB(160, 200, 255),
    Metal = Color3.fromRGB(190, 195, 205),
    Ice = Color3.fromRGB(200, 240, 255),
    SmoothPlastic = Color3.fromRGB(220, 225, 235),
    Plastic = Color3.fromRGB(200, 210, 220),
    DiamondPlate = Color3.fromRGB(170, 180, 195),
    Foil = Color3.fromRGB(210, 215, 225),
    Marble = Color3.fromRGB(230, 230, 235),
    Granite = Color3.fromRGB(150, 150, 160),
    Slate = Color3.fromRGB(130, 140, 150),
    Concrete = Color3.fromRGB(160, 165, 170),
    Brick = Color3.fromRGB(170, 110, 90),
    Cobblestone = Color3.fromRGB(140, 135, 130),
    Rock = Color3.fromRGB(125, 120, 115),
    Basalt = Color3.fromRGB(70, 75, 85),
    Limestone = Color3.fromRGB(200, 195, 175),
    Pavement = Color3.fromRGB(100, 100, 105),
    Pebble = Color3.fromRGB(150, 145, 140),
    Asphalt = Color3.fromRGB(50, 52, 58),
    CorrodedMetal = Color3.fromRGB(140, 120, 100),
    Wood = Color3.fromRGB(160, 120, 80),
    WoodPlanks = Color3.fromRGB(150, 115, 75),
    Fabric = Color3.fromRGB(200, 100, 120),
    Leather = Color3.fromRGB(120, 80, 50),
    Rubber = Color3.fromRGB(40, 40, 45),
    Grass = Color3.fromRGB(80, 160, 70),
    LeafyGrass = Color3.fromRGB(70, 150, 60),
    Sand = Color3.fromRGB(210, 190, 130),
    Snow = Color3.fromRGB(240, 245, 250),
    Ground = Color3.fromRGB(130, 110, 90),
    Glacier = Color3.fromRGB(180, 220, 240),
    Mud = Color3.fromRGB(90, 70, 55),
    Salt = Color3.fromRGB(230, 230, 225),
    CrackedLava = Color3.fromRGB(255, 90, 30),
    Cardboard = Color3.fromRGB(180, 150, 110),
    Carpet = Color3.fromRGB(140, 60, 80),
    CeramicTiles = Color3.fromRGB(200, 210, 215),
    ClayRoofTiles = Color3.fromRGB(160, 85, 60),
    RoofShingles = Color3.fromRGB(80, 75, 70),
    Plaster = Color3.fromRGB(225, 220, 210),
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

function MaterialPresets.validName(name)
    if name == "Default" or name == "Highlight" then
        return true
    end
    return MaterialPresets.toEnum(name) ~= nil
end

return MaterialPresets