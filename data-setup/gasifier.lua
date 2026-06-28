local config = require("data-setup.config")

local gasifier_entity = table.deepcopy(data.raw["assembling-machine"]["chemical-plant"])
local entity_boiler_entity_ref = data.raw["boiler"]["boiler"]

-- Design intention: Attempting to make a gasifier with the visuals + fuel type of the boiler,
-- with the functionality copied from the chem plant.

local entity_keys_to_copy = { -- take burner boiler values
    icon = true,
    corpse = true,
    max_health = true,
    dying_explosion = true,
    impact_category = true,
    collision_box = true,
    selection_box = true,
    damaged_trigger_effect = true,
    energy_source = true, -- Burner solid fuel
    circuit_connector = true,
    circuit_wire_max_distance = true,
    working_sound = true,
    open_sound = true,
    close_sound = true,
    water_reflection = true,
    resistances = true,
    surface_conditions = true
}
local entity_keys_to_ignore = { -- take chemical plant values
    name = true,
    type = true,
    flags = true,
    minable = true,
    fast_replaceable_group = true,
    allowed_effects = true,
    module_slots = true,
    fluid_boxes = true, -- manually overridden below
}
local entity_keys_to_override = {
    name = "gasifier",
    type = "assembling-machine",
    fast_replaceable_group = "gasifier",
    minable = {mining_time = 0.2, result = "gasifier"},
    crafting_categories = {"gasifier"},
    crafting_speed = 1.0,
    drawing_box_vertical_extension = 0.0, -- boiler doesn't have this value but chem plant does, try to take implicit boiler value since we will try to use their graphics
}

local entity_all_keys_seen = table.deepcopy(entity_keys_to_ignore)
for key, value in pairs(entity_keys_to_override) do
    entity_all_keys_seen[key] = true
    gasifier_entity[key] = table.deepcopy(value)
end

-- DEBUG: Ignore these graphics values for now, they are very large and cluttering the logs
-- TODO: Figure out the animation sets for assembling machine and boiler types respectively
entity_all_keys_seen.graphics_set = true
entity_all_keys_seen.pictures = true



for key, value in pairs(entity_keys_to_copy) do
    if not entity_all_keys_seen[key] then
        gasifier_entity[key] = table.deepcopy(entity_boiler_entity_ref[key])
        entity_all_keys_seen[key] = true
    else
        error("Duplicate key: " .. tostring(key))
    end
end

-- fluid boxes
gasifier_entity.fluid_boxes = { table.deepcopy(entity_boiler_entity_ref.fluid_box), table.deepcopy(entity_boiler_entity_ref.output_fluid_box) }
gasifier_entity.fluid_boxes[1].filter = nil
gasifier_entity.fluid_boxes[2].filter = nil

-- list everything else in chemical plant and boiler, to check for anything I need to change, especially matching but not overlapping keys, e.g. fluid box, graphics stuff
if config.debug then
    -- any new values shared between chem plant and boiler?
    for key, value in pairs(entity_boiler_entity_ref) do
        if not entity_all_keys_seen[key] and gasifier_entity[key] ~= nil then
            log("Boiler and chem plant share key: " .. tostring(key) .. " with value: " .. serpent.block(value))
            log("Chemical plant had " .. serpent.block(gasifier_entity[key]))
            -- gasifier_entity[key] = table.deepcopy(value)
            entity_all_keys_seen[key] = true
        end
    end

    for key, value in pairs(gasifier_entity) do
        if not entity_all_keys_seen[key] then
            log("Chemical plant also has key: " .. tostring(key) .. " with value: " .. serpent.block(value))
            entity_all_keys_seen[key] = true
        end
    end
    for key, value in pairs(entity_boiler_entity_ref) do
        if not entity_all_keys_seen[key] then
            log("Boiler also has key: " .. tostring(key) .. " with value: " .. serpent.block(value))
            entity_all_keys_seen[key] = true
        end
    end
end


-- local gasifier_item = table.deepcopy(data.raw["item"]["chemical-plant"])
-- local boiler_item_ref = data.raw["item"]["boiler"]

-- Naively copy the entire boiler item, should be fewer gotchas there
local gasifier_item = table.deepcopy(data.raw["item"]["boiler"])

gasifier_item.name = "gasifier"
gasifier_item.place_result = "gasifier"
gasifier_item.icons = {
    {
        icon = gasifier_item.icon,
        icon_size = gasifier_item.icon_size,
        tint = {g=0.5, a=0.9}
    },
}

