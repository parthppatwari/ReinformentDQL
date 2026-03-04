extends HTTPRequest
@onready var http: HTTPRequest = $"."

func _ready():
	http.request("http://127.0.0.1:5000/number")
	print(http)

func _on_HTTPRequest_request_completed(result, response_code, headers, body):
	print("Request finished")
	print(response_code)

	var data = JSON.parse_string(body.get_string_from_utf8())
	print(data)
