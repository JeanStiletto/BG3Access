-- What the graph answers to a press or a link, on screens too small for a test file of their own.
-- The objects behave as the game's do (tests/game-fixture.lua); each part says where its shape is from.
local root = assert(arg[1])
local checks = 0
local function check(ok, message) checks = checks + 1; assert(ok, message) end
local game = assert(loadfile(root .. "/tests/game-fixture.lua"))().new()
local node = game.view
local canvas = node("Canvas")
local LOCA = {}
assert(loadfile(root .. "/tests/localization-fixture.lua"))().install(root, "English", LOCA)
Ext.Graph = game.graph(function() return canvas end)
Ext.Utils.MonotonicTime = function() return 0 end
_P = function() end
A11y = assert(loadfile(root .. "/lua/a11y-menu.lua"))()
Pad = assert(loadfile(root .. "/lua/a11y-pad.lua"))()
Tooltips = assert(loadfile(root .. "/lua/a11y-tooltips.lua"))()
TooltipSource = assert(loadfile(root .. "/lua/a11y-tooltip-source.lua"))()
Glossary = assert(loadfile(root .. "/lua/a11y-glossary.lua"))()
GlossaryData = assert(loadfile(root .. "/lua/a11y-glossarydata.lua"))()
local Host = assert(loadfile(root .. "/lua/a11y-graph-host.lua"))()

-- A link to a condition whose text has gaps. Names, handles and parameters are the game's
-- (Status_KNOCKED_DOWN.txt, Status_BOOST.txt), the texts those of english.xml, shortened.
do
    LOCA.hf436e702gfa14g45aagabaeg6fa3d54c1061 = "Prone"
    LOCA.hfe0869e3g3954g4eb1g915agd39ade42ecde = "Attacks against a Prone creature have <LSTag Tooltip=\"Advantage\">"
        .. "Advantage</LSTag> if they're made within [1] of the creature."
    LOCA.h978e1507gf90eg49b5ga5f8g5b1c0548d77f = "Burning"
    LOCA.h749103c1g241dg4d07g923eg977717a2d981 = "Takes [1] per turn."
    LOCA.hb5a027a4g2934g40bfga5e1g7cb821264ea9 = "Raging"
    LOCA.h87a4cfdbg2ba1g4a61gbbe7g540a2571f03b = "Deals an additional [1] damage."
    local stats = {
        PRONE = { "hf436e702gfa14g45aagabaeg6fa3d54c1061;1", "hfe0869e3g3954g4eb1g915agd39ade42ecde;3", "Distance(3)" },
        BURNING = { "h978e1507gf90eg49b5ga5f8g5b1c0548d77f;1", "h749103c1g241dg4d07g923eg977717a2d981;4", "DealDamage(1d4,Fire)" },
        RAGE = { "hb5a027a4g2934g40bfga5e1g7cb821264ea9;2", "h87a4cfdbg2ba1g4a61gbbe7g540a2571f03b;14", "LevelMapValue(RageDamage)" },
    }
    Ext.Stats = { Get = function(name)
        local s = stats[name]
        return s and game.hand(game.struct("stats::Object", { DisplayName = s[1], Description = s[2], DescriptionParams = s[3] }))
    end }
    local function follow(name)
        return game.update(Host.tooltip, "any", "any", { glossary = true, tag = name, tagType = "Status", label = name })
    end
    local prone = follow("PRONE")
    check(prone and prone.title == "Prone" and prone.lines[1].text
        == "Attacks against a Prone creature have Advantage if they're made within 3 m of the creature.",
        "a link to Prone reads its text with the distance in it: " .. tostring(prone and prone.lines[1].text))
    check(#prone.lines[1].refs == 1 and prone.lines[1].refs[1].target.tag == "Advantage", "a filled text keeps its own links")
    local burning = follow("BURNING")
    check(burning and burning.lines[1].text:find("1d4", 1, true) and burning.lines[1].text:find("per turn", 1, true),
        "a link to Burning reads its damage: " .. tostring(burning and burning.lines[1].text))
    check(follow("RAGE") == nil, "a value that depends on the character leaves the text unsaid, never with a hole")
    check(Pad.paramWord("-3") == "-3" and Pad.paramWord("-1d4") == "-1d4", "a penalty is a number too")
    check(Pad.paramWord("DealDamage(1d4+WisdomModifier, Psychic)") == nil,
        "damage that needs the character's modifier is not called the weapon's")
    check(Pad.paramWord("DealDamage(MainMeleeWeapon/2, MainMeleeWeaponDamageType)") == "half melee weapon damage",
        "the weapon's own damage still is")
end

print(string.format("%d answer checks passed", checks))
