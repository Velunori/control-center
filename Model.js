function clone(value) { return JSON.parse(JSON.stringify(value)); }
function secondaryAccent(color) { return String(color) === "#c4aff1" ? "#a0ddbf" : "#c4aff1"; }
function logicalSize(row) {
    var match = /^(\d+)x(\d+)/.exec(row.mode || "");
    var w = match ? Number(match[1]) : row.width;
    var h = match ? Number(match[2]) : row.height;
    var scale = Number(row.scale) || 1;
    return row.transform % 2 ? {width: h / scale, height: w / scale} : {width: w / scale, height: h / scale};
}
function bounds(rows) {
    var enabled = rows.filter(function(row) { return row.enabled; });
    if (!enabled.length) return {x: 0, y: 0, width: 1920, height: 1080};
    var x = Math.min.apply(null, enabled.map(function(row) { return row.x; }));
    var y = Math.min.apply(null, enabled.map(function(row) { return row.y; }));
    return {x: x, y: y,
        width: Math.max.apply(null, enabled.map(function(row) { return row.x + logicalSize(row).width; })) - x,
        height: Math.max.apply(null, enabled.map(function(row) { return row.y + logicalSize(row).height; })) - y};
}
function placement(rows, name, x, y, threshold, free) {
    var next = clone(rows), target = next.find(function(row) { return row.name === name; });
    if (!target) return {rows: next, guides: []};
    var size = logicalSize(target), candidates = [];
    var others = next.filter(function(row) { return row.name !== name && row.enabled; });
    function overlaps(a, b) {
        var bs = logicalSize(b);
        return a.x < b.x + bs.width && a.x + size.width > b.x && a.y < b.y + bs.height && a.y + size.height > b.y;
    }
    function magnet(value, points, low, high) {
        var best = Math.max(low, Math.min(value, high)), distance = threshold;
        for (var point of points) if (point >= low && point <= high && Math.abs(value - point) <= distance) {
            distance = Math.abs(value - point); best = point;
        }
        return best;
    }
    if (free) {
        target.x = Math.round(x); target.y = Math.round(y);
        return {rows: next, guides: []};
    }
    for (var other of others) {
        var os = logicalSize(other);
        var lowY = other.y - size.height + 1, highY = other.y + os.height - 1;
        var lowX = other.x - size.width + 1, highX = other.x + os.width - 1;
        var alignY = [other.y, other.y + (os.height - size.height) / 2, other.y + os.height - size.height];
        var alignX = [other.x, other.x + (os.width - size.width) / 2, other.x + os.width - size.width];
        var py = magnet(y, alignY, lowY, highY), px = magnet(x, alignX, lowX, highX);
        candidates.push({x: other.x - size.width, y: py}, {x: other.x + os.width, y: py});
        candidates.push({x: px, y: other.y - size.height}, {x: px, y: other.y + os.height});
        // Other valid corners remain available when a third display blocks
        // the nearest position along an edge.
        for (var ay of alignY) candidates.push({x: other.x - size.width, y: ay}, {x: other.x + os.width, y: ay});
        for (var ax of alignX) candidates.push({x: ax, y: other.y - size.height}, {x: ax, y: other.y + os.height});
    }
    var best = null, distance = Infinity;
    for (var point of candidates) {
        point.x = Math.round(point.x); point.y = Math.round(point.y);
        if (others.some(function(row) { return overlaps(point, row); })) continue;
        var d = Math.hypot(point.x - x, point.y - y);
        // Prefer an aligned candidate over a free edge position when both
        // are within the magnetic threshold of the pointer.
        if (d < distance) { best = point; distance = d; }
    }
    if (best) { target.x = best.x; target.y = best.y; }
    else if (!others.length) { target.x = 0; target.y = 0; }
    var guides = [];
    for (var neighbor of others) {
        var ns = logicalSize(neighbor);
        var tx = [target.x, target.x + size.width / 2, target.x + size.width];
        var ty = [target.y, target.y + size.height / 2, target.y + size.height];
        var nx = [neighbor.x, neighbor.x + ns.width / 2, neighbor.x + ns.width];
        var ny = [neighbor.y, neighbor.y + ns.height / 2, neighbor.y + ns.height];
        for (var i = 0; i < 3; i++) {
            if (Math.abs(tx[i] - nx[i]) < 1) guides.push({axis: "x", value: tx[i], from: Math.min(target.y, neighbor.y), to: Math.max(target.y + size.height, neighbor.y + ns.height)});
            if (Math.abs(ty[i] - ny[i]) < 1) guides.push({axis: "y", value: ty[i], from: Math.min(target.x, neighbor.x), to: Math.max(target.x + size.width, neighbor.x + ns.width)});
        }
    }
    return {rows: next, guides: guides};
}
function move(rows, name, x, y, threshold) { return placement(rows, name, x, y, threshold, false).rows; }
function rate(value) {
    if (value >= 1024 * 1024) return (value / 1024 / 1024).toFixed(1) + " MB/s";
    if (value >= 1024) return (value / 1024).toFixed(0) + " KB/s";
    return Math.round(value || 0) + " B/s";
}
function bytes(value) {
    if (value >= 1024 * 1024 * 1024) return (value / 1024 / 1024 / 1024).toFixed(2) + " GB";
    return ((value || 0) / 1024 / 1024).toFixed(1) + " MB";
}

