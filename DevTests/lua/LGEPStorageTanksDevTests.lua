-- In-game tests for LGEP Storage Tanks. They follow the scenarios in TESTING.md: place containers in a real
-- two-storey house, plumb them in the way Extended Plumbing does, and check where the water ends up.

require "ZomboidDevTests"

local Wait, Kit = ZomboidDevTests.Wait, ZomboidDevTests.Kit

local OPEN = { entity = "RainCollectorRound", sprite = "carpentry_02_122" }
local CLOSED = { entity = "RainCollectorRoundClosed", sprite = "carpentry_02_126" }
local SEALED_DRUM = { entity = "UB_MetalDrum", sprite = "crafted_01_32" }
local UNSCREWED_DRUM = { entity = "UB_Unscrewed_MetalDrum", sprite = "crafted_01_32" }

-- No mains water or power, so only the collectors and the generator placed here count. A 15-minute day
-- keeps the case that waits for the clock short.
local SANDBOX = { Zombies = 6, DayLength = 1, WaterShut = 1, ElecShut = 1, WaterShutModifier = -1, ElecShutModifier = -1 }

------------------------------------------------------------------ the house

local house, neighbour = nil, nil

local function eachSquare(def, z, visit)
	for y = def:getY(), def:getY2() - 1 do
		for x = def:getX(), def:getX2() - 1 do
			local square = getCell():getGridSquare(x, y, z)
			if square and visit(square) then return square end
		end
	end
	return nil
end

local function findSink(def)
	local sink = nil
	eachSquare(def, 0, function(square)
		local objects = square:getObjects()
		for i = 0, objects:size() - 1 do
			local object = objects:get(i)
			local sprite = object:getSprite()
			if sprite and sprite:getProperties():has(IsoFlagType.waterPiped) then sink = object end
		end
		return sink ~= nil
	end)
	return sink
end

--- The nearest two-storey house with a bathroom or kitchen below, and the nearest other building to it.
local function chooseHouses()
	if house then return end
	local list = ArrayList.new()
	local px, py = 10695, 9383
	getWorld():getMetaGrid():getBuildingsIntersecting(px - 200, py - 200, 400, 400, list)
	local function nearest(x, y, accept)
		local best, bestDistance = nil, math.huge
		for i = 0, list:size() - 1 do
			local def = list:get(i)
			local distance = math.abs(def:getX() - x) + math.abs(def:getY() - y)
			if distance < bestDistance and accept(def) then best, bestDistance = def, distance end
		end
		return best
	end
	house = nearest(px, py, function(def)
		return def:getMaxLevel() == 1 and def:getMinLevel() == 0 and def:getW() < 25 and def:getH() < 25
			and (def:getRoom("kitchen") ~= nil or def:getRoom("bathroom") ~= nil)
	end)
	assert(house, "no two-storey house near the spawn")
	neighbour = nearest(house:getX(), house:getY(), function(def)
		return def:getIDString() ~= house:getIDString() and def:getMinLevel() == 0 and def:getW() > 4 and def:getH() > 4
	end)
	assert(neighbour, "no second building near the house")
end

local function freeSquareIn(def, z, taken)
	return eachSquare(def, z, function(square)
		return square:getRoom() ~= nil and square:isFree(false) and not taken[square]
	end)
end

local function goToHouse()
	chooseHouses()
	local room = house:getRooms():get(0)
	return Kit.teleport(room:getX() + 1, room:getY() + 1, room:getZ())
end

local function houseIsLoaded(c)
	return Wait.untilTrue(function()
		return freeSquareIn(house, 0, {}) ~= nil and freeSquareIn(house, 1, {}) ~= nil
			and freeSquareIn(neighbour, 0, {}) ~= nil
	end, 20)
end

------------------------------------------------------------------ containers

local function newSetup(c) c.state.taken = {} end

local function removeObject(object)
	local square = object:getSquare()
	if not square then return end
	square:transmitRemoveItemFromSquare(object)
	square:RemoveTileObject(object)
end

