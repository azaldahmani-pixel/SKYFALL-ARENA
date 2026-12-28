extends RefCounted
# Chargement des sons.

static var _cache := {}


static func stream(id: String) -> AudioStream:
    if not _cache.has(id):
        _cache[id] = load("res://assets/sons/%s.wav" % id)
    return _cache[id]


static func loop(id: String) -> AudioStream:
    var sound := stream(id) as AudioStreamWAV
    sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
    sound.loop_end = int(sound.get_length() * sound.mix_rate)
    return sound
