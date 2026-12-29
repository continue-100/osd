pragma Singleton
import Quickshell

// Positions are percentages on PipeWire's cubic scale (amplitude = position^3),
// so the taper is already perceptual.
Singleton {
    // Every value the step functions can land on. The dial graduates exactly these.
    // Normal: 0..10 by 1, then by 5. Fine: 0..10 by 0.5, then by 1.
    readonly property var stops: range(1, 5)
    readonly property var fineStops: range(0.5, 1)

    function range(below10, above10) {
        const list = []
        for (let p = 0; p <= 100; p += p < 10 ? below10 : above10)
            list.push(p)
        return list
    }

    function clamp(v) { return Math.max(0, Math.min(1, v)) }

    // The next stop beyond v (0..1) in direction dir (+1 / -1).
    function step(v, dir, fine) {
        // Devices store volume imprecisely, so "already at a stop" needs slack
        const list = fine ? fineStops : stops, pct = v * 100, eps = 0.1
        for (let i = dir > 0 ? 0 : list.length - 1; i >= 0 && i < list.length; i += dir)
            if ((list[i] - pct) * dir > eps)
                return list[i] / 100
        return dir > 0 ? 1 : 0
    }
}
