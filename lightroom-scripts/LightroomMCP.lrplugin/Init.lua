local Bridge = require 'Bridge'
local prefs = import 'LrPrefs'.prefsForPlugin()

if prefs.autoStart ~= false then
	Bridge.start()
end
