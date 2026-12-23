-- Who the game never shows: the one rule, for the server's sight, the scanner and the fight.
--
-- It is the game's own filter for a character's marker on the map and minimap
-- (gui::WorldMapMarkerSystem in bg3_dx11.exe, read 2026-12-08; docs/world-navigation.md, "Who
-- the scanner lists"): no marker for one who waits in ambush, stands in for a hit
-- (eoc::hit::ProxyComponent), is invisible, sneaks, or stands in a room the party has not
-- uncovered. That last flag also fades the character on the screen
-- (ecl::RoomTriggerCharacterFade*), so the screen and the map hide people by one rule, and so
-- does the layer. Off stage (eoc::OffStageComponent) is not in the world at all. The party is
-- always shown, summons and followers with it.
--
-- Before 2026-12-23 each place asked for a part of this in its own way: the server's sight for
-- sneaking and invisible, the fight's turn order for nothing.
--
-- The dead are not here: the game gives them no marker either, but a body lies in plain sight and
-- is listed as one.
local M={}
local function soft(fn) local ok,value=pcall(fn); if ok then return value end end
local function has(e,name) return soft(function() return e[name] end)~=nil end
local STATES={{"Ambushing","ambushing"},{"HitProxy","hit proxy"},{"OffStage","off stage"},{"Invisibility","invisible"}}
-- Why the game does not show this creature, or nil when it does. The room's flag is the
-- client's alone (ecl::trigger::SightHelperComponent): the server answers without it, and the
-- client asks again for what the server sent.
function M.hidden(e)
    if not e or has(e,"PartyMember") then return nil end
    for _,state in ipairs(STATES) do if has(e,state[1]) then return state[2] end end
    for _,name in pairs(soft(function() return e.StatusContainer.Statuses end) or {}) do
        if tostring(name)=="SNEAKING" then return "sneaking" end
    end
    if soft(function() return e.SightHelper.InShroudedRoom end)==true then return "room not uncovered" end
    return nil
end
return M
