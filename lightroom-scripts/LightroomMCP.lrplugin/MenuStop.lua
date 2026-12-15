-- Stays stopped across restarts until "Start MCP bridge" is chosen.
import 'LrPrefs'.prefsForPlugin().autoStart = false
require 'Bridge'.stop()
import 'LrDialogs'.showBezel('Lightroom MCP bridge stopped')
