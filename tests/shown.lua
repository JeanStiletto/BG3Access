-- Who the game never shows (a11y-shown): the game's own filter for a character's map marker.
local root = assert(arg[1])
local Shown = assert(loadfile(root .. "/lua/a11y-shown.lua"))()
local checks = 0
local function check(ok, message) checks = checks + 1; assert(ok, message) end
-- An entity as the extender hands it: a component it lacks is nil, a name it does not know raises.
local KNOWN = { PartyMember = true, Ambushing = true, HitProxy = true, OffStage = true, Invisibility = true,
    StatusContainer = true, SightHelper = true, Death = true }
local function entity(components, unknown)
    return setmetatable({}, { __index = function(_, name)
        if not KNOWN[name] or name == unknown then error("no such component: " .. name) end
        return components[name]
    end })
end
check(Shown.hidden(nil) == nil and Shown.hidden(entity({})) == nil, "someone with none of it is shown")
for name, value in pairs({ Ambushing = true, HitProxy = {}, OffStage = true, Invisibility = {},
    StatusContainer = { Statuses = { [{}] = "BLESS", [{}] = "SNEAKING" } }, SightHelper = { InShroudedRoom = true } }) do
    check(Shown.hidden(entity({ [name] = value })) ~= nil, name .. " hides")
    check(Shown.hidden(entity({ [name] = value, PartyMember = {} })) == nil, "but never one of the party: " .. name)
end
check(Shown.hidden(entity({ SightHelper = { InShroudedRoom = false }, StatusContainer = { Statuses = { [{}] = "BLESS" } } })) == nil,
    "an uncovered room and other statuses hide nobody")
check(Shown.hidden(entity({ Death = {} })) == nil, "a body lies in plain sight")
check(Shown.hidden(entity({}, "SightHelper")) == nil, "an extender without the room's flag, or the server, answers without it")
print("Shown: " .. checks .. " checks passed")
