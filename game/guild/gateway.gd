extends Node

func request_data(route: String, order: Dictionary = {}) -> Dictionary:
	var req := HTTPRequest.new()
	req.timeout = 10
	add_child(req)
	var base := OS.get_environment("TINH_HAI_GUILD_API")
	if base.is_empty():
		base = ProjectSettings.get_setting("guild/api_url", "http://127.0.0.1:3000/api/v1")
	var method := HTTPClient.METHOD_GET if order.is_empty() else HTTPClient.METHOD_POST
	var body := "" if order.is_empty() else JSON.stringify(order)
	var error := req.request(base.trim_suffix("/") + "/native-guild/" + route, ["Content-Type: application/json"], method, body)
	if error == OK:
		var reply: Array = await req.request_completed
		if reply[0]==HTTPRequest.RESULT_SUCCESS and reply[1]==422:
			req.queue_free()
			return {"rejected":true}
		if reply[0] == HTTPRequest.RESULT_SUCCESS and reply[1] == 200:
			var parsed = JSON.parse_string(reply[3].get_string_from_utf8())
			if parsed is Dictionary and parsed.get("data") is Dictionary:
				req.queue_free()
				return parsed.data
	req.queue_free()
	return {}
