import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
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
    private const MOON_Y = 328;
    private const DIAL = 0x070B24;
    private const CENTER = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;

    private var _asleep as Boolean = false;
    private var _num = null;
    private var _date = null;

    function initialize() {
        WatchFace.initialize();
        _num = font("RobotoCondensedBold", 24);
        _date = font("RobotoRegular", 60);
    }

    private function font(face, size) {
        return Graphics.getVectorFont({:face => [face, "RobotoRegular"], :size => size});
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

        if (_asleep && System.getDeviceSettings().requiresBurnInProtection) {
            line(dc, C, hour, 50, 120, 3, Graphics.COLOR_DK_GRAY);
            line(dc, C, minute, 50, 190, 2, Graphics.COLOR_DK_GRAY);
            return;
        }

        dc.setColor(DIAL, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(C, C, C);
        drawStars(dc);
        drawRing(dc);
        drawDate(dc);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(322, C, Graphics.FONT_XTINY, "MOONPHASE", CENTER);
        drawMoon(dc, clock.sec);

        hand(dc, hour, 130, 9);
        hand(dc, minute, 188, 7);
        dc.setColor(0xC8CCD4, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(C, C, 10);
    }

    // Semis pseudo-aléatoire à graine fixe : le même ciel à chaque rafraîchissement
    private function drawStars(dc as Graphics.Dc) as Void {
        var seed = 1;
        var colors = [0x3D4C8C, 0x6B7FD0, 0xC9D2FF];
        for (var i = 0; i < 500; i++) {
            seed = (seed * 75 + 74) % 65537;
            var x = seed % 454;
            seed = (seed * 75 + 74) % 65537;
            var y = seed % 454;
            dc.setColor(colors[i % 3], Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x, y, i % 11 == 0 ? 3 : 2, i % 11 == 0 ? 3 : 2);
        }
    }

    private function drawRing(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawCircle(C, C, 195);
        for (var i = 1; i <= 12; i++) {
            line(dc, C, i / 12.0, 188, 196, 12, Graphics.COLOR_WHITE);
            var text = (i * 5).format("%02d");
            var a = i * Math.PI / 6;
            var x = C + Math.sin(a) * 212;
            var y = C - Math.cos(a) * 212;
            if (_num == null) {
                dc.drawText(x, y, Graphics.FONT_XTINY, text, CENTER);
            } else {
                dc.drawAngledText(x, y, _num, text, CENTER, (360 - i * 30) % 360);
            }
        }
    }

    // Grand quantième à deux guichets
    private function drawDate(dc as Graphics.Dc) as Void {
        var day = Time.Gregorian.info(Time.now(), Time.FORMAT_SHORT).day.format("%02d");
        for (var i = 0; i < 2; i++) {
            var x = 182 + i * 46;
            dc.setColor(0xB8BCC4, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x, 80, 44, 62);
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x + 4, 84, 36, 54);
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x + 22, 111, _date != null ? _date : Graphics.FONT_MEDIUM, day.substring(i, i + 1), CENTER);
        }
    }

    // Fraction du cycle lunaire : 0 = nouvelle lune, 0.5 = pleine lune.
    // shortcut: cycle moyen (écart possible d'environ 15 h), des éphémérides si plus de précision voulue
    private function moonPhase() {
        var days = (Time.now().value() - 947182440) / 86400.0;
        var cycles = days / 29.530588853;
        return cycles - Math.floor(cycles);
    }

    private function drawMoon(dc as Graphics.Dc, sec) as Void {
        var phase = moonPhase();
        var edge = Math.cos(phase * 2 * Math.PI);
        var r = 36;

        dc.setColor(0x15245C, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(C, MOON_Y, 72);
        dc.setColor(0xE0B84A, Graphics.COLOR_TRANSPARENT);
        var starsX = [-52, -34, -16, 18, 40, 54, -46, 48];
        var starsY = [-20, -44, -56, -54, -42, -14, 18, 20];
        for (var i = 0; i < starsX.size(); i++) {
            dc.fillCircle(C + starsX[i], MOON_Y + starsY[i], 3);
        }

        // Forme réelle de la phase, ligne par ligne (vue de l'hémisphère nord)
        dc.setPenWidth(1);
        for (var dy = -r; dy <= r; dy++) {
            var half = Math.sqrt(r * r - dy * dy);
            var from = phase < 0.5 ? half * edge : -half;
            var to = phase < 0.5 ? half : -half * edge;
            if (to - from >= 1) {
                dc.drawLine(C + from, MOON_Y + dy, C + to, MOON_Y + dy);
            }
        }

        // Couronne pointillée et petite seconde
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < 60; i++) {
            var a = i * Math.PI / 30;
            dc.fillCircle(C + Math.sin(a) * 76, MOON_Y - Math.cos(a) * 76, i % 5 == 0 ? 3 : 1);
        }
        if (!_asleep) {
            line(dc, MOON_Y, sec / 60.0, -28, 70, 3, 0xC8CCD4);
        }
        dc.setColor(0xC8CCD4, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(C, MOON_Y, 6);
    }

    // Aiguille effilée avec son filet luminescent
    private function hand(dc as Graphics.Dc, turn, length, width) as Void {
        var a = turn * 2 * Math.PI;
        var sin = Math.sin(a);
        var cos = Math.cos(a);
        dc.setColor(0xC8CCD4, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([
            [C + sin * length, C - cos * length],
            [C + cos * width, C + sin * width],
            [C - sin * 28, C + cos * 28],
            [C - cos * width, C - sin * width]
        ]);
        line(dc, C, turn, length * 0.3, length * 0.75, 3, Graphics.COLOR_WHITE);
    }

    // Trait radial autour de (C, cy) : turn est la fraction de tour depuis le haut
    private function line(dc as Graphics.Dc, cy, turn, from, to, width, color) as Void {
        var sin = Math.sin(turn * 2 * Math.PI);
        var cos = Math.cos(turn * 2 * Math.PI);
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(width);
        dc.drawLine(C + sin * from, cy - cos * from, C + sin * to, cy - cos * to);
    }
}
