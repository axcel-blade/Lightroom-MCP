local Bridge = require 'Bridge'

import 'LrDialogs'.message(
	'Lightroom MCP',
	(Bridge.isRunning() and 'The bridge is running.' or 'The bridge is stopped.') .. '\nFolder: ' .. Bridge.root(),
	'info'
)