--- Stands a container on a square and plumbs it in, unless options.unplumbed.
local function placeOn(c, square, kind, litres, options)
	options = options or {}
	c.state.taken[square] = true
	local object = square:addWorkstationEntity(kind.entity, kind.sprite)
	assert(object, "the game did not make a " .. kind.entity)
	Kit.onCleanup(function() removeObject(object) end)
	local fluid = object:getFluidContainer()
	fluid:Empty()
	if litres > 0 then fluid:addFluid(options.fluid or FluidType.Water, litres) end
	local x, y, z = square:getX(), square:getY(), square:getZ()
	if options.freestanding then
		-- Extended Plumbing refuses to plumb in open ground, but a building can come down around a tank.
		object:getModData()[LGEP.KEY_INCLUDE] = true
		LGEP.serviceAround(x, y, z, true)
	elseif not options.unplumbed then
		LGEP.setIncluded(x, y, z, true)
		assert(LGEP.isIncluded(object), kind.entity .. " was not plumbed in")
	end
	if options.reserve then LGEP.setReserve(x, y, z, true) end
	return { object = object, square = square }
end

local function place(c, z, kind, litres, options)
	local square = freeSquareIn(house, z, c.state.taken)
	assert(square, "no free square on floor " .. z)
	return placeOn(c, square, kind, litres, options)
end

local function litresIn(container) return container.object:getFluidContainer():getAmount() end

--- A running generator beside the container, reaching its square.
local function power(container)
	local square = container.square
	local generator = IsoGenerator.new(instanceItem("Base.Generator"), getCell(), square)
	Kit.onCleanup(function()
		generator:setActivated(false)
		removeObject(generator)
	end)
	generator:setCondition(100)
	generator:setFuel(5)
	generator:setConnected(true)
	generator:setActivated(true)
	return Wait.untilTrue(function() return square:haveElectricity() end, 10)
end

--- One ten-minute pass, without waiting for the clock.
local function pass()
	triggerEvent("EveryTenMinutes")
	return Wait.ticks(5)
end

local function transferCase(id, build, check)
	return { id = id, limit = 90, steps = {
		goToHouse, houseIsLoaded,
		function(c)
			c:check(not c.timedOut, "the house is loaded")
			newSetup(c)
			return build(c)
		end,
		pass, pass, check,
	} }
end

------------------------------------------------------------------ cases

