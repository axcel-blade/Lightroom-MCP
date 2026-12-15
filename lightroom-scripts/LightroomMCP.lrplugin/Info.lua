return {
	LrSdkVersion = 11.0,
	LrSdkMinimumVersion = 11.0,
	LrToolkitIdentifier = 'com.axcelblade.lightroommcp',
	LrPluginName = 'Lightroom MCP',
	LrPluginInfoUrl = 'https://github.com/axcel-blade/Lightroom-MCP',
	LrInitPlugin = 'Init.lua',
	LrForceInitPlugin = true, -- start with Lightroom, not on first menu use
	LrShutdownPlugin = 'Shutdown.lua',
	LrDisablePlugin = 'Shutdown.lua',
	LrExportMenuItems = {
		{ title = 'Start MCP bridge', file = 'MenuStart.lua' },
		{ title = 'Stop MCP bridge', file = 'MenuStop.lua' },
		{ title = 'MCP bridge status', file = 'MenuStatus.lua' },
	},
	VERSION = { major = 1, minor = 0, revision = 0 },
}
