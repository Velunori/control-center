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
function move(rows, name, x, y, threshold) {
    var next = clone(rows), target = next.find(function(row) { return row.name === name; });
    if (!target) return next;
    var size = logicalSize(target), candidates = [];
    var others = next.filter(function(row) { return row.name !== name && row.enabled; });
    function overlaps(a, b) {
        var bs = logicalSize(b);
        return a.x < b.x + bs.width && a.x + size.width > b.x && a.y < b.y + bs.height && a.y + size.height > b.y;
    }
    for (var other of others) {
        var os = logicalSize(other);
        var ys = [other.y, other.y + os.height - size.height, Math.max(other.y - size.height + 1, Math.min(y, other.y + os.height - 1))];
        var xs = [other.x, other.x + os.width - size.width, Math.max(other.x - size.width + 1, Math.min(x, other.x + os.width - 1))];
        for (var py of ys) {
            candidates.push({x: other.x - size.width, y: py});
            candidates.push({x: other.x + os.width, y: py});
        }
        for (var px of xs) {
            candidates.push({x: px, y: other.y - size.height});
            candidates.push({x: px, y: other.y + os.height});
        }
    }
    // Every drop joins an edge. Prefer aligned corners within the snap radius.
    var best = null, distance = Infinity;
    for (var point of candidates) {
        point.x = Math.round(point.x); point.y = Math.round(point.y);
        if (others.some(function(row) { return overlaps(point, row); })) continue;
        var d = Math.hypot(point.x - x, point.y - y);
        if (d < distance) { best = point; distance = d; }
    }
    if (best) {
        for (var other of others) {
            var os = logicalSize(other);
            var aligned = {x: best.x, y: best.y};
            if (best.x === other.x - size.width || best.x === other.x + os.width) {
                if (Math.abs(best.y - other.y) < threshold) aligned.y = other.y;
                else if (Math.abs(best.y + size.height - other.y - os.height) < threshold) aligned.y = other.y + os.height - size.height;
            }
            if (!others.some(function(row) { return overlaps(aligned, row); })) best = aligned;
        }
        target.x = best.x; target.y = best.y;
    } else if (!others.length) { target.x = 0; target.y = 0; }
    return next;
}
function rate(value) {
    if (value >= 1024 * 1024) return (value / 1024 / 1024).toFixed(1) + " MB/s";
    if (value >= 1024) return (value / 1024).toFixed(0) + " KB/s";
    return Math.round(value || 0) + " B/s";
}
function bytes(value) {
    if (value >= 1024 * 1024 * 1024) return (value / 1024 / 1024 / 1024).toFixed(2) + " GB";
    return ((value || 0) / 1024 / 1024).toFixed(1) + " MB";
}
