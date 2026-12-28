extends RefCounted
# Sons fabriqués par le code : aucun fichier audio à télécharger.

static var _cache := {}


static func get_sound(id: String) -> AudioStreamWAV:
    if not _cache.has(id):
        match id:
            "tir": _cache[id] = _make(0.13, 900.0, 180.0, 0.45)
            "touche": _cache[id] = _make(0.07, 1500.0, 1200.0, 0.0)
            "degat": _cache[id] = _make(0.16, 190.0, 70.0, 0.4)
            "saut": _cache[id] = _make(0.14, 260.0, 520.0, 0.0)
            "tremplin": _cache[id] = _make(0.35, 240.0, 1100.0, 0.05)
            "dash": _cache[id] = _make(0.22, 500.0, 120.0, 0.7)
            "onde": _cache[id] = _make(0.6, 320.0, 40.0, 0.35)
            "butin": _cache[id] = _make(0.2, 660.0, 1320.0, 0.0)
            "zone": _cache[id] = _make(0.7, 440.0, 330.0, 0.0)
            _: _cache[id] = _make(0.8, 440.0, 880.0, 0.0)
    return _cache[id]


static func _make(length: float, from: float, to: float, noise: float) -> AudioStreamWAV:
    var rate := 22050
    var count := int(length * rate)
    var data := PackedByteArray()
    data.resize(count * 2)
    var phase := 0.0
    for i in count:
        var t := float(i) / count
        phase += TAU * lerpf(from, to, t) / rate
        var value := lerpf(sin(phase), randf_range(-1.0, 1.0), noise)
        data.encode_s16(i * 2, int(value * pow(1.0 - t, 2.0) * 15000.0))
    var wav := AudioStreamWAV.new()
    wav.format = AudioStreamWAV.FORMAT_16_BITS
    wav.mix_rate = rate
    wav.data = data
    return wav
