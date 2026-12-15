-- The complete list of commands the server may run. There is no way to run arbitrary Lua.
local Handlers = {}

for _, module in ipairs { require 'Library', require 'Develop', require 'Output' } do
	for command, handler in pairs(module) do
		Handlers[command] = handler
	end
end

return Handlers
