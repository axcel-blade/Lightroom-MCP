local LrApplication = import 'LrApplication'
local LrDevelopController = import 'LrDevelopController'
local LrTasks = import 'LrTasks'

local Common = require 'Common'
local Json = require 'Json'

local Develop = {}

local function isRaw(photo)
	local format = photo:getRawMetadata('fileFormat')
	if format == 'DNG' then
		-- A DNG made from a JPEG has relative white balance, like the JPEG.
		return photo:getDevelopSettings().IncrementalTemperature == nil
	end
	return format == 'RAW'
end

-- Lightroom refuses tables with a metatable, which Json.decode gives every array.
local function plain(value)
	if type(value) ~= 'table' then return value end
	local out = {}
	for k, v in pairs(value) do out[k] = plain(v) end
	return out
end

local function pick(settings, keys)
	local out = {}
	for _, key in ipairs(keys) do out[key] = settings[key] end
	return out
end

function Develop.get_develop_settings(params)
	local photo = Common.photo(params.photo)
	local settings = photo:getDevelopSettings()
	return {
		id = photo:getRawMetadata('uuid'),
		raw = isRaw(photo),
		settings = params.all and settings or pick(settings, params.keys),
	}
end

local WHITE_BALANCE = { 'Temperature', 'Tint', 'IncrementalTemperature', 'IncrementalTint' }

-- Raw files take white balance in Kelvin; JPEG, TIFF and PSD only take a relative shift.
local function resolve(photo, changes, relative, warnings)
	local raw = isRaw(photo)
	local current = relative and photo:getDevelopSettings() or {}
	local out = {}
	for _, change in ipairs(changes) do
		local key, value, min, max = change.key, change.value, change.min, change.max
		if key == 'Temperature' and not raw then
			warnings['temperature (Kelvin) was skipped on non-raw files; use temperatureShift.'] = true
		elseif key == 'IncrementalTemperature' and raw then
			warnings['temperatureShift was skipped on raw files; use temperature (Kelvin).'] = true
		else
			if key == 'Tint' and not raw then key, min, max = 'IncrementalTint', -100, 100 end
			if relative then value = (tonumber(current[key]) or 0) + value end
			if min then value = math.max(min, math.min(max, value)) end
			out[key] = plain(value)
		end
	end
	for _, key in ipairs(WHITE_BALANCE) do
		if out[key] ~= nil and out.WhiteBalance == nil then out.WhiteBalance = 'Custom' end
	end
	return out
end

