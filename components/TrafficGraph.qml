import QtQuick

Canvas {
    id: root
    property var samples: []
    property bool detailed: false
    readonly property real peak: Math.max(1024, ...samples.map(function(sample) { return Math.max(sample.down || 0, sample.up || 0); }))
    onDetailedChanged: requestPaint()
    property color downloadColor: "#a0ddbf"
    property color uploadColor: downloadColor.toString() === "#c4aff1" ? "#a0ddbf" : "#c4aff1"
    onSamplesChanged: requestPaint()
    onDownloadColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        var ctx = getContext("2d"); ctx.reset();
        if (detailed) {
            ctx.strokeStyle = "#3b3b45"; ctx.lineWidth = 1;
            for (var g = 0; g <= 4; g++) { var gy = 2 + (height - 4) * g / 4; ctx.beginPath(); ctx.moveTo(0, gy); ctx.lineTo(width, gy); ctx.stroke(); }
            for (var t = 0; t <= 6; t++) { var gx = width * t / 6; ctx.beginPath(); ctx.moveTo(gx, 2); ctx.lineTo(gx, height - 2); ctx.stroke(); }
        }
        if (samples.length < 2) return;
        var max = 1024;
        for (var sample of samples) max = Math.max(max, sample.down, sample.up);
        for (var channel of ["down", "up"]) {
            ctx.beginPath(); ctx.strokeStyle = channel === "down" ? downloadColor : uploadColor; ctx.lineWidth = 1.5;
            for (var i = 0; i < samples.length; i++) {
                var x = width * i / Math.max(1, samples.length - 1), y = height - 2 - samples[i][channel] / max * (height - 4);
                if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
            }
            ctx.stroke();
            if (detailed) {
                ctx.lineTo(width, height - 2); ctx.lineTo(0, height - 2); ctx.closePath();
                ctx.globalAlpha = .09; ctx.fillStyle = channel === "down" ? downloadColor : uploadColor; ctx.fill(); ctx.globalAlpha = 1;
                var endY = height - 2 - samples[samples.length - 1][channel] / max * (height - 4);
                ctx.beginPath(); ctx.arc(width - 2, endY, 2.5, 0, Math.PI * 2); ctx.fillStyle = channel === "down" ? downloadColor : uploadColor; ctx.fill();
            }
        }
    }
}