ZomboidDevTests.batch {
	id = "tanks",
	sandbox = SANDBOX,
	cases = {
		{
			-- The only case on the game's own clock. The others fire the event themselves.
			id = "tanks.same-floor-and-sink",
			limit = 150,
			steps = {
				goToHouse, houseIsLoaded,
				function(c)
					newSetup(c)
					c.state.lines = {}
					Kit.replace(_G, "print", function(original, ...)
						table.insert(c.state.lines, tostring((...)))
						return original(...)
					end)
					c.state.sink = findSink(house)
					c.state.open = place(c, 1, OPEN, 200)
					c.state.tank = place(c, 1, CLOSED, 50)
					if c:check(c.state.sink ~= nil, "the house has a sink below") then
						local square = c.state.sink:getSquare()
						c.state.sink:setUsesExternalWaterSource(true)
						LGEP.serviceAround(square:getX(), square:getY(), square:getZ(), true)
					end
					return Wait.seconds(3)
				end,
				function(c)
					c.state.reading = c.state.sink:getFluidAmount()
					c:check(c.state.reading > 0, "the sink reads the supply before the move, " .. c.state.reading .. " L")
					setGameSpeed(3)
					Kit.onCleanup(function() setGameSpeed(1) end)
					return Wait.untilTrue(function() return litresIn(c.state.tank) > 51 end, 60)
				end,
				function(c)
					setGameSpeed(1)
					c:near(250, litresIn(c.state.tank), 0.1, "the tank takes all the water")
					c:near(0, litresIn(c.state.open), 0.1, "the open collector is empty")
					return Wait.seconds(3)
				end,
				function(c)
					c:near(c.state.reading, c.state.sink:getFluidAmount(), 1, "the sink reads the same total")
					local before = c.state.sink:getFluidAmount()
					c.state.sink:useFluid(5)
					c.state.before = before
					return Wait.seconds(3)
				end,
				function(c)
					c:near(245, litresIn(c.state.tank), 1, "water used at the sink comes out of the closed tank")
					local running = nil
					for _, line in ipairs(c.state.lines) do
						if string.find(line, "[LGEPStorageTanks] running", 1, true) then running = line end
					end
					c:check(running ~= nil and string.find(running, " 1 usable", 1, true) ~= nil,
						"the log reports the tank, " .. tostring(running))
				end,
			},
		},
		transferCase("tanks.lower-floor-no-power", function(c)
			c.state.open = place(c, 1, OPEN, 600)
			c.state.tank = place(c, 0, CLOSED, 0)
			c:check(not LGEP.isPumped(c.state.tank.object), "the tank has no power")
		end, function(c)
			c:near(300, litresIn(c.state.open), 0.1, "the open collector stops at half")
			c:near(300, litresIn(c.state.tank), 0.1, "the tank gets the other half")
		end),
		transferCase("tanks.lower-floor-power", function(c)
			c.state.open = place(c, 1, OPEN, 600)
			c.state.tank = place(c, 0, CLOSED, 0)
			return power(c.state.tank)
		end, function(c)
			c:check(LGEP.isPumped(c.state.tank.object), "the tank has power")
			c:near(0, litresIn(c.state.open), 0.1, "the open collector empties")
			c:near(600, litresIn(c.state.tank), 0.1, "the tank gets everything")
		end),
		transferCase("tanks.higher-floor-no-power", function(c)
			c.state.open = place(c, 0, OPEN, 300)
			c.state.tank = place(c, 1, CLOSED, 0)
			c:check(not LGEP.isPumped(c.state.open.object), "the collector has no power")
		end, function(c)
			c:near(300, litresIn(c.state.open), 0.1, "the open collector keeps its water")
			c:near(0, litresIn(c.state.tank), 0.1, "the tank stays empty")
		end),
		transferCase("tanks.higher-floor-power", function(c)
			c.state.open = place(c, 0, OPEN, 300)
			c.state.tank = place(c, 1, CLOSED, 0)
			return power(c.state.open)
		end, function(c)
			c:check(LGEP.isPumped(c.state.open.object), "the collector has power")
			c:near(0, litresIn(c.state.open), 0.1, "the open collector empties")
			c:near(300, litresIn(c.state.tank), 0.1, "the tank gets everything")
		end),
		transferCase("tanks.skipped-containers", function(c)
			c.state.open = place(c, 1, OPEN, 300)
			c.state.reserve = place(c, 1, OPEN, 200, { reserve = true })
			c.state.unplumbed = place(c, 1, CLOSED, 0, { unplumbed = true })
			c.state.beer = place(c, 1, CLOSED, 20, { fluid = FluidType.Beer })
			c.state.tank = place(c, 1, CLOSED, 0)
			c:check(LGEP.isReserve(c.state.reserve.object), "the reserve is marked")
		end, function(c)
			c:near(300, litresIn(c.state.tank), 0.1, "the ordinary tank fills")
			c:near(200, litresIn(c.state.reserve), 0.1, "the reserve keeps its water")
			c:near(0, litresIn(c.state.unplumbed), 0.1, "the unplumbed collector gets nothing")
			c:near(20, litresIn(c.state.beer), 0.1, "the beer is left alone")
		end),
		transferCase("tanks.listed-as-filled", function(c)
			local original = LGEP.isFedFixture
			LGEP.isFedFixture = function(object)
				return c.state.tank ~= nil and object == c.state.tank.object or original(object)
			end
			Kit.onCleanup(function() LGEP.isFedFixture = original end)
			c.state.open = place(c, 1, OPEN, 300)
			c.state.tank = place(c, 1, CLOSED, 0)
		end, function(c)
			c:near(0, litresIn(c.state.tank), 0.1, "a container the supply fills is not used as a tank")
		end),
		transferCase("tanks.full-and-several", function(c)
			c.state.open = place(c, 1, OPEN, 600)
			c.state.first = place(c, 1, CLOSED, 500)
			c.state.second = place(c, 1, CLOSED, 550)
		end, function(c)
			c:near(600, litresIn(c.state.first), 1.01, "the first tank fills to the brim")
			c:near(600, litresIn(c.state.second), 1.01, "so does the second")
			c:near(1650, litresIn(c.state.open) + litresIn(c.state.first) + litresIn(c.state.second), 0.2,
				"no water is made or lost")
		end),
		transferCase("tanks.separate-supplies", function(c)
			c.state.open = place(c, 1, OPEN, 300)
			local square = freeSquareIn(neighbour, 0, c.state.taken)
			c.state.other = placeOn(c, square, CLOSED, 0)
			local outside = nil
			for distance = 3, 11 do
				local candidate = getCell():getGridSquare(house:getX() - distance, house:getY() + 1, 0)
				if not outside and candidate and candidate:isFree(false)
					and LGEP.buildingAt(candidate:getX(), candidate:getY(), 0) == nil then outside = candidate end
			end
			if c:check(outside ~= nil, "there is open ground beside the house") then
				c.state.yard = placeOn(c, outside, CLOSED, 0, { freestanding = true })
			end
		end, function(c)
			c:near(0, litresIn(c.state.other), 0.1, "the neighbour's tank gets nothing")
			if c.state.yard then c:near(0, litresIn(c.state.yard), 0.1, "the tank in the yard gets nothing") end
			c:near(300, litresIn(c.state.open), 0.1, "the house keeps its water")
		end),
	},
}

