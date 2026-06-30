local config = require("data-setup.config")

-- GASIFIER BUILDING
local gasifier_entity = table.deepcopy(data.raw["assembling-machine"]["chemical-plant"])
local boiler_entity_ref = data.raw["boiler"]["boiler"]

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
    icon_draw_specification = true,
    -- manually overridden below
    fluid_boxes = true,
    graphics_set = true,
    pictures = true,
    use_mirroring = true,
    energy_usage = true,
    -- unused keys, flagging for completeness
    fluid_box = true,
    output_fluid_box = true,
    mode = true,
    target_temperature = true,
    energy_consumption = true,
    fire_flicker_enabled = true,
    fire_glow_flicker_enabled = true,
    burning_cooldown = true,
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

-- GASIFIER GRAPHICS - steal boiler graphics

gasifier_entity.graphics_set.working_visualisations = {{
    apply_recipe_tint = "primary",  -- note: glow and fire do not seem to get this tint even when set by recipe
    east_animation = {layers = {
        table.deepcopy(boiler_entity_ref.pictures.east.fire),
        table.deepcopy(boiler_entity_ref.pictures.east.fire_glow),
    }},
    north_animation = {layers = {
        table.deepcopy(boiler_entity_ref.pictures.north.fire),
        table.deepcopy(boiler_entity_ref.pictures.north.fire_glow),
    }},
    south_animation = {layers = {
        table.deepcopy(boiler_entity_ref.pictures.south.fire),
        table.deepcopy(boiler_entity_ref.pictures.south.fire_glow),
    }},
    west_animation = {layers = {
        table.deepcopy(boiler_entity_ref.pictures.west.fire),
        table.deepcopy(boiler_entity_ref.pictures.west.fire_glow),
    }},}
}

for _, dir in ipairs({"north", "east", "south", "west"}) do
    gasifier_entity.graphics_set.working_visualisations[1][dir .. "_animation"].layers[2].repeat_count = 64 -- fire frame count

    gasifier_entity.graphics_set.animation[dir] = {layers = {
        table.deepcopy(boiler_entity_ref.pictures[dir].structure.layers[1]), -- base
        table.deepcopy(boiler_entity_ref.pictures[dir].structure.layers[2])  -- shadow
    }}
end

-- pictures.north.fire_glow

for key, value in pairs(entity_keys_to_copy) do
    if not entity_all_keys_seen[key] then
        gasifier_entity[key] = table.deepcopy(boiler_entity_ref[key])
        entity_all_keys_seen[key] = true
    else
        error("Duplicate key: " .. tostring(key))
    end
end

gasifier_entity.energy_usage = "340kW"
-- fluid boxes
gasifier_entity.fluid_boxes = { table.deepcopy(boiler_entity_ref.fluid_box), table.deepcopy(boiler_entity_ref.output_fluid_box) }
gasifier_entity.fluid_boxes[1].filter = nil
gasifier_entity.fluid_boxes[2].filter = nil

-- list everything else in chemical plant and boiler, to check for anything I need to change, especially matching but not overlapping keys, e.g. fluid box, graphics stuff
if config.debug then
    -- any new values shared between chem plant and boiler?
    for key, value in pairs(boiler_entity_ref) do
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
    for key, value in pairs(boiler_entity_ref) do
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
    enabled = false, -- unlocked by tech (chem science, don't skip oil plastics)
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

-- BIOGAS & SYNTHESIS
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
    enabled = false, -- unlocked by tech (chem science, don't skip oil plastics)
    allow_quality = false,
    allow_productivity = true,
    energy_required = 5,
    subgroup = "fluid-recipes",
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
    enabled = false, -- unlocked by tech (chem science, don't skip oil plastics)
    allow_quality = false,
    allow_productivity = true,
    energy_required = 1.5,
    subgroup = "fluid-recipes",
    main_product = "petroleum-gas",
    icon = "__base__/graphics/icons/tree-07-stump.png",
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


-- TECHNOLOGY
local gasifier_tech = table.deepcopy(data.raw.technology["advanced-oil-processing"])
--gasifier_tech.icons[1].tint = {r = 0.3, b = 0.3, g = 0.9, a = 1}
gasifier_tech.name = "wood-gasification"
gasifier_tech.icons = {
    {icon = gasifier_tech.icon, icon_size = gasifier_tech.icon_size, tint = {r = 0.3, b = 0.3, g = 0.9}}
}
gasifier_tech.prerequisites = {"advanced-oil-processing"}
gasifier_tech.unit.count = 50
gasifier_tech.essential = false
gasifier_tech.effects = {
    {
        type = "unlock-recipe",
        recipe = "ethylene-synthesis",
        icons = table.deepcopy(biogas_fluid.icons)
    },
    {
        type = "unlock-recipe",
        recipe = "wood-gas",
        icon = data.raw["fluid"]["petroleum-gas"].icon,
        icon_size = data.raw["fluid"]["petroleum-gas"].icon_size
    },
    {
        type = "unlock-recipe",
        recipe = "gasifier",
        icons = table.deepcopy(gasifier_item.icons)
    }
}

data:extend{gasifier_entity, gasifier_item, recipe_category, gasifier_recipe, biogas_fluid, wood_gas_recipe, ethylene_synthesis_recipe, gasifier_tech}
