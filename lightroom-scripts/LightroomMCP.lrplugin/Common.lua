local LrApplication = import 'LrApplication'
local LrApplicationView = import 'LrApplicationView'
local LrTasks = import 'LrTasks'

local Json = require 'Json'

local Common = { MAX_PHOTOS = 500 }

function Common.fail(code, message)
	error(code .. ': ' .. message, 0)
end

function Common.catalog()
	return LrApplication.activeCatalog()
end

-- One call is one undo step in Lightroom.
function Common.write(name, func)
	local status = Common.catalog():withWriteAccessDo('MCP: ' .. name, func, { timeout = 15 })
	if status ~= 'executed' then
		Common.fail('CATALOG_BUSY', 'Lightroom is busy with another change. Nothing was changed; try again.')
	end
end

function Common.selection()
	local catalog = Common.catalog()
	-- With nothing selected, getTargetPhotos returns the whole filmstrip. Never act on that.
	if not catalog:getTargetPhoto() then return {} end
	return catalog:getTargetPhotos()
end

function Common.photoById(id)
	local photo = Common.catalog():findPhotoByUuid(id)
	if not photo then Common.fail('NOT_FOUND', 'No photo with id ' .. tostring(id)) end
	return photo
end

-- The photos with these ids, or the current selection when ids is nil.
function Common.photos(ids)
	local photos = {}
	if ids then
		for i, id in ipairs(ids) do photos[i] = Common.photoById(id) end
	else
		photos = Common.selection()
	end
	if #photos == 0 then
		Common.fail('NO_PHOTOS', 'No photos given and none selected in Lightroom.')
	end
	if #photos > Common.MAX_PHOTOS then
		Common.fail('TOO_MANY', #photos .. ' photos are selected; the limit per call is ' .. Common.MAX_PHOTOS .. '.')
	end
	return photos
end

-- The photo with this id, or the active photo when id is nil.
function Common.photo(id)
	if id then return Common.photoById(id) end
	local photo = Common.catalog():getTargetPhoto()
	if not photo then Common.fail('NO_PHOTOS', 'No photo given and none selected in Lightroom.') end
	return photo
end

local RAW = {
	'uuid', 'rating', 'pickStatus', 'colorNameForLabel', 'fileFormat',
	'isVirtualCopy', 'dateTimeOriginalISO8601', 'isoSpeedRating',
}
local FORMATTED = { 'fileName', 'copyName', 'cameraModel', 'lens', 'exposure', 'focalLength', 'croppedDimensions' }

local FLAGS = { [1] = 'picked', [-1] = 'rejected' }

-- Unlabeled photos report "gray", and labels outside the five colors report "white".
local LABELS = { red = 'red', yellow = 'yellow', green = 'green', blue = 'blue', purple = 'purple', white = 'custom' }

local function present(value)
	if value == '' then return nil end
	return value
end

-- Defaults (no rating, no flag, no label) are left out to keep replies short.
function Common.describe(photos)
	local out = Json.array()
	if #photos == 0 then return out end
	local catalog = Common.catalog()
	local raw = catalog:batchGetRawMetadata(photos, RAW)
	local formatted = catalog:batchGetFormattedMetadata(photos, FORMATTED)
	for i, photo in ipairs(photos) do
		local r, f = raw[photo] or {}, formatted[photo] or {}
		out[i] = {
			id = r.uuid,
			file = f.fileName,
			copy = r.isVirtualCopy and (present(f.copyName) or true) or nil,
			format = r.fileFormat,
			captured = present(r.dateTimeOriginalISO8601), -- camera time; dateTimeOriginal would be UTC
			rating = r.rating,
			flag = FLAGS[r.pickStatus],
			label = LABELS[r.colorNameForLabel],
			camera = present(f.cameraModel),
			lens = present(f.lens),
			exposure = present(f.exposure),
			focalLength = present(f.focalLength),
			iso = r.isoSpeedRating,
			size = present(f.croppedDimensions),
		}
	end
	return out
end

function Common.waitFor(seconds, condition)
	local waited = 0
	while not condition() do
		if waited >= seconds then return false end
		LrTasks.sleep(0.1)
		waited = waited + 0.1
	end
	return true
end

function Common.showModule(name)
	if LrApplicationView.getCurrentModuleName() == name then return end
	LrApplicationView.switchToModule(name)
	if not Common.waitFor(10, function() return LrApplicationView.getCurrentModuleName() == name end) then
		Common.fail('MODULE_UNAVAILABLE', 'Lightroom did not open the ' .. name .. ' module.')
	end
	LrTasks.sleep(0.5)
end

local function isActive(id)
	local target = Common.catalog():getTargetPhoto()
	return target ~= nil and target:getRawMetadata('uuid') == id
end

-- Photos outside the current folder or collection can only be selected from All Photographs.
function Common.select(photos)
	local catalog = Common.catalog()
	local id = photos[1]:getRawMetadata('uuid')
	local function attempt()
		catalog:setSelectedPhotos(photos[1], photos)
		return Common.waitFor(2, function()
			return isActive(id) and #catalog:getTargetPhotos() == #photos
		end)
	end
	if attempt() then return end
	catalog:setActiveSources { catalog.kAllPhotos }
	LrTasks.sleep(0.3)
	if not attempt() then
		Common.fail('SELECT_FAILED', 'Lightroom could not select the photos. A Library filter may be hiding them.')
	end
end

return Common
