-- Moves water from plumbed collectors that catch rain into plumbed ones that cannot
-- (closed lids, unscrewed drums). Both stay ordinary members of the LG Extended Plumbing
-- supply, so taps go on reading the same pooled total.

if isClient() then return end

local TAG = "[LGEPStorageTanks] "
local WATER = "Water"
local MIN_MOVE = 1           -- litres; smaller top-ups wait for a later pass
local MAX_MISMATCH = 0.05    -- litres; more than rounding means water was made or lost

local NEEDED = {
	"eachCollector", "sourceAt", "isIncluded", "isReserve", "isPumped", "holdsFor",
	"buildingAt", "regionsAt", "beginGroupWalk", "stepGroupWalk", "afterGroupCharged",
}

local disabled = false
local reportedTanks = nil

local function disable(why)
	disabled = true
	print(TAG .. "stopped until the game restarts: " .. why)
end

local function missingFunction(EP)
	for _, name in ipairs(NEEDED) do
		if type(EP[name]) ~= "function" then return name end
	end
	return nil
end

local function pipeNetsAt(EP, x, y, z)
	return EP.pipeNetsAt and EP.pipeNetsAt(x, y, z, false) or nil
end

local function isTank(EP, object)
	if not object or not EP.isIncluded(object) or not EP.holdsFor(object, WATER) then return false end
	local fc = object:getFluidContainer()
	return fc ~= nil and fc:getRainCatcher() <= 0 and not fc:isInputLocked() and fc:canPlayerEmpty()
end

--- Every water collector sharing a supply with this tank, on any floor.
---
--- This is LGEP's own lookup, so buildings, player-built rooms and pipes are matched by its
--- rules. The lookup expects a fixture, which differs from a tank in two ways: a tank on a
--- roof is not inside a building, and only collectors strictly above a fixture count.
local function supplyFor(EP, x, y, z)
	local walk = EP.beginGroupWalk(x, y, z, WATER)
	local def = EP.buildingAt(x, y, z)
	walk.scope = def and { def = def, x = x, y = y, askedColumn = false } or nil
	walk.nets = pipeNetsAt(EP, x, y, z)
	walk.bMinX, walk.bMinY, walk.bMaxX, walk.bMaxY = -math.huge, -math.huge, math.huge, math.huge
	-- One lower, so a collector on the tank's own floor counts as able to reach it.
	walk.fz = z - 1
	local freestanding = not walk.scope and not walk.regions and not walk.nets
	EP.stepGroupWalk(walk, math.huge)
	return walk.group, freestanding
end

--- With no building or pipe to go by, LGEP matches on distance alone. Without this check a
--- tank out in the yard would siphon a nearby house it does not feed.
local function belongsElsewhere(EP, entry)
	return EP.buildingAt(entry.x, entry.y, entry.z) ~= nil
		or EP.regionsAt(entry.x, entry.y, entry.z) ~= nil
		or pipeNetsAt(EP, entry.x, entry.y, entry.z) ~= nil
end

local function fillTank(EP, tank, touched)
	local group, freestanding = supplyFor(EP, tank.x, tank.y, tank.z)
	local tankFluid = tank.object:getFluidContainer()
	local pumped = EP.isPumped(tank.object)
	local moved = 0

	for _, entry in ipairs(group) do
		local room = tankFluid:getCapacity() - tankFluid:getAmount()
		if room < MIN_MOVE then break end

		local fluid = entry.object:getFluidContainer()
		if fluid and fluid:getRainCatcher() > 0 and not entry.reserve
			and not (freestanding and belongsElsewhere(EP, entry)) then

			local spare = fluid:getAmount()
			-- A lower tank without power cannot feed every floor the collector does, so
			-- leave half behind rather than run the upper taps dry.
			if entry.z > tank.z and not pumped then
				spare = spare - fluid:getCapacity() / 2
			end

			local amount = math.min(room, spare)
			if amount >= MIN_MOVE then
				local collectorBefore, tankBefore = fluid:getAmount(), tankFluid:getAmount()
				tank.object:transferFluidFrom(fluid, amount)
				-- transferFluidFrom only announces the receiving end.
				entry.object:sync()

				local lost = collectorBefore - fluid:getAmount()
				local gained = tankFluid:getAmount() - tankBefore
				if lost > 0 or gained > 0 then
					touched[#touched + 1] = { object = entry.object }
					touched[#touched + 1] = { object = tank.object }
					moved = moved + gained
				end
				if math.abs(lost - gained) > MAX_MISMATCH then
					disable(("collector lost %.2f L but the tank gained %.2f L"):format(lost, gained))
					return moved
				end
			end
		end
	end

	return moved
end

local function fillTanks(EP)
	-- Listed before any walk starts, because a walk can drop dead entries from LGEP's registry.
	local tanks, collectors = {}, 0
	EP.eachCollector(function(pos)
		collectors = collectors + 1
		local object = EP.sourceAt(pos.x, pos.y, pos.z)
		if isTank(EP, object) then
			tanks[#tanks + 1] = { object = object, x = pos.x, y = pos.y, z = pos.z }
		end
	end)
	-- Not once per session: the first pass runs before the containers around the player have loaded.
	if #tanks ~= reportedTanks then
		reportedTanks = #tanks
		print(TAG .. ("running: %d collectors known, %d usable as storage tanks"):format(collectors, #tanks))
	end
	if #tanks == 0 then return end

	local touched, moved = {}, 0

	-- LGEP's guard for its own transfers: without it every barrel touched would resettle
	-- the taps against a half-finished move.
	local wasSettling = EP.settling
	EP.settling = true
	local ok, err = pcall(function()
		for _, tank in ipairs(tanks) do
			moved = moved + fillTank(EP, tank, touched)
			if disabled then return end
		end
	end)
	EP.settling = wasSettling

	if #touched > 0 then
		EP.afterGroupCharged(touched)
		print(TAG .. ("moved %.1f L into storage (%d tanks plumbed in)"):format(moved, #tanks))
	end
	if not ok then error(err, 0) end
end

Events.EveryTenMinutes.Add(function()
	if disabled then return end

	local EP = LGEP
	if not EP then return disable("LG Extended Plumbing is not loaded") end
	local missing = missingFunction(EP)
	if missing then return disable("this version of LG Extended Plumbing has no " .. missing) end
	if not EP.getOption("Enabled") then return end

	local ok, err = pcall(fillTanks, EP)
	if not ok then
		-- A settle that failed part-way leaves this raised, and LGEP ignores water changes until it drops.
		EP.settling = false
		disable(tostring(err))
	end
end)
