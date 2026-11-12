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
    var size = logicalSize(target), xs = [], ys = [];
    for (var other of next) {
        if (other.name === name || !other.enabled) continue;
        var otherSize = logicalSize(other);
        xs.push(other.x, other.x + otherSize.width, other.x - size.width);
        ys.push(other.y, other.y + otherSize.height, other.y - size.height);
    }
    function snap(value, points) {
        var best = value, distance = threshold;
        for (var point of points) if (Math.abs(value - point) < distance) { distance = Math.abs(value - point); best = point; }
        return Math.round(best);
    }
    target.x = snap(x, xs); target.y = snap(y, ys);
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