-- Needs Useful Barrels: run it with --set drums.
ZomboidDevTests.batch {
	id = "drums",
	sandbox = SANDBOX,
	cases = {
		transferCase("drums.sealed-and-unscrewed", function(c)
			c.state.open = place(c, 1, OPEN, 300)
			c.state.sealed = place(c, 1, SEALED_DRUM, 0, { unplumbed = true })
			-- Marked directly, so the drum is refused for being sealed and not for being unplumbed.
			c.state.sealed.object:getModData()[LGEP.KEY_INCLUDE] = true
			local square = c.state.sealed.square
			LGEP.serviceAround(square:getX(), square:getY(), square:getZ(), true)
			c.state.drum = place(c, 1, UNSCREWED_DRUM, 0)
		end, function(c)
			c:near(0, litresIn(c.state.sealed), 0.1, "the sealed drum gets nothing")
			c:near(200, litresIn(c.state.drum), 1.01, "the unscrewed drum fills")
			c:near(300, litresIn(c.state.open) + litresIn(c.state.drum), 0.2, "no water is made or lost")
		end),
	},
}

------------------------------------------------------------------ artwork

--- A row of free ground along the south wall, where the camera sees it.
local function wallRow(length)
	for gap = 0, 1 do
		local y = house:getY2() + gap
		for x = house:getX(), house:getX2() - length do
			local row = {}
			for i = 0, length - 1 do
				local square = getCell():getGridSquare(x + i, y, 0)
				if square and square:getRoom() == nil and square:isFree(false) then table.insert(row, square) end
			end
			if #row == length then return row end
		end
	end
	return nil
end

--- Pulls the weeds that would hide the barrels.
local function clearPlants(square)
	local objects = square and square:getObjects()
	for i = objects and objects:size() - 1 or -1, 0, -1 do
		local sprite = objects:get(i):getSprite()
		local name = sprite and sprite:getName() or ""
		if string.find(name, "^vegetation") or string.find(name, "^[def]_") then
			square:RemoveTileObject(objects:get(i))
		end
	end
end

ZomboidDevTests.batch {
	id = "page-shots",
	sandbox = SANDBOX,
	cases = {
		{
			id = "page-shots.house-wall",
			steps = {
				goToHouse, houseIsLoaded,
				function(c)
					newSetup(c)
					local row = wallRow(5)
					if not c:check(row ~= nil, "there is room along the wall") then return end
					for x = row[1]:getX() - 1, row[5]:getX() + 1 do
						for y = row[1]:getY(), row[1]:getY() + 3 do clearPlants(getCell():getGridSquare(x, y, 0)) end
					end
					placeOn(c, row[1], OPEN, 300)
					placeOn(c, row[2], CLOSED, 500)
					placeOn(c, row[3], CLOSED, 500)
					local wrench = Kit.give("Base.PipeWrench")
					Kit.wear("Base.Shirt_Lumberjack")
					Kit.wear("Base.Trousers_Denim")
					Kit.wear("Base.Shoes_BlackBoots")
					getPlayer():setPrimaryHandItem(wrench)
					Kit.onCleanup(function() getPlayer():setPrimaryHandItem(nil) end)
					for _ = 1, 8 do getCore():doZoomScroll(0, -1) end
					return Kit.teleport(row[5]:getX(), row[5]:getY() + 1, 0)
				end,
				function()
					getPlayer():setDir(IsoDirections.W)
					return Wait.seconds(4)
				end,
				function() return Kit.screenshot("wall") end,
				function(c) c:check(true, "captured") end,
			},
		},
	},
}
