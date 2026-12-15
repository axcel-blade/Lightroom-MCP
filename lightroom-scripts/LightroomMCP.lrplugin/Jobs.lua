local LrTasks = import 'LrTasks'

local Common = require 'Common'

local Jobs = {}

local jobs, count = {}, 0

local function report(job)
	local out = job.describe()
	out.jobId, out.state, out.total, out.error = job.id, job.state, job.total, job.error
	return out
end

-- Runs work as a background task so that it does not block other commands, and reports on it after
-- waitSeconds or when it ends. describe returns the progress so far.
function Jobs.run(kind, total, waitSeconds, work, describe)
	count = count + 1
	local job = { id = kind .. '-' .. count, state = 'running', total = total, describe = describe }
	jobs[job.id] = job
	LrTasks.startAsyncTask(function()
		local ok, reason = LrTasks.pcall(work)
		job.state = ok and 'done' or 'failed'
		if not ok then job.error = tostring(reason) end
	end)
	Common.waitFor(waitSeconds, function() return job.state ~= 'running' end)
	return report(job)
end

function Jobs.status(id)
	local job = jobs[id]
	if not job then Common.fail('NOT_FOUND', 'No job ' .. id .. '. Jobs are lost when the plugin restarts.') end
	return report(job)
end

return Jobs
