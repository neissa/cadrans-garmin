import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

class AiguillesApp extends Application.AppBase {
    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        return [new AiguillesView()];
    }
}

class AiguillesView extends WatchUi.WatchFace {
    private var _asleep as Boolean = false;

    function initialize() {
        WatchFace.initialize();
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
        var cx = dc.getWidth() / 2;
        var cy = dc.getHeight() / 2;
        var clock = System.getClockTime();
        var minute = clock.min / 60.0;
        var hour = (clock.hour % 12 + minute) / 12.0;

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setAntiAlias(true);

        // Mode "toujours allumé" AMOLED : aiguilles fines et grises, centre vide contre le marquage
        if (_asleep && System.getDeviceSettings().requiresBurnInProtection) {
            hand(dc, hour, cx * 0.25, cx * 0.5, 3, Graphics.COLOR_DK_GRAY);
            hand(dc, minute, cx * 0.25, cx * 0.8, 2, Graphics.COLOR_DK_GRAY);
            return;
        }

        for (var i = 0; i < 12; i++) {
            hand(dc, i / 12.0, cx * (i % 3 == 0 ? 0.82 : 0.88), cx * 0.96, i % 3 == 0 ? 8 : 3, Graphics.COLOR_LT_GRAY);
        }

        var date = Time.Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        var center = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, cy * 0.55, Graphics.FONT_TINY, date.day_of_week + " " + date.day, center);
        dc.drawText(cx, cy * 1.45, Graphics.FONT_TINY, System.getSystemStats().battery.format("%d") + " %", center);

        hand(dc, hour, 0, cx * 0.5, 12, Graphics.COLOR_WHITE);
        hand(dc, minute, 0, cx * 0.8, 8, Graphics.COLOR_WHITE);
        // La trotteuse n'est dessinée qu'éveillé : en veille l'écran n'est rafraîchi qu'une fois par minute
        if (!_asleep) {
            hand(dc, clock.sec / 60.0, 0, cx * 0.85, 3, Graphics.COLOR_BLUE);
        }
        dc.setColor(Graphics.COLOR_BLUE, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy, 8);
    }

    // Trait radial : turn est la fraction de tour depuis midi
    private function hand(dc as Graphics.Dc, turn, from, to, width, color) as Void {
        var cx = dc.getWidth() / 2;
        var cy = dc.getHeight() / 2;
        var sin = Math.sin(turn * 2 * Math.PI);
        var cos = Math.cos(turn * 2 * Math.PI);
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(width);
        dc.drawLine(cx + sin * from, cy - cos * from, cx + sin * to, cy - cos * to);
    }
}
