import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.WatchUi;

class App extends Application.AppBase {
    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        return [new Face()];
    }
}

// Positions en pixels pour l'écran 454 x 454 de la fēnix 8 47 mm
class Face extends WatchUi.WatchFace {
    private const C = 227;
    private const CENTER = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
    // Heures 1 à 12
    private const HOUR_COLORS = [0x5B2A86, 0x8D6748, 0xD32F2F, 0xE53935, 0xF57C00, 0xF9B800,
                                 0x9E9D24, 0x2E7D32, 0x4CAF50, 0x1E88E5, 0x29B6F6, 0x311B92];
    // Secteurs depuis midi, sens horaire
    private const WHEEL = [0x3F3590, 0x7E4E9E, 0x96683F, 0xE53950, 0xEA5A2A, 0xEE8A22,
                           0xFFD322, 0xDDDD33, 0x8CC63F, 0xA8DDB5, 0x35A8E0, 0xC5E8F7];

    private var _asleep as Boolean = false;
    private var _tiny = null;
    private var _small = null;
    private var _big = null;

    function initialize() {
        WatchFace.initialize();
        _tiny = font(17);
        _small = font(22);
        _big = font(46);
    }

    private function font(size) {
        var f = Graphics.getVectorFont({:face => ["RobotoCondensedBold", "RobotoRegular"], :size => size});
        return f != null ? f : Graphics.FONT_XTINY;
    }

    function onEnterSleep() as Void {
        _asleep = true;
        WatchUi.requestUpdate();
    }

    function onExitSleep() as Void {
        _asleep = false;
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var clock = System.getClockTime();
        var minute = clock.min / 60.0;
        var hour = (clock.hour % 12 + minute) / 12.0;
        dc.setAntiAlias(true);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        // AMOLED toujours allumé : un fond blanc marquerait l'écran
        if (_asleep && System.getDeviceSettings().requiresBurnInProtection) {
            line(dc, hour, 50, 120, 3, Graphics.COLOR_DK_GRAY);
            line(dc, minute, 50, 180, 2, Graphics.COLOR_DK_GRAY);
            return;
        }

        dc.setColor(0xF48FB1, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(C, C, C);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(C, C, 217);
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawCircle(C, C, 193);

        drawMinutes(dc);
        drawWheel(dc);
        drawHours(dc);
        drawLabels(dc);

        drawHand(dc, hour, 122, 26, "HEURE");
        drawHand(dc, minute, 178, 22, "MINUTE");
        if (!_asleep) {
            line(dc, clock.sec / 60.0, -55, 185, 4, 0xD50000);
        }
        dc.setColor(0xD50000, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(C, C, 10);
    }

    private function drawMinutes(dc as Graphics.Dc) as Void {
        for (var m = 0; m < 60; m++) {
            var a = m * Math.PI / 30;
            var x = C + Math.sin(a) * 205;
            var y = C - Math.cos(a) * 205;
            var five = m % 5 == 0;
            if (five) {
                dc.setColor(0xD85A8C, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(x, y, 12);
            }
            dc.setColor(five ? Graphics.COLOR_WHITE : Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, y, _tiny, m.format("%02d"), CENTER);
        }
    }

    private function drawWheel(dc as Graphics.Dc) as Void {
        dc.setPenWidth(30);
        for (var i = 0; i < 12; i++) {
            dc.setColor(WHEEL[i], Graphics.COLOR_TRANSPARENT);
            dc.drawArc(C, C, 86, Graphics.ARC_CLOCKWISE, (450 - i * 30) % 360, (420 - i * 30) % 360);
        }
    }

    private function drawHours(dc as Graphics.Dc) as Void {
        for (var h = 1; h <= 12; h++) {
            var a = h * Math.PI / 6;
            var x = C + Math.sin(a) * 153;
            var y = C - Math.cos(a) * 153;
            dc.setColor(HOUR_COLORS[h - 1], Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, y - 8, _big, h.toString(), CENTER);
            dc.drawText(x, y + 22, _small, (h + 12).toString(), CENTER);
        }
    }

    private function drawLabels(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(95, 205, 72, 44);
        dc.fillRectangle(287, 205, 72, 44);
        dc.setColor(0x311B92, Graphics.COLOR_TRANSPARENT);
        dc.drawText(C, 119, _tiny, "Heure", CENTER);
        dc.setColor(0xD32F2F, Graphics.COLOR_TRANSPARENT);
        dc.drawText(323, 218, _tiny, "Et", CENTER);
        dc.drawText(323, 236, _tiny, "quart", CENTER);
        dc.setColor(0x2E7D32, Graphics.COLOR_TRANSPARENT);
        dc.drawText(131, 218, _tiny, "Moins le", CENTER);
        dc.drawText(131, 236, _tiny, "quart", CENTER);
        dc.setColor(0xC77700, Graphics.COLOR_TRANSPARENT);
        dc.drawText(C, 337, _tiny, "Et demie", CENTER);
    }

    // Aiguille noire large avec son nom écrit dessus
    private function drawHand(dc as Graphics.Dc, turn, length, width, label) as Void {
        // Noir translucide : les chiffres et les textes restent lisibles dessous
        var x = Math.sin(turn * 2 * Math.PI);
        var y = -Math.cos(turn * 2 * Math.PI);
        dc.setStroke(Graphics.createColor(120, 0, 0, 0));
        dc.setPenWidth(width);
        dc.drawLine(C - x * 30, C - y * 30, C + x * length, C + y * length);
        if (_tiny instanceof Graphics.VectorFont) {
            var deg = (turn * 360).toNumber();
            var angle = deg > 180 ? 270 - deg : 90 - deg;
            var a = turn * 2 * Math.PI;
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawAngledText(C + Math.sin(a) * length * 0.66, C - Math.cos(a) * length * 0.66,
                              _tiny, label, CENTER, (angle + 360) % 360);
        }
    }

    private function line(dc as Graphics.Dc, turn, from, to, width, color) as Void {
        var sin = Math.sin(turn * 2 * Math.PI);
        var cos = Math.cos(turn * 2 * Math.PI);
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(width);
        dc.drawLine(C + sin * from, C - cos * from, C + sin * to, C - cos * to);
    }
}
