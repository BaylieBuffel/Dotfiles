// Where monitors are next to each other. Monitors are { name, x, y, w, h } in Hyprland's layout, so
// after scaling and rotating. There are no gaps between them: the mouse can't cross those.
.pragma library

function overlaps(a, b) { return a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h }

// Where `m` fits against one of the others, as close as possible to where it is. Lined up with their
// edges or middles if that is at most `near` further away.
function snap(m, others, near) {
    // along an edge: at least a quarter of the shorter side touches
    const slide = (at, size, o, start, length) => {
        const touch = Math.ceil(Math.min(size, o[length]) / 4)
        const from = o[start] - size + touch, to = o[start] + o[length] - touch
        const lined = [o[start], o[start] + o[length] - size, o[start] + Math.round((o[length] - size) / 2)]
        for (const p of others) lined.push(p[start] - size, p[start] + p[length])
        return [[Math.max(from, Math.min(to, at)), near]].concat(lined.filter(v => v >= from && v <= to).map(v => [v, 0]))
    }
    let best = null, least = Infinity
    const consider = (x, y, extra) => {
        const spot = Object.assign({}, m, { x, y })
        const far = Math.hypot(x - m.x, y - m.y) + extra
        if (far < least && !others.some(o => overlaps(spot, o))) { best = spot; least = far }
    }
    for (const o of others) {
        for (const [y, extra] of slide(m.y, m.h, o, "y", "h")) { consider(o.x - m.w, y, extra); consider(o.x + o.w, y, extra) }
        for (const [x, extra] of slide(m.x, m.w, o, "x", "w")) { consider(x, o.y - m.h, extra); consider(x, o.y + o.h, extra) }
    }
    return best ?? m
}

// Closes gaps and overlaps, moving as little as possible
function arrange(all) {
    const left = all.slice().sort((a, b) => a.x - b.x || a.y - b.y)
    const placed = left.splice(0, 1)
    while (left.length) {
        const moves = left.map(m => { const to = snap(m, placed, 0); return { m, to, far: Math.hypot(to.x - m.x, to.y - m.y) } })
        const next = moves.reduce((a, b) => b.far < a.far ? b : a)
        placed.push(next.to)
        left.splice(left.indexOf(next.m), 1)
    }
    return placed
}

// One got wider or narrower: what is right of it or below it moves along
function resize(all, name, w, h) {
    const old = all.find(m => m.name === name)
    return arrange(all.map(m => m.name === name ? Object.assign({}, m, { w, h }) : Object.assign({}, m, {
        x: m.x >= old.x + old.w ? m.x + w - old.w : m.x,
        y: m.y >= old.y + old.h ? m.y + h - old.h : m.y
    })))
}

function bounds(all) {
    const x = Math.min(...all.map(m => m.x)), y = Math.min(...all.map(m => m.y))
    return { x, y, w: Math.max(...all.map(m => m.x + m.w)) - x, h: Math.max(...all.map(m => m.y + m.h)) - y }
}
// The top left corner at 0x0
function fromZero(all) {
    const b = bounds(all)
    return all.map(m => Object.assign({}, m, { x: m.x - b.x, y: m.y - b.y }))
}

// The side of all the others that `m` is on: "left", "right", "above", "below" or null
function sideOf(m, others) {
    const b = bounds(others)
    return m.x + m.w <= b.x ? "left" : m.x >= b.x + b.w ? "right"
         : m.y + m.h <= b.y ? "above" : m.y >= b.y + b.h ? "below" : null
}
// Against the outermost of the others on that side: tops lined up, or centred above or below it
function toSide(m, others, side) {
    const edge = { left: o => -o.x, right: o => o.x + o.w, above: o => -o.y, below: o => o.y + o.h }[side]
    const o = others.reduce((a, b) => edge(b) > edge(a) ? b : a)
    const middle = o.x + Math.round((o.w - m.w) / 2)
    return Object.assign({}, m, {
        left: { x: o.x - m.w, y: o.y }, right: { x: o.x + o.w, y: o.y },
        above: { x: middle, y: o.y - m.h }, below: { x: middle, y: o.y + o.h }
    }[side])
}
