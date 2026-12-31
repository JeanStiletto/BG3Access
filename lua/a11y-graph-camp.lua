-- CompanionsPanel.xaml has two native portrait lists and one visible inventory page.
-- The chest uses ContainerInventoryTemplate. Item speech and menus use the inventory adapter.
local M = {}

function M.keyboard(widget, read)
    return read(widget.object, "Name") == "CompanionsPanel"
end

function M.new(host, items)
    local read, walk, class, api = host.read, host.walk, host.class, host.api
    local id, enum, list, menuFor = tostring, items.enum, items.list, items.menuFor
    local itemName, itemLabel, itemStates = items.name, items.label, items.states
    local detailsOnDemand, tooltipFinder = items.details, items.tooltipFinder
    local C = {}
    local campTarget

    function C.inspect(widget)
        local root, parts = widget.object, {}
        local names = { CampPortraits = true, CompanionPortraits = true, InventoryHolder = true, TravellerChestPage = true }
        walk(root, function(object)
            local name = read(object, "Name")
            if names[name] then
                parts[name] = object
                if name ~= "TravellerChestPage" then return true end
            end
            if class(object):find("Button", 1, true) and enum(read(object, "BoundEvent")) == "UICancel" then
                parts.close = object
            end
        end, 10000, 64)

        local inventory = parts.InventoryHolder
        local realized, visibleSlots = {}, {}
        if inventory then
            walk(inventory, function(object)
                if class(object):find("ListBoxItem", 1, true) then
                    local slot = read(object, "DataContext")
                    if slot then
                        realized[id(slot)] = object
                        visibleSlots[#visibleSlots + 1] = slot
                    end
                    return true
                end
            end, 6000, 48)
        end

        local inventoryTitle, emptyTitle = items.sectionLabels()
        local snapshot = { key = "CampInventory", entries = {}, resetFocus = true,
            stopTitles = { items = inventoryTitle } }
        local bindings, selected = {}, nil
        local function add(row, binding)
            binding.inventory = true
            snapshot.entries[#snapshot.entries + 1], bindings[row.key] = row, binding
        end
        local model = read(root, "DataContext")
        local player = model and read(model, "CurrentPlayer")
        local portraitModels = {
            CampPortraits = list(player and read(player, "UIData"), "CampChests"),
            CompanionPortraits = list(model and read(model, "Data"), "CampNonPartyCharacters"),
        }
        for _, name in ipairs({ "CampPortraits", "CompanionPortraits" }) do
            local portraits = parts[name]
            local active = portraits and tonumber(read(portraits, "SelectedIndex"))
            for index, portrait in ipairs(portraits and portraitModels[name] or {}) do
                local label = host.characterName(portrait)
                if label then
                    local key = "camp/tab/" .. name .. "/" .. index
                    local target = index - 1
                    local isSelected = target == active
                    local function selectPortrait()
                        if tonumber(read(portraits, "SelectedIndex")) ~= target
                            and not api().SetControlValue(portraits, "SelectedIndex", target) then return false end
                        campTarget = "camp/" .. id(root) .. "/" .. key
                        return true
                    end
                    add({ key = key, label = label, stop = "portraits", role = "Tab", selected = isSelected,
                        activate = true }, { activateControl = selectPortrait })
                    if isSelected then
                        selected = key
                        snapshot.title = label
                    end
                end
            end
        end
        if #snapshot.entries == 0 then return nil, "camp portraits unavailable" end
        snapshot.title = snapshot.title or inventoryTitle
        snapshot.context = "camp/" .. id(root) .. "/" .. (selected or "opening")
        snapshot.titleScope = snapshot.context
        snapshot.initialKey = selected or snapshot.entries[1].key

        local firstItem
        local chest = parts.TravellerChestPage and read(parts.TravellerChestPage, "DataContext")
        local chestInventories = list(chest, "Inventories")
        local slots, slotsRead = list(chestInventories[1], "Slots", 4096)
        if not slotsRead then slots = visibleSlots end
        for position, slot in ipairs(slots) do
            local item = read(slot, "Object")
            if item then
                local container = realized[id(slot)]
                local key = "camp/item/" .. tostring(read(item, "EntityUUID") or read(slot, "Index") or position)
                local menu, menuBindings = menuFor(widget, key, container, itemName(item))
                if menu then return menu, menuBindings end
                -- Camp storage has its own native item menu. Use its explicit transfer choices.
                add({ key = key, label = itemLabel(item), stop = "items", reason = itemStates(item),
                    marks = true, activate = true, secondary = true }, { container = container, list = inventory, model = slot,
                    menuOnEnter = true, itemCard = true, description = detailsOnDemand(item),
                    findTooltip = container and tooltipFinder(container),
                    visited = items.visited(model, "ClearItemNewFlag", item) })
                firstItem = firstItem or key
            end
        end
        if inventory and not firstItem and (slotsRead or read(inventory, "HasItems") == false) then
            firstItem = "camp/empty"
            add({ key = firstItem, label = emptyTitle, stop = "items", role = "Text" },
                { passive = true, control = inventory })
        end
        -- Open on the selected portrait. After selecting a tab, land on its inventory.
        if snapshot.context == campTarget and firstItem then
            snapshot.landKey = firstItem
        end
        if parts.close then
            snapshot.back = "camp/close"
            bindings[snapshot.back] = {
                inventory = true,
                activateControl = function()
                    if read(parts.close, "IsEnabled") == false then return false end
                    campTarget = nil
                    return api().Activate(parts.close)
                end,
            }
        end
        return snapshot, bindings
    end
    return C
end

return M
