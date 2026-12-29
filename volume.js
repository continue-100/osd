.pragma library

// Positions are percentages on PipeWire's cubic scale (amplitude = position^3),
// so the taper is already perceptual.

// Every value the step functions can land on. The dial graduates exactly these.
// Normal: 0..10 by 1, then by 5. Fine: 0..10 by 0.5, then by 1.
var stops = [], fineStops = []
for (var p = 0; p <= 100; p += p < 10 ? 1 : 5)
    stops.push(p)
for (var q = 0; q <= 100; q += q < 10 ? 0.5 : 1)
    fineStops.push(q)

function clamp(v) { return Math.max(0, Math.min(1, v)) }

// The next stop beyond v (0..1) in direction dir (+1 / -1).
function step(v, dir, fine) {
    // Devices store volume imprecisely, so "already at a stop" needs slack
    var list = fine ? fineStops : stops, pct = v * 100, eps = 0.1
    for (var i = dir > 0 ? 0 : list.length - 1; i >= 0 && i < list.length; i += dir)
        if ((list[i] - pct) * dir > eps)
            return list[i] / 100
    return dir > 0 ? 1 : 0
}
