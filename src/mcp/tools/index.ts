import type { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import type { Config } from "../../config/index.js";
import type { Bridge } from "../../lightroom/bridge.js";
import { developTools } from "./develop.js";
import { findTools } from "./find.js";
import { organizeTools } from "./organize.js";
import { outputTools } from "./output.js";
import { toolDefiner } from "./registry.js";

export function registerTools(server: McpServer, bridge: Bridge, config: Config): void {
  const context = { tool: toolDefiner(server), bridge, config };
  findTools(context);
  organizeTools(context);
  developTools(context);
  outputTools(context);
}
