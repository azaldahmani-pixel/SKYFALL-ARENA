extends RefCounted
# Chargement des sons.

static var _cache := {}


static func stream(id: String) -> AudioStream:
    if not _cache.has(id):
        _cache[id] = load("res://assets/sons/%s.wav" % id)
    return _cache[id]