function modeParts(mode) {
    var match = /^(\d+x\d+)(?:@([\d.]+))?/.exec(mode || "");
    return {resolution: match ? match[1] : "", hz: match && match[2] ? Number(match[2]) : 0};
}
function resolutions(row) {
    if (!row) return [];
    return [row.mode].concat(row.modes || []).map(function(mode) { return modeParts(mode).resolution; })
        .filter(function(value, index, values) { return value && values.indexOf(value) === index; });
}
function refreshOptions(row, resolution) {
    if (!row) return [];
    var seen = {}, result = [];
    for (var mode of [row.mode].concat(row.modes || [])) {
        var parts = modeParts(mode);
        if (parts.resolution !== resolution) continue;
        var key = parts.hz.toFixed(2);
        if (seen[key]) continue;
        seen[key] = true;
        result.push({mode: mode, hz: parts.hz, label: parts.hz ? Number(key) + " Hz" : "Default"});
    }
    return result;
}
function modeForResolution(row, resolution) {
    var options = refreshOptions(row, resolution), current = modeParts(row.mode).hz;
    options.sort(function(a, b) { return Math.abs(a.hz - current) - Math.abs(b.hz - current); });
    return options.length ? options[0].mode : row.mode;
}

function audioBaseLabel(entry) {
    var full = String((entry || {}).label || (entry || {}).name || "Unavailable").trim();
    // Monitor names and explicit connector numbers are more useful than the
    // GPU's codec/controller family. Preserve the original label separately.
    var display = /\[([^\]]+)\]\s*$/.exec(full);
    var connector = /\((HDMI(?:\s*\d+)?|DisplayPort(?:\s*\d+)?)\)/i.exec(full);
    if (display) return display[1].trim() + (connector ? " · " + connector[1] : "");
    if (connector) return connector[1];
    var analog = /^(.*?)\s*(?:Analog Stereo|Analog Mono)\s*$/i.exec(full);
    if (analog) {
        var card = analog[1].replace(/\b(?:HD Audio Controller|Audio Controller|High Definition Audio|HD-Audio Generic)\b/gi, "").replace(/\s+/g, " ").trim();
        return (card ? card + " · " : "") + (/Mono$/i.test(full) ? "Analog mono" : "Analog stereo");
    }
    return full;
}
function audioLabel(entry, devices) {
    var label = audioBaseLabel(entry);
    var duplicate = (devices || []).some(function(other) { return other.name !== (entry || {}).name && audioBaseLabel(other) === label; });
    return duplicate ? label + " · " + ((entry || {}).id || (entry || {}).name) : label;
}
