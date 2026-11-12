import QtQuick

Canvas {
    id: root
    property string symbol: "sound"
    property color ink: "#a0ddbf"
    implicitWidth: 22
    implicitHeight: 22
    onSymbolChanged: requestPaint()
    onInkChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        var c = getContext("2d");
        c.reset(); c.scale(width / 24, height / 24);
        c.strokeStyle = ink; c.fillStyle = ink; c.lineWidth = 1.65;
        c.lineCap = "round"; c.lineJoin = "round";
        function line(points) { c.beginPath(); c.moveTo(points[0], points[1]); for (var i = 2; i < points.length; i += 2) c.lineTo(points[i], points[i + 1]); c.stroke(); }
        function arc(x,y,r,a,b) { c.beginPath(); c.arc(x,y,r,a,b); c.stroke(); }
        if (symbol === "ethernet") { line([5,3,19,3,19,17,15,17,15,21,9,21,9,17,5,17,5,3]); for (var e=8;e<=16;e+=3) line([e,5,e,9]); }
        else if (symbol === "headphones") { arc(12,11,8,Math.PI,Math.PI*2); line([4,11,4,18,7,18,7,11,4,11]); line([20,11,20,18,17,18,17,11,20,11]); }
        else if (symbol === "mic") { arc(12,8,3,Math.PI,Math.PI*2); line([9,8,9,12]); arc(12,12,3,0,Math.PI); line([15,12,15,8]); arc(12,12,6,0,Math.PI); line([12,18,12,22,8,22,16,22]); }
        else if (symbol === "sound" || symbol === "mute") {
            line([3,9,7,9,12,5,12,19,7,15,3,15,3,9]);
            if (symbol === "mute") { line([17,9,22,15]); line([22,9,17,15]); }
            else { arc(11,12,6,-.7,.7); arc(11,12,10,-.7,.7); }
        } else if (symbol === "display") { c.strokeRect(3,4,18,13); line([9,21,15,21]); line([12,17,12,21]); }
        else if (symbol === "network") { arc(12,20,15,-2.3,-.84); arc(12,20,10,-2.3,-.84); arc(12,20,5,-2.3,-.84); arc(12,20,.8,0,6.3); }
        else if (symbol === "sun") { arc(12,12,4,0,6.3); for (var j=0;j<8;j++) { var a=j*Math.PI/4; line([12+7*Math.cos(a),12+7*Math.sin(a),12+10*Math.cos(a),12+10*Math.sin(a)]); } }
        else if (symbol === "moon") { c.beginPath(); c.moveTo(18,17); c.bezierCurveTo(3,21,2,4,13,3); c.bezierCurveTo(7,10,14,17,21,13); c.bezierCurveTo(21,15,20,16,18,17); c.stroke(); }
        else if (symbol === "awake") { line([4,8,17,8,17,17,14,20,7,20,4,17,4,8]); arc(18,12,3,-1.57,1.57); line([7,3,7,5]); line([12,2,12,5]); }
        else if (symbol === "capture") { c.strokeRect(3,6,12,12); line([15,10,21,7,21,17,15,14]); }
        else if (symbol === "bell") { line([5,17,7,14,7,9]); arc(12,9,5,Math.PI,Math.PI*2); line([17,9,17,14,19,17,5,17]); arc(12,19,2,0,Math.PI); }
        else if (symbol === "appearance") { line([4,20,6,15,15,6,19,10,10,19,4,20]); line([16,5,18,3,22,7,20,9]); }
        else if (symbol === "grid") { for (var k=0;k<4;k++) c.strokeRect(4+(k%2)*10,4+Math.floor(k/2)*10,6,6); }
        else if (symbol === "back") line([15,5,8,12,15,19]);
        else if (symbol === "close") { line([6,6,18,18]); line([18,6,6,18]); }
        else if (symbol === "chevron") line([9,5,16,12,9,19]);
    }
}
