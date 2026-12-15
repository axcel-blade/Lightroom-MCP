-- A small stand-in for the Lightroom SDK. It is strict: unknown modules, methods and metadata keys
-- raise, and catalog changes outside withWriteAccessDo raise, as they do in Lightroom.
-- JS provides: js_read, js_write, js_delete, js_exists, js_move, js_mkdir, js_list, HOME, PLUGIN.

local function strict(name, t)
	return setmetatable(t, { __index = function(_, k) error(name .. ' has no "' .. tostring(k) .. '"', 2) end })
end

local tasks, gate = {}, false
local function gated() if not gate then error('Write access required', 3) end end

function tick()
	local current = tasks
	tasks = {}
	for _, co in ipairs(current) do
		local ok, err = coroutine.resume(co)
		if not ok then error(err) end
		if coroutine.status(co) ~= 'dead' then tasks[#tasks + 1] = co end
	end
end

-- Keywords and collections
local nextId = 100
local function newKeyword(name, parent)
	local kw = { name = name, children = {} }
	function kw:getName() return name end
	function kw:getParent() return parent end
	function kw:getChildren() return self.children end
	return kw
end

local catalog = { kAllPhotos = {}, keywords = {}, collections = {}, sets = {}, byId = {} }

local function newCollection(kind, name, parent)
	nextId = nextId + 1
	local c = { localIdentifier = nextId, photos = {}, collections = {}, sets = {} }
	function c:getName() return name end
	function c:type() return kind == 'set' and 'LrCollectionSet' or 'LrCollection' end
	function c:isSmartCollection() return kind == 'smart' end
	function c:getPhotos() return self.photos end
	function c:addPhotos(list) gated(); for _, p in ipairs(list) do table.insert(self.photos, p) end end
	function c:removePhotos(list)
		gated()
		for _, p in ipairs(list) do
			for i = #self.photos, 1, -1 do if self.photos[i] == p then table.remove(self.photos, i) end end
		end
	end
	function c:getChildCollections() return self.collections end
	function c:getChildCollectionSets() return self.sets end
	function c:delete() gated(); catalog.byId[self.localIdentifier] = nil end
	local siblings = (parent or catalog)[kind == 'set' and 'sets' or 'collections']
	for _, other in ipairs(siblings) do if other:getName() == name then return nil end end
	table.insert(siblings, c)
	catalog.byId[c.localIdentifier] = c
	return c
end

-- Photos
local RAW = { uuid = 1, rating = 1, pickStatus = 1, colorNameForLabel = 1, fileFormat = 1, isVirtualCopy = 1,
	dateTimeOriginal = 1, dateTimeOriginalISO8601 = 1, isoSpeedRating = 1, path = 1, keywords = 1 }
local SETTABLE = { rating = 'number', pickStatus = 'number', colorNameForLabel = 'string', title = 'string',
	caption = 'string', headline = 'string', creator = 'string', copyright = 'string', location = 'string',
	city = 'string', stateProvince = 'string', country = 'string', gps = 'table' }

local function newPhoto(uuid, file, format, time)
	local p = {
		raw = { uuid = uuid, fileFormat = format, dateTimeOriginal = time, pickStatus = 0, colorNameForLabel = 'gray',
			dateTimeOriginalISO8601 = '2026-05-0' .. time .. 'T10:00:00',
			isoSpeedRating = 100 * time, path = 'C:\\Photos\\' .. file, keywords = {}, isVirtualCopy = false },
		formatted = { fileName = file, cameraModel = 'TestCam' },
		develop = { Exposure2012 = 0, Contrast2012 = 10, ProcessVersion = '15.4' },
		snapshots = {},
	}
	if format == 'RAW' then p.develop.Temperature = 5000; p.develop.Tint = 5 end
	function p:getRawMetadata(k) assert(RAW[k], 'bad raw key ' .. tostring(k)); return self.raw[k] end
	function p:getFormattedMetadata(k) return self.formatted[k] or '' end
	function p:setRawMetadata(k, v)
		gated()
		assert(SETTABLE[k], 'bad settable key ' .. tostring(k))
		assert(v == nil or type(v) == SETTABLE[k], 'bad type for ' .. k)
		self.raw[k] = v
		self.formatted[k] = v
	end
	function p:addKeyword(kw) gated(); table.insert(self.raw.keywords, kw) end
	function p:removeKeyword(kw)
		gated()
		local kept = {}
		for _, k in ipairs(self.raw.keywords) do if k ~= kw then kept[#kept + 1] = k end end
		self.raw.keywords = kept
	end
	function p:getContainedCollections() return {} end
	function p:getDevelopSettings()
		local copy = {}
		for k, v in pairs(self.develop) do copy[k] = v end
		return copy
	end
	function p:applyDevelopSettings(s)
		gated()
		for k, v in pairs(s) do
			assert(getmetatable(v) == nil or type(v) ~= 'table', 'deepCopy does not support metatables')
			self.develop[k] = v
		end
	end
	function p:applyDevelopPreset(preset) gated(); self.develop.Exposure2012 = preset.exposure end
	function p:createDevelopSnapshot(name)
		gated()
		table.insert(self.snapshots, { name = name, snapshotID = 's' .. #self.snapshots })
		return true
	end
	function p:getDevelopSnapshots() return self.snapshots end
	function p:applyDevelopSnapshot() gated() end
	function p:requestJpegThumbnail(_, _, callback) callback('\255\216thumb'); return {} end
	return p
end

local photos = {
	newPhoto('a', 'a.nef', 'RAW', 1),
	newPhoto('b', 'b.jpg', 'JPG', 3),
	newPhoto('c', 'caf\195\169.nef', 'RAW', 2),
}
photos[1].raw.rating = 5
local selected = { photos[1] }
BUSY = false

function deselect() selected = {} end

function catalog:getPath() return 'C:\\Photos\\Test.lrcat' end
function catalog:getAllPhotos()
	local out = {}
	for i, p in ipairs(photos) do out[i] = p end
	return out
end
function catalog:getTargetPhoto() return selected[1] end
function catalog:getTargetPhotos() return #selected > 0 and selected or photos end
function catalog:setSelectedPhotos(_, list) selected = list end
function catalog:setActiveSources() end
function catalog:findPhotoByUuid(id) for _, p in ipairs(photos) do if p.raw.uuid == id then return p end end end
function catalog:findPhotoByPath(path) for _, p in ipairs(photos) do if p.raw.path == path then return p end end end

local function batch(list, keys, method)
	local out = {}
	for _, p in ipairs(list) do
		out[p] = {}
		for _, k in ipairs(keys) do out[p][k] = p[method](p, k) end
	end
	return out
end
function catalog:batchGetRawMetadata(list, keys) return batch(list, keys, 'getRawMetadata') end
function catalog:batchGetFormattedMetadata(list, keys) return batch(list, keys, 'getFormattedMetadata') end

local function checkSearch(desc) assert(desc.combine == 'intersect' and desc[1].criteria, 'bad searchDesc') end

-- Understands only rating, which is enough to prove that the searchDesc arrives in the right shape.
function catalog:findPhotos(args)
	checkSearch(args.searchDesc)
	local out = {}
	for _, p in ipairs(photos) do
		local match = true
		for _, c in ipairs(args.searchDesc) do
			assert(c.criteria == 'rating' and c.operation == '>=', 'fake supports rating >= only')
			match = match and (p.raw.rating or 0) >= c.value
		end
		if match then out[#out + 1] = p end
	end
	return out
end
function catalog:withWriteAccessDo(name, func, options)
	assert(type(name) == 'string' and options.timeout, 'bad withWriteAccessDo arguments')
	if BUSY then return 'aborted' end
	gate = true
	local ok, err = pcall(func)
	gate = false
	if not ok then error(err, 0) end
	return 'executed'
end
function catalog:createKeyword(name, _, _, parent, returnExisting)
	gated()
	local siblings = parent and parent.children or self.keywords
	for _, kw in ipairs(siblings) do if kw.name == name then return returnExisting and kw or false end end
	local kw = newKeyword(name, parent)
	table.insert(siblings, kw)
	return kw
end
function catalog:getKeywords() return self.keywords end
function catalog:getChildCollections() return self.collections end
function catalog:getChildCollectionSets() return self.sets end
function catalog:getCollectionByLocalIdentifier(id) return self.byId[id] end
function catalog:createCollection(name, parent) gated(); return newCollection('collection', name, parent) end
function catalog:createCollectionSet(name, parent) gated(); return newCollection('set', name, parent) end
function catalog:createSmartCollection(name, desc, parent)
	gated()
	checkSearch(desc)
	return newCollection('smart', name, parent)
end
function catalog:getFolders() return {} end
function catalog:addPhoto(path)
	gated()
	local p = newPhoto('new', path:match('[^/\\]+$'), 'JPG', 9)
	table.insert(photos, p)
	return p
end
function catalog:createVirtualCopies() return { photos[1] } end

-- Modules
local module = 'library'
local preset = { exposure = 1.5 }
function preset:getName() return 'Warm' end
function preset:getUuid() return 'preset-1' end

local function activeDevelop(key, value)
	assert(module == 'develop', 'Develop module is not active')
	selected[1].develop[key] = value
end

local function exportSession(args)
	local s = args.exportSettings
	assert(s.LR_format and s.LR_export_destinationPathPrefix, 'bad export settings')
	local session = {}
	function session:renditions()
		local i = 0
		return function()
			i = i + 1
			local p = args.photosToExport[i]
			if not p then return nil end
			local rendition = { photo = p }
			function rendition:waitForRender()
				coroutine.yield()
				local path = s.LR_export_destinationPathPrefix .. '/' .. p.raw.uuid .. '.jpg'
				js_write(path, '\255\216render')
				return true, path
			end
			return i, rendition
		end
	end
	return session
end

local prefs, uuid, selectedMask = {}, 0, nil
local modules = {
	LrApplication = {
		activeCatalog = function() return catalog end,
		versionString = function() return 'Fake 1.0' end,
		developPresetFolders = function()
			return { { getName = function() return 'User' end, getDevelopPresets = function() return { preset } end } }
		end,
		developPresetByUuid = function(id) return id == 'preset-1' and preset or nil end,
	},
	LrApplicationView = {
		getCurrentModuleName = function() return module end,
		switchToModule = function(name) module = name end,
	},
	LrDevelopController = {
		setAutoTone = function() activeDevelop('Exposure2012', 0.7) end,
		setAutoWhiteBalance = function() activeDevelop('Temperature', 5555) end,
		resetAllDevelopAdjustments = function() activeDevelop('Exposure2012', 0) end,
		-- The new mask appears and is selected only after a moment; values set before that are lost.
		createNewMask = function(kind, sub)
			local photo = selected[1]
			assert(module == 'develop', 'Develop module is not active')
			selectedMask = nil
			if sub == 'subject' then return end -- never found
			tasks[#tasks + 1] = coroutine.create(function()
				for _ = 1, 5 do coroutine.yield() end
				photo.develop.masks = photo.develop.masks or {}
				selectedMask = { ID = 'mask-' .. #photo.develop.masks, name = kind .. ':' .. sub }
				table.insert(photo.develop.masks, selectedMask)
			end)
		end,
		getAllMasks = function() return selected[1].develop.masks or {} end,
		getSelectedMask = function() return selectedMask and selectedMask.ID end,
		setValue = function(key, value) if selectedMask then selectedMask[key] = value end end,
		getValue = function(key) return selectedMask and selectedMask[key] end,
	},
	LrExportSession = exportSession,
	LrFileUtils = {
		readFile = js_read,
		delete = js_delete,
		move = js_move,
		exists = js_exists,
		createAllDirectories = js_mkdir,
		files = function(dir)
			local list, i = {}, 0
			for path in js_list(dir):gmatch('[^\n]+') do list[#list + 1] = path end
			return function() i = i + 1; return list[i] end
		end,
	},
	LrPathUtils = {
		child = function(a, b) return a .. '/' .. b end,
		leafName = function(p) return p:match('[^/\\]+$') end,
		removeExtension = function(p) return (p:gsub('%.[^.]*$', '')) end,
		getStandardFilePath = function(name) assert(name == 'home'); return HOME end,
	},
	LrPrefs = { prefsForPlugin = function() return prefs end },
	LrTasks = {
		pcall = pcall,
		sleep = function() coroutine.yield() end,
		startAsyncTask = function(f) tasks[#tasks + 1] = coroutine.create(f) end,
	},
	LrUUID = { generateUUID = function() uuid = uuid + 1; return 'run-' .. uuid end },
	LrUndo = { canUndo = function() return false end, canRedo = function() return false end },
}

function import(name)
	local m = modules[name] or error('No SDK module ' .. name)
	return type(m) == 'table' and strict(name, m) or m
end

io = { open = function(path)
	local parts = {}
	return {
		write = function(_, s) parts[#parts + 1] = s end,
		close = function() js_write(path, table.concat(parts)) end,
	}
end }

local loaded = {}
function require(name)
	if loaded[name] == nil then
		local result = assert(load(js_read(PLUGIN .. '/' .. name .. '.lua'), '@' .. name))()
		loaded[name] = result == nil and true or result
	end
	return loaded[name]
end
