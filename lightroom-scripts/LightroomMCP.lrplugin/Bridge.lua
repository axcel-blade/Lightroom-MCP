-- Polls a per-user folder for requests from the MCP server and writes responses back.
-- Files instead of sockets: no port to open, and several MCP clients can share one Lightroom.
local LrApplication = import 'LrApplication'
local LrFileUtils = import 'LrFileUtils'
local LrPathUtils = import 'LrPathUtils'
local LrPrefs = import 'LrPrefs'
local LrTasks = import 'LrTasks'
local LrUUID = import 'LrUUID'

local Json = require 'Json'
local Handlers = require 'Handlers'

local Bridge = { PROTOCOL = 1 }

local POLL_SECONDS = 0.1
local HEARTBEAT_SECONDS = 2

local prefs = LrPrefs.prefsForPlugin()

function Bridge.root()
	return LrPathUtils.child(LrPathUtils.child(LrPathUtils.getStandardFilePath('home'), '.lightroom-mcp'), 'bridge')
end

local function folder(name)
	local path = LrPathUtils.child(Bridge.root(), name)
	LrFileUtils.createAllDirectories(path)
	return path
end

local function writeFile(path, text)
	local file, reason = io.open(path, 'wb')
	if not file then error('Cannot write ' .. path .. ': ' .. tostring(reason), 0) end
	file:write(text)
	file:close()
end

local function respond(id, response)
	response.id = id
	local dir = folder('responses')
	local temp = LrPathUtils.child(dir, id .. '.tmp')
	writeFile(temp, Json.encode(response))
	LrFileUtils.move(temp, LrPathUtils.child(dir, id .. '.json'))
end

-- Errors travel as "CODE: message" strings, because Lightroom may stringify error tables.
local function toError(err)
	local text = tostring(err)
	local code, message = text:match('^([A-Z][A-Z_]+): (.*)$')
	return { code = code or 'LIGHTROOM_ERROR', message = message or text }
end

local function handle(path)
	local text = LrFileUtils.readFile(path)
	-- Deleting claims the request. If the server withdrew it first, it must not run.
	if not text or not LrFileUtils.exists(path) then return end
	LrFileUtils.delete(path)
	if LrFileUtils.exists(path) then return end

	local id = LrPathUtils.removeExtension(LrPathUtils.leafName(path))
	local parsed, request = LrTasks.pcall(Json.decode, text)
	if not parsed or type(request) ~= 'table' then
		respond(id, { ok = false, error = { code = 'BAD_REQUEST', message = tostring(request) } })
		return
	end
	if type(request.expiresAt) == 'number' and os.time() > request.expiresAt then return end

	local handler = Handlers[request.command]
	if not handler then
		respond(id, { ok = false, error = {
			code = 'UNKNOWN_COMMAND',
			message = tostring(request.command) .. ' is not supported by this plugin version. Update the plugin.',
		} })
		return
	end

	-- LrTasks.pcall, not pcall: handlers yield.
	local ok, result = LrTasks.pcall(handler, request.params or {})
	local response = ok and { ok = true, result = result } or { ok = false, error = toError(result) }
	local sent, reason = LrTasks.pcall(respond, id, response)
	if not sent then respond(id, { ok = false, error = toError(reason) }) end
end

function Bridge.isRunning()
	return prefs.runId ~= nil
end

function Bridge.stop()
	prefs.runId = nil
end

-- Each start takes a new run id, and older loops exit when it is no longer theirs.
function Bridge.start()
	local runId = LrUUID.generateUUID()
	prefs.runId = runId

	LrTasks.startAsyncTask(function()
		folder('requests')
		local path = LrPathUtils.child(Bridge.root(), 'status.json')
		while prefs.runId == runId do
			LrTasks.pcall(function()
				writeFile(path, Json.encode {
					protocol = Bridge.PROTOCOL,
					time = os.time(),
					lightroom = LrApplication.versionString(),
				})
			end)
			LrTasks.sleep(HEARTBEAT_SECONDS)
		end
		if prefs.runId == nil then LrFileUtils.delete(path) end
	end)

	LrTasks.startAsyncTask(function()
		local requests = folder('requests')
		while prefs.runId == runId do
			LrTasks.pcall(function()
				local pending = {}
				for path in LrFileUtils.files(requests) do
					if path:match('%.json$') then pending[#pending + 1] = path end
				end
				table.sort(pending)
				for _, path in ipairs(pending) do
					if prefs.runId ~= runId then return end
					handle(path)
				end
			end)
			LrTasks.sleep(POLL_SECONDS)
		end
	end)
end

return Bridge
