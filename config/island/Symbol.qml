import QtQuick

Canvas {
    id: icon
    property string glyph
    property color ink: "#cdd6f4"
    width: 20
    height: 20
    onGlyphChanged: requestPaint()
    onInkChanged: requestPaint()
    onPaint: {
        const c = getContext("2d");
        c.reset();
        c.scale(width / 24, height / 24);
        c.strokeStyle = ink;
        c.fillStyle = ink;
        c.lineWidth = 1.85;
        c.lineJoin = "round";
        c.lineCap = "round";
        function line(...p) {
            c.beginPath();
            c.moveTo(p[0], p[1]);
            for (let i = 2; i < p.length; i += 2)
                c.lineTo(p[i], p[i + 1]);
            c.stroke();
        }
        function arc(x, y, r, a = 0, b = 2 * Math.PI, solid = false) {
            c.beginPath();
            c.arc(x, y, r, a, b);
            if (solid)
                c.fill();
            else
                c.stroke();
        }
        switch (glyph) {
        case "wifi":
            for (const r of [12, 7])
                arc(12, 17.8, r, Math.PI * 1.23, Math.PI * 1.77);
            arc(12, 18, 2.1, 0, 7, true);
            break;
        case "focus":
            arc(12, 12, 8.9);
            line(8, 12, 16, 12);
            break;
        case "bt":
            line(7, 7, 17, 15.8, 11.4, 20, 11.4, 4, 17, 8.2, 7, 17);
            break;
        case "moon":
            c.beginPath();
            c.moveTo(11, 3.4);
            c.bezierCurveTo(1, 4, 1, 19.7, 11.6, 20.4);
            c.bezierCurveTo(16, 20.8, 19.8, 17.8, 20.5, 13.3);
            c.bezierCurveTo(12.5, 17.6, 6.7, 9.3, 11, 3.4);
            c.stroke();
            break;
        case "sun":
            arc(12, 12, 4);
            for (let i = 0; i < 8; i++) {
                let a = Math.PI * i / 4;
                line(12 + 7.7 * Math.cos(a), 12 + 7.7 * Math.sin(a), 12 + 9.8 * Math.cos(a), 12 + 9.8 * Math.sin(a));
            }
            break;
        case "muted":
        case "speaker":
            line(3, 10, 6.5, 10, 11, 6, 11, 18, 6.5, 14, 3, 14, 3, 10);
            if (glyph === "muted") {
                line(15, 10, 19, 14);
                line(15, 14, 19, 10);
            } else
                for (const r of [5, 8.8])
                    arc(10, 12, r, -.69, .69);
            break;
        case "arrow":
            line(9, 6, 15, 12, 9, 18);
            break;
        case "bell":
            c.beginPath();
            c.moveTo(4, 16);
            c.lineTo(6.2, 13);
            c.lineTo(6.2, 9.3);
            c.bezierCurveTo(6.2, 1.6, 17.8, 1.6, 17.8, 9.3);
            c.lineTo(17.8, 13);
            c.lineTo(20, 16);
            c.closePath();
            c.stroke();
            arc(12, 18.1, 2.5, .47, 2.67);
            break;
        }
    }
}
