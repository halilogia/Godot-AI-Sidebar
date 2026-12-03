extends SceneTree

## Headless MCP Server for Godot AI Sidebar.
## Usage:
##   godot --headless --path <project> --script res://tools/mcp_headless_server.gd -- [--port <port>] [--token <token>]

const AISidebarExternalAgentGateway = preload("res://addons/godot_sidebar_ai/core/bridge/external_agent_gateway.gd")
const AISidebarMcpProtocol = preload("res://addons/godot_sidebar_ai/core/bridge/mcp_protocol.gd")
const AISidebarMcpBridgeServer = preload("res://addons/godot_sidebar_ai/core/bridge/mcp_bridge_server.gd")

const DEFAULT_HEADLESS_PORT := 6571

var _server: AISidebarMcpBridgeServer = null

func _initialize() -> void:
	var uargs: PackedStringArray = OS.get_cmdline_user_args()
	var port: int = DEFAULT_HEADLESS_PORT
	var token: String = ""
	var i: int = 0
	while i < uargs.size():
		var a: String = uargs[i]
		match a:
			"--port":
				if i + 1 < uargs.size():
					port = int(uargs[i + 1])
					i += 1
			"--token":
				if i + 1 < uargs.size():
					token = uargs[i + 1]
					i += 1
		i += 1

	var generated_token := false
	if token.is_empty():
		token = Crypto.new().generate_random_bytes(24).hex_encode()
		generated_token = true

	var gateway := AISidebarExternalAgentGateway.new()
	var protocol := AISidebarMcpProtocol.new(gateway)
	_server = AISidebarMcpBridgeServer.new(protocol)

	var err: int = _server.start(port, token)
	if err != OK:
		printerr("[mcp_headless] Failed to start MCP bridge on 127.0.0.1:%d (%s)" % [port, error_string(err)])
		quit(1)
		return

	get_root().add_child(_server)
	if generated_token:
		print("MCP_HEADLESS_READY port=%d token=%s" % [port, token])
	else:
		print("MCP_HEADLESS_READY port=%d" % port)
