#!/usr/bin/env node
import { StdioServerTransport } from "@modelcontextprotocol/sdk/server/stdio.js";
import { loadConfig, loadDotEnv } from "./config/index.js";
import { installPlugin } from "./lightroom/install.js";
import { createServer, version } from "./server.js";

// stdout carries the MCP protocol, so messages go to stderr.
async function main(): Promise<void> {
  const command = process.argv[2];
  if (command === "--version") {
    process.stdout.write(`lightroom-mcp ${version}\n`);
    return;
  }
  if (command === "install-plugin") {
    console.error(`Installed the plugin to ${await installPlugin()}\nRestart Lightroom Classic to load it.`);
    return;
  }
  if (command) throw new Error(`Unknown command "${command}". Run without arguments to start the server, or use install-plugin.`);
  loadDotEnv();
  await createServer(loadConfig()).connect(new StdioServerTransport());
}

main().catch((error: unknown) => {
  console.error(error instanceof Error ? error.message : error);
  process.exitCode = 1;
});
