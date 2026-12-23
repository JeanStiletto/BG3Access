-- Why the game will not do something: the one place, for the fight, the action bar and walking.
--
-- The game's own words come first and stay with whoever read them (the preview's Info lines). Often
-- it has none: a sighted player sees the used-up action on the bar. Then what the action costs, from
-- the game's stats (UseCosts), is held against what the character has (ActionResources), and what
-- lacks is named as the game names it. Asked only once the game has said no, so it explains a
-- refusal and never makes one.
--
-- The hotbar's own cost list is not enough: for a jump of 3 m with 2.4 m left it read 9 of 3
-- (CostSummary, 2026-12-23), and the jump was "unavailable" with no reason.
local M={}
local function soft(fn) local ok,value=pcall(fn); if ok then return value end end
-- What the game's default attack is, for a refusal on an enemy with nothing readied.
M.ATTACK="Target_MainHandAttack"
local defs
local function definitions()
    if defs then return defs end
    local found={}
    for _,id in ipairs(soft(function() return Ext.StaticData.GetAll("ActionResource") end) or {}) do
        local def=soft(function() return Ext.StaticData.Get(id,"ActionResource") end)
        if def then found[tostring(id)]=def.Name; found[def.Name]=soft(function() return Ext.Loca.GetTranslatedString(def.DisplayName.Handle.Handle) end) end
    end
    if next(found) then defs=found end
    return found
end
-- The names of what the character lacks for this action, in the order of its costs. A cost by level
-- or by a formula (SpellSlotsGroup:1:1:2, Movement:Distance*0.5) is left out: it is no plain amount.
function M.lacks(entity,action)
    local costs=soft(function() return Ext.Stats.Get(action).UseCosts end)
    if type(costs)~="string" or not entity then return {} end
    local names,have,out=definitions(),{},{}
    if not soft(function()
        for id,entries in pairs(entity.ActionResources.Resources) do
            local name=names[tostring(id)]
            if name and entries[1] then have[name]=entries[1].Amount end
        end
        return true
    end) then return {} end
    for cost in costs:gmatch("[^;]+") do
        local name,amount=cost:match("^%s*([%w_]+):([%d%.]+)%s*$")
        if name and have[name] and have[name]<tonumber(amount)-0.001 then out[#out+1]=names[name] or name end
    end
    return out
end
-- "needs action, movement", or nil when nothing lacks.
function M.needs(entity,action,format)
    local lacks=M.lacks(entity,action)
    return #lacks>0 and format("CombatNeeds","needs %s",table.concat(lacks,", ")) or nil
end
-- A walk the game did not take in a fight with no movement left; nil when that is not why.
function M.walk(left,format)
    if type(left)~="number" or left>=0.1 then return nil end
    return format("CombatNeeds","needs %s",definitions().Movement or "movement")
end
return M
