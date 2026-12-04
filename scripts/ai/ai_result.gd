extends RefCounted
## Common result shape of every provider call (GDD §8.2):
## {ok, provider, value, error, error_kind, latency_ms, meta}
## error_kind: "" | "unavailable" | "timeout" | "limit" | "api_key_env" |
##             "provider_error" | "parse"


static func ok(provider: String, value: Variant, latency_ms: int, meta: Dictionary = {}) -> Dictionary:
	return {
		"ok": true, "provider": provider, "value": value, "error": "",
		"error_kind": "", "latency_ms": latency_ms, "meta": meta,
	}


static func fail(provider: String, error: String, kind: String, latency_ms: int, meta: Dictionary = {}) -> Dictionary:
	return {
		"ok": false, "provider": provider, "value": null, "error": error,
		"error_kind": kind, "latency_ms": latency_ms, "meta": meta,
	}
