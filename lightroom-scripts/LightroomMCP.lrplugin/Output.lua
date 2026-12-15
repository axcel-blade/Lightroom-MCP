local LrExportSession = import 'LrExportSession'
local LrFileUtils = import 'LrFileUtils'
local LrPathUtils = import 'LrPathUtils'

local Common = require 'Common'
local Jobs = require 'Jobs'
local Json = require 'Json'

local Output = {}

local function exportSettings(params)
	local settings = {
		LR_exportServiceProvider = 'com.adobe.ag.export.file',
		LR_export_destinationType = 'specificFolder',
		LR_export_destinationPathPrefix = params.folder,
		LR_export_useSubfolder = false,
		LR_export_postProcessing = 'doNothing',
		LR_reimportExportedPhoto = false,
		LR_collisionHandling = params.collision,
		LR_format = params.format,
		LR_export_colorSpace = params.colorSpace,
		LR_extensionCase = 'lowercase',
		LR_renamingTokensOn = false,
		LR_useWatermark = false,
		LR_embeddedMetadataOption = params.metadata,
		LR_removeLocationMetadata = params.removeLocation,
		LR_includeVideoFiles = false,
		LR_outputSharpeningOn = params.sharpenFor ~= nil,
		LR_outputSharpeningMedia = params.sharpenFor,
		LR_outputSharpeningLevel = 2,
		LR_size_doConstrain = params.longEdge ~= nil,
	}
	if params.format == 'JPEG' then
		settings.LR_jpeg_quality = params.quality / 100
		settings.LR_jpeg_useLimitSize = false
	elseif params.format ~= 'ORIGINAL' and params.format ~= 'DNG' then
		settings.LR_export_bitDepth = params.bitDepth
		settings.LR_tiff_compressionMethod = 'compressionMethod_None'
	end
	if params.longEdge then
		settings.LR_size_resizeType = 'wh'
		settings.LR_size_maxWidth = params.longEdge
		settings.LR_size_maxHeight = params.longEdge
		settings.LR_size_units = 'pixels'
		settings.LR_size_doNotEnlarge = true
	end
	return settings
end

local function render(photos, params, onFile, onFail)
	LrFileUtils.createAllDirectories(params.folder)
	local session = LrExportSession { photosToExport = photos, exportSettings = exportSettings(params) }
	for _, rendition in session:renditions { stopIfCanceled = true } do
		local ok, result = rendition:waitForRender()
		if ok then onFile(result, rendition.photo) else onFail(result, rendition.photo) end
	end
end

local function thumbnail(photo, size, path)
	local data, reason, finished
	-- Lightroom drops the request once this reference is collected, so keep it until the end.
	local request = photo:requestJpegThumbnail(size, size, function(jpeg, err)
		data, reason, finished = jpeg, err, true
	end)
	Common.waitFor(15, function() return finished end)
	if not data then return nil, reason or 'Timed out', request end
	local file, openError = io.open(path, 'wb')
	if not file then return nil, openError, request end
	file:write(data)
	file:close()
	return path, nil, request
end

function Output.get_preview(params)
	local photos = Common.photos(params.photos)
	if #photos > params.max then
		Common.fail('TOO_MANY', #photos .. ' photos selected; preview at most ' .. params.max .. ' at a time.')
	end
	local out = Json.array()
	for i, photo in ipairs(photos) do
		local entry = { id = photo:getRawMetadata('uuid'), file = photo:getFormattedMetadata('fileName') }
		local folder = LrPathUtils.child(params.folder, tostring(i))
		if params.mode == 'thumbnail' then
			LrFileUtils.createAllDirectories(folder)
			entry.path, entry.error = thumbnail(photo, params.size, LrPathUtils.child(folder, 'thumbnail.jpg'))
		else
			render({ photo }, {
				folder = folder,
				format = 'JPEG',
				quality = 80,
				colorSpace = 'sRGB',
				longEdge = params.size,
				collision = 'overwrite',
				metadata = 'copyrightOnly',
				removeLocation = true,
			}, function(path) entry.path = path end, function(reason) entry.error = tostring(reason) end)
		end
		if not entry.path and not entry.error then entry.error = 'Lightroom produced no image' end
		out[i] = entry
	end
	return { previews = out }
end

function Output.export_photos(params)
	local photos = Common.photos(params.photos)
	local files, failed = Json.array(), {}
	return Jobs.run('export', #photos, params.waitSeconds, function()
		render(photos, params, function(path)
			files[#files + 1] = path
		end, function(message, photo)
			failed[#failed + 1] = { id = photo:getRawMetadata('uuid'), error = tostring(message) }
		end)
	end, function()
		return { exported = #files, files = files, failed = #failed > 0 and failed or nil }
	end)
end

function Output.job_status(params)
	return Jobs.status(params.jobId)
end

return Output
