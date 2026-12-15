local LrApplication = import 'LrApplication'
local LrApplicationView = import 'LrApplicationView'
local LrFileUtils = import 'LrFileUtils'
local LrTasks = import 'LrTasks'
local LrUndo = import 'LrUndo'

local Common = require 'Common'
local Jobs = require 'Jobs'
local Json = require 'Json'

local Library = {}

local IMPORT_CHUNK = 5

function Library.status()
	return {
		lightroom = LrApplication.versionString(),
		catalog = Common.catalog():getPath(),
		module = LrApplicationView.getCurrentModuleName(),
		selected = #Common.selection(),
	}
end

function Library.get_selection(params)
	local photos = Common.selection()
	local page = {}
	for i = 1, math.min(#photos, params.limit) do page[i] = photos[i] end
	return { total = #photos, photos = Common.describe(page) }
end

local function anyCollectionById(id)
	local collection = Common.catalog():getCollectionByLocalIdentifier(id)
	if not collection then Common.fail('NOT_FOUND', 'No collection with id ' .. tostring(id)) end
	return collection
end

local function collectionById(id, wantSet)
	local collection = anyCollectionById(id)
	local isSet = collection:type() == 'LrCollectionSet'
	if isSet ~= (wantSet or false) then
		Common.fail('WRONG_TYPE', collection:getName() .. (isSet and ' is a collection set.' or ' is not a collection set.'))
	end
	return collection
end

local function sourcePhotos(params)
	if params.collectionId then
		return collectionById(params.collectionId):getPhotos()
	end
	if params.folder then
		local folder = Common.catalog():getFolderByPath(params.folder)
		if not folder then Common.fail('NOT_FOUND', 'Folder is not in the catalog: ' .. params.folder) end
		return folder:getPhotos(true)
	end
	return nil
end

local function sortByDate(photos, ascending)
	local raw = Common.catalog():batchGetRawMetadata(photos, { 'dateTimeOriginal', 'uuid' })
	table.sort(photos, function(a, b)
		local x, y = raw[a].dateTimeOriginal or 0, raw[b].dateTimeOriginal or 0
		if x == y then return raw[a].uuid < raw[b].uuid end
		if ascending then return x < y end
		return x > y
	end)
end

-- Lightroom wants one table holding both the criteria list and "combine", which JSON cannot express.
local function toSearchDesc(desc)
	local out = { combine = desc.combine }
	for i, criterion in ipairs(desc.list) do out[i] = criterion end
	return out
end

function Library.search_photos(params)
	local catalog = Common.catalog()
	local source = sourcePhotos(params)
	local found

	if params.searchDesc then
		found = catalog:findPhotos {
			searchDesc = toSearchDesc(params.searchDesc),
			sort = 'captureTime',
			ascending = params.ascending,
		}
		if source then
			local inSource, kept = {}, {}
			for _, raw in pairs(catalog:batchGetRawMetadata(source, { 'uuid' })) do inSource[raw.uuid] = true end
			local raw = catalog:batchGetRawMetadata(found, { 'uuid' })
			for _, photo in ipairs(found) do
				if inSource[raw[photo].uuid] then kept[#kept + 1] = photo end
			end
			found = kept
		end
	else
		found = source or catalog:getAllPhotos()
		if #found > 0 then sortByDate(found, params.ascending) end
	end

	local page = {}
	for i = params.offset + 1, math.min(#found, params.offset + params.limit) do page[#page + 1] = found[i] end
	return { total = #found, offset = params.offset, photos = Common.describe(page) }
end

local DETAIL_FIELDS = {
	'title', 'caption', 'headline', 'copyright', 'creator', 'location', 'city', 'stateProvince', 'country',
	'folderName', 'fileSize', 'dimensions', 'flash', 'exposureBias', 'keywordTags', 'gps',
}

function Library.get_photo(params)
	local photo = Common.photo(params.photo)
	local out = Common.describe({ photo })[1]
	out.path = photo:getRawMetadata('path')
	for _, key in ipairs(DETAIL_FIELDS) do
		local value = photo:getFormattedMetadata(key)
		if value ~= '' then out[key] = value end
	end
	out.collections = Json.array()
	for i, collection in ipairs(photo:getContainedCollections()) do
		out.collections[i] = { id = collection.localIdentifier, name = collection:getName() }
	end
	return out
end

function Library.select_photos(params)
	local photos = Common.photos(params.photos)
	Common.select(photos)
	if params.module then Common.showModule(params.module) end
	return { selected = #photos }
end

function Library.set_metadata(params)
	local photos = Common.photos(params.photos)
	Common.write('Set metadata', function()
		for _, photo in ipairs(photos) do
			for key, value in pairs(params.values) do
				if key == 'rating' and value == 0 then
					photo:setRawMetadata('rating', nil)
				else
					photo:setRawMetadata(key, value)
				end
			end
		end
	end)
	return { updated = #photos }
end

local function splitPath(path)
	local parts = {}
	for part in path:gmatch('[^>]+') do
		local name = part:match('^%s*(.-)%s*$')
		if name ~= '' then parts[#parts + 1] = name end
	end
	return parts
end

local function keywordPath(keyword)
	local parent = keyword:getParent()
	return (parent and keywordPath(parent) .. ' > ' or '') .. keyword:getName()
end

function Library.edit_keywords(params)
	local photos = Common.photos(params.photos)
	local catalog = Common.catalog()
	local add = {}

	if #params.add > 0 then
		Common.write('Create keywords', function()
			for _, path in ipairs(params.add) do
				local keyword
				for _, name in ipairs(splitPath(path)) do
					keyword = catalog:createKeyword(name, {}, true, keyword, true)
				end
				add[#add + 1] = keyword
			end
		end)
	end

	local remove = {}
	for _, path in ipairs(params.remove) do
		remove[table.concat(splitPath(path), ' > '):lower()] = true
	end

	local removed = 0
	Common.write('Edit keywords', function()
		for _, photo in ipairs(photos) do
			for _, keyword in ipairs(add) do photo:addKeyword(keyword) end
			if next(remove) then
				for _, keyword in ipairs(photo:getRawMetadata('keywords')) do
					if remove[keyword:getName():lower()] or remove[keywordPath(keyword):lower()] then
						photo:removeKeyword(keyword)
						removed = removed + 1
					end
				end
			end
		end
	end)
	return { photos = #photos, keywordsAdded = #add, assignmentsRemoved = removed }
end

function Library.list_keywords(params)
	local out, total = Json.array(), 0
	local query = params.query and params.query:lower()
	local function walk(keywords, prefix)
		for _, keyword in ipairs(keywords) do
			local path = prefix .. keyword:getName()
			if not query or path:lower():find(query, 1, true) then
				total = total + 1
				if #out < params.limit then out[#out + 1] = path end
			end
			walk(keyword:getChildren(), path .. ' > ')
		end
	end
	walk(Common.catalog():getKeywords(), '')
	return { total = total, keywords = out }
end

function Library.list_collections()
	local function walk(parent)
		local out = Json.array()
		for _, set in ipairs(parent:getChildCollectionSets()) do
			out[#out + 1] = { id = set.localIdentifier, name = set:getName(), type = 'set', children = walk(set) }
		end
		for _, collection in ipairs(parent:getChildCollections()) do
			out[#out + 1] = {
				id = collection.localIdentifier,
				name = collection:getName(),
				type = collection:isSmartCollection() and 'smart' or 'collection',
			}
		end
		return out
	end
	return { collections = walk(Common.catalog()) }
end

function Library.list_folders(params)
	local out = Json.array()
	local function walk(folders, depth)
		for _, folder in ipairs(folders) do
			out[#out + 1] = folder:getPath()
			if depth < params.depth then walk(folder:getChildren(), depth + 1) end
		end
	end
	walk(Common.catalog():getFolders(), 1)
	return { folders = out }
end

function Library.create_collection(params)
	local catalog = Common.catalog()
	local parent = params.parentSetId and collectionById(params.parentSetId, true) or nil
	local photos = params.photos and Common.photos(params.photos) or {}
	local created
	Common.write('Create collection', function()
		if params.type == 'set' then
			created = catalog:createCollectionSet(params.name, parent, false)
		elseif params.type == 'smart' then
			created = catalog:createSmartCollection(params.name, toSearchDesc(params.searchDesc), parent, false)
		else
			created = catalog:createCollection(params.name, parent, false)
		end
		if not created then
			Common.fail('ALREADY_EXISTS', 'A collection named "' .. params.name .. '" already exists there.')
		end
		if #photos > 0 then created:addPhotos(photos) end
	end)
	return { id = created.localIdentifier, name = params.name, photosAdded = #photos }
end

function Library.update_collection(params)
	local collection = collectionById(params.collectionId)
	if collection:isSmartCollection() then
		Common.fail('WRONG_TYPE', 'Smart collections pick their photos by rule and cannot be edited by hand.')
	end
	local photos = Common.photos(params.photos)
	Common.write('Update collection', function()
		if params.action == 'remove' then
			collection:removePhotos(photos)
		else
			collection:addPhotos(photos)
		end
	end)
	return { collection = collection:getName(), action = params.action, photos = #photos }
end

function Library.delete_collection(params)
	local collection = anyCollectionById(params.collectionId)
	local name = collection:getName()
	Common.write('Delete collection', function() collection:delete() end)
	return { deleted = name }
end

function Library.create_virtual_copies(params)
	Common.select(Common.photos(params.photos)) -- the SDK copies the selection
	return { photos = Common.describe(Common.catalog():createVirtualCopies(params.name)) }
end

function Library.import_photos(params)
	local catalog = Common.catalog()
	local collection = params.collectionId and collectionById(params.collectionId) or nil
	local paths, imported, skipped, failed = {}, Json.array(), Json.array(), Json.array()
	for _, path in ipairs(params.paths) do
		if LrFileUtils.exists(path) ~= 'file' then
			failed[#failed + 1] = { path = path, error = 'File not found' }
		elseif catalog:findPhotoByPath(path) then
			skipped[#skipped + 1] = path
		else
			paths[#paths + 1] = path
		end
	end

	local function import(first, last)
		local photos, added = {}, {}
		Common.write('Import photos', function()
			for i = first, last do
				local ok, photo = LrTasks.pcall(function() return catalog:addPhoto(paths[i]) end)
				if ok and photo then
					photos[#photos + 1] = photo
					added[#added + 1] = { id = photo:getRawMetadata('uuid'), path = paths[i] }
				else
					failed[#failed + 1] = { path = paths[i], error = tostring(photo) }
				end
			end
			if collection and #photos > 0 then collection:addPhotos(photos) end
		end)
		for _, entry in ipairs(added) do imported[#imported + 1] = entry end
	end

	-- Adding a photo takes about a second and locks the catalog, so let other commands in between chunks.
	return Jobs.run('import', #paths, params.waitSeconds, function()
		for first = 1, #paths, IMPORT_CHUNK do
			import(first, math.min(first + IMPORT_CHUNK - 1, #paths))
			LrTasks.sleep(0.2)
		end
	end, function()
		return { imported = imported, alreadyInCatalog = skipped, failed = failed }
	end)
end

function Library.undo(params)
	local verb = params.redo and 'redo' or 'undo'
	local available
	if params.redo then available = LrUndo.canRedo() else available = LrUndo.canUndo() end
	if not available then Common.fail('NOTHING_TO_UNDO', 'Lightroom has nothing to ' .. verb .. '.') end
	LrUndo[verb]()
	return { done = verb }
end

return Library