local gasifier_recipe = {
    type = "recipe",
    name = "gasifier",
    enabled = true,
    energy_required = 6,
    ingredients = {
        {type = "item", name = "copper-plate", amount = 20}, -- reaction chamber
        {type = "item", name = "iron-gear-wheel", amount = 10}, -- machinery
        {type = "item", name = "iron-plate", amount = 10}, -- catalyst
        {type = "item", name = "steel-plate", amount = 10} -- structure
    },
    results = {
        {type = "item", name = "gasifier", amount = 1}
    }
}

-- BIOGAS
local biogas_fluid = table.deepcopy(data.raw["fluid"]["petroleum-gas"])
biogas_fluid.name = "biogas"
biogas_fluid.icons = {
    {
        icon = biogas_fluid.icon,
        icon_size = biogas_fluid.icon_size,
        tint = {g=0.5, a=0.9}
    },
}
biogas_fluid.fuel_value = "600kJ" -- higher total energy content than petroleum gas, but lower energy density - modelling it as 2 wood gas -> 1 petroleum with fancifully only ~17% energy loss
biogas_fluid.emissions_multiplier = 2 -- model leakage of methane, CO, NOx, NHx, other pollutants, due to less complete combustion
biogas_fluid.base_color = {g=0.5, a=0.5}
biogas_fluid.flow_color = {g=0.5, a=0.5}
biogas_fluid.visualization_color = {g=0.5, a=0.9}

-- model a gasification -> syngas -> methanol -> ethylene process, simplified to two stages, with ethylene modelled as petroleum gas since it is an input to plastics
local wood_gas_recipe = {
    type = "recipe",
    name = "wood-gas",
    categories = {"gasifier"},
    enabled = true, -- TODO: tech (chem science, don't skip oil plastics)
    allow_quality = false,
    allow_productivity = true,
    energy_required = 5,
    ingredients = {
        {type = "item", name = "wood", amount = 10}
    },
    results = {
        {type = "fluid", name = "biogas", amount = 70} -- make syngas which should be processed into "petroleum" in the chemical plant
    }
}

local ethylene_synthesis_recipe = {
    type = "recipe",
    name = "ethylene-synthesis",
    categories = {"chemistry"},
    enabled = true, -- TODO: tech (chem science, don't skip oil plastics)
    allow_quality = false,
    allow_productivity = true,
    energy_required = 1,
    main_product = "petroleum-gas",
    ingredients = {
        {type = "fluid", name = "biogas", amount = 70}
    },
    results = {
        {type = "fluid", name = "petroleum-gas", amount = 30}, -- ethylene modelled as petroleum as a precursor to plastics
        {type = "fluid", name = "biogas", amount_min = 5, amount_max = 15, ignored_by_stats = 10, ignored_by_productivity=15} -- incomplete conversion, to be a little annoying
    }
}

-- RECIPE CATEGORY
local recipe_category = {
    type = "recipe-category",
    name = "gasifier"
}


data:extend{gasifier_entity, gasifier_item, recipe_category, gasifier_recipe, biogas_fluid, wood_gas_recipe, ethylene_synthesis_recipe}


-- local fireArmor = table.deepcopy(data.raw["armor"]["heavy-armor"]) -- copy the table that defines the heavy armor into the fireArmor variable

-- fireArmor.name = "fire-armor"
-- fireArmor.icons = {
--     {
--         icon = fireArmor.icon,
--         icon_size = fireArmor.icon_size,
--         tint = {r=1, g=0, b=0, a=0.3}
--     },
-- }

-- fireArmor.resistances = {
--     {
--         type = "physical",
--         decrease = 6,
--         percent = 10
--     },
--     {
--         type = "explosion",
--         decrease = 10,
--         percent = 30
--     },
--     {
--         type = "acid",
--         decrease = 5,
--         percent = 30
--     },
--     {
--         type = "fire",
--         decrease = 0,
--         percent = 100
--     }
-- }

-- -- create the recipe prototype from scratch
-- local recipe = {
--     type = "recipe",
--     name = "fire-armor",
--     enabled = true,
--     energy_required = 8, -- time to craft in seconds (at crafting speed 1)
--     ingredients = {
--         {type = "item", name = "copper-plate", amount = 200},
--         {type = "item", name = "steel-plate", amount = 50}
--     },
--     results = {
--         {type = "item", name = "fire-armor", amount = 1}
--     }
-- }

-- data:extend{fireArmor, recipe}