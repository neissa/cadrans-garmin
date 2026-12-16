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

// Une seule aiguille, un tour par 24 h : midi en haut, minuit en bas
class Face extends WatchUi.WatchFace {
    private var _asleep as Boolean = false;
    private var _font = null;

    function initialize() {
        WatchFace.initialize();
        _font = Graphics.getVectorFont({:face => ["RobotoCondensedBold", "RobotoRegular"], :size => 26});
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
        var c = dc.getWidth() / 2;
        var clock = System.getClockTime();
        var turn = (clock.hour + clock.min / 60.0 - 12) / 24.0;
        dc.setAntiAlias(true);

        // AMOLED toujours allumé : un fond crème marquerait l'écran, on reste sur noir
        if (_asleep && System.getDeviceSettings().requiresBurnInProtection) {
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
            dc.clear();
            line(dc, turn, c * 0.3, c * 0.92, 3, Graphics.COLOR_DK_GRAY);
            return;
        }

        dc.setColor(0xE8E0CC, 0xE8E0CC);
        dc.clear();

        // 4 graduations par heure, la longue tombe à la demie
        for (var i = 0; i < 96; i++) {
            var long = i % 4 == 2;
            line(dc, i / 96.0, c * (long ? 0.84 : 0.92), c * 0.97, long ? 4 : 2, 0x1A1A1A);
        }

        dc.setColor(0x1A1A1A, Graphics.COLOR_TRANSPARENT);
        var center = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        for (var h = 0; h < 24; h++) {
            var a = (h - 12) * Math.PI / 12;
            var x = c + Math.sin(a) * c * 0.84;
            var y = c - Math.cos(a) * c * 0.84;
            if (_font == null) {
                dc.drawText(x, y, Graphics.FONT_XTINY, h.toString(), center);
            } else {
                dc.drawAngledText(x, y, _font, h.toString(), center, (540 - h * 15) % 360);
            }
        }

        line(dc, turn, -c * 0.34, c * 0.92, 7, 0x1A1A1A);
        dc.setColor(0x1A1A1A, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(c, c, 22);
    }

    // Trait radial : turn est la fraction de tour depuis le haut
    private function line(dc as Graphics.Dc, turn, from, to, width, color) as Void {
        var c = dc.getWidth() / 2;
        var sin = Math.sin(turn * 2 * Math.PI);
        var cos = Math.cos(turn * 2 * Math.PI);
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(width);
        dc.drawLine(c + sin * from, c - cos * from, c + sin * to, c - cos * to);
    }
}
