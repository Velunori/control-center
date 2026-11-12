import QtQuick

Canvas {
    id: root
    property var samples: []
    property color downloadColor: "#a0ddbf"
    property color uploadColor: downloadColor.toString() === "#c4aff1" ? "#a0ddbf" : "#c4aff1"
    onSamplesChanged: requestPaint()
    onDownloadColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        var ctx = getContext("2d"); ctx.reset();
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
        }
    }
}