local function warningList(warnings)
	local out = {}
	for text in pairs(warnings) do out[#out + 1] = text end
	return #out > 0 and out or nil
end

function Develop.set_develop_settings(params)
	local photos = Common.photos(params.photos)
	local name = params.historyName or 'Develop adjustments'
	local warnings, plans = {}, {}
	for i, photo in ipairs(photos) do plans[i] = resolve(photo, params.changes, params.relative, warnings) end
	local updated = 0
	Common.write(name, function()
		for i, photo in ipairs(photos) do
			if next(plans[i]) then
				photo:applyDevelopSettings(plans[i], 'MCP: ' .. name)
				updated = updated + 1
			end
		end
	end)
	return {
		updated = updated,
		applied = #photos == 1 and plans[1] or nil, -- after clamping
		warnings = warningList(warnings),
	}
end

function Develop.copy_develop_settings(params)
	local source = Common.photoById(params.source)
	local photos = Common.photos(params.photos)
	local settings = pick(source:getDevelopSettings(), params.keys)
	local sourceIsRaw = isRaw(source)
	local warnings = {}
	Common.write('Copy develop settings', function()
		for _, photo in ipairs(photos) do
			local plan = {}
			for key, value in pairs(settings) do plan[key] = value end
			if isRaw(photo) ~= sourceIsRaw then
				-- Kelvin and relative white balance are not convertible.
				for _, key in ipairs(WHITE_BALANCE) do plan[key] = nil end
				plan.WhiteBalance = nil
				warnings['White balance was not copied between raw and non-raw files.'] = true
			end
			photo:applyDevelopSettings(plan, 'MCP: copied settings')
		end
	end)
	return { updated = #photos, warnings = warningList(warnings) }
end

local ACTIONS = {
	auto_tone = LrDevelopController.setAutoTone,
	auto_white_balance = LrDevelopController.setAutoWhiteBalance,
	reset = LrDevelopController.resetAllDevelopAdjustments,
}

local function inDevelop(photo, func)
	Common.select { photo }
	Common.showModule('develop')
	LrTasks.sleep(0.5) -- let Develop load the photo, or the edit lands on the previous one
	func()
	LrTasks.sleep(0.7)
end

-- These exist only as Develop module actions on the active photo.
function Develop.develop_action(params)
	local photos = Common.photos(params.photos)
	if #photos > params.max then
		Common.fail('TOO_MANY', 'This opens each photo in Develop; pass at most ' .. params.max .. ' photos.')
	end
	local before = Common.selection()
	local out = Json.array()
	for i, photo in ipairs(photos) do
		inDevelop(photo, ACTIONS[params.action])
		out[i] = { id = photo:getRawMetadata('uuid'), settings = pick(photo:getDevelopSettings(), params.keys) }
	end
	if #before > 0 then Common.select(before) end
	return { action = params.action, photos = out }
end

function Develop.add_ai_mask(params)
	local photo = Common.photo(params.photo)
	inDevelop(photo, function()
		local existing = {}
		for _, mask in ipairs(LrDevelopController.getAllMasks() or {}) do existing[mask.ID] = true end
		LrDevelopController.createNewMask('aiSelection', params.mask)
		-- The new mask is selected once detection ends. Values set before that are lost without an error,
		-- and checking the ID keeps them off the photo's other masks.
		local function ready()
			local id = LrDevelopController.getSelectedMask()
			return id ~= nil and not existing[id]
		end
		if not Common.waitFor(params.waitSeconds, ready) then
			Common.fail('MASK_NOT_READY', 'Lightroom found no ' .. params.mask .. ' within ' .. params.waitSeconds
				.. ' seconds. No adjustments were made, but an empty mask may remain on the photo.')
		end
		LrTasks.sleep(0.3)
		for key, value in pairs(params.adjustments) do
			LrDevelopController.setValue(key, value)
		end
		LrTasks.sleep(0.3)
		for key, value in pairs(params.adjustments) do
			local actual = LrDevelopController.getValue(key)
			if type(actual) ~= 'number' or math.abs(actual - value) > 0.02 then
				Common.fail('MASK_NOT_ADJUSTED', 'The mask was created, but Lightroom did not accept ' .. key .. '.')
			end
		end
	end)
	return { id = photo:getRawMetadata('uuid'), mask = params.mask }
end

function Develop.list_presets(params)
	local out, total = Json.array(), 0
	local query = params.query and params.query:lower()
	for _, folder in ipairs(LrApplication.developPresetFolders()) do
		for _, preset in ipairs(folder:getDevelopPresets()) do
			local name = folder:getName() .. ' / ' .. preset:getName()
			if not query or name:lower():find(query, 1, true) then
				total = total + 1
				if #out < params.limit then out[#out + 1] = { id = preset:getUuid(), name = name } end
			end
		end
	end
	return { total = total, presets = out }
end

function Develop.apply_preset(params)
	local photos = Common.photos(params.photos)
	local preset = LrApplication.developPresetByUuid(params.presetId)
	if not preset then Common.fail('NOT_FOUND', 'No develop preset with id ' .. params.presetId) end
	Common.write('Apply preset', function()
		for _, photo in ipairs(photos) do photo:applyDevelopPreset(preset) end
	end)
	return { preset = preset:getName(), updated = #photos }
end

local function snapshots(photo)
	local out = Json.array()
	for i, snapshot in ipairs(photo:getDevelopSnapshots()) do
		out[i] = { id = snapshot.snapshotID, name = snapshot.name }
	end
	return out
end

function Develop.snapshot(params)
	local photo = Common.photo(params.photo)
	if params.action == 'create' then
		Common.write('Create snapshot', function()
			if not photo:createDevelopSnapshot(params.name, false) then
				Common.fail('ALREADY_EXISTS', 'Could not create snapshot "' .. params.name .. '". The name may be taken.')
			end
		end)
	elseif params.action == 'apply' then
		local id
		for _, snapshot in ipairs(snapshots(photo)) do
			if snapshot.id == params.name or snapshot.name == params.name then id = snapshot.id end
		end
		if not id then Common.fail('NOT_FOUND', 'No snapshot "' .. params.name .. '" on this photo.') end
		Common.write('Apply snapshot', function() photo:applyDevelopSnapshot(id) end)
	end
	return { id = photo:getRawMetadata('uuid'), snapshots = snapshots(photo) }
end

return Develop
