import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;
import Toybox.Weather;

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
    private const SILVER = 0xB8BCC4;
    private const LUME = 0x7CFF9E;
    private const CENTER = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;

    private var _asleep as Boolean = false;
    private var _white = 0xFFFFFF;
    // Lever et coucher du soleil calculés une fois par jour
    private var _sunDay = 0;
    private var _sunrise = null;
    private var _sunset = null;
    private var _num = null;
    private var _date = null;
    private var _moon = null;
    private var _sky = null;
    private var _silver = null;

    function initialize() {
        WatchFace.initialize();
        _num = font("RobotoCondensedBold", 24);
        _date = font("RobotoRegular", 60);
        _moon = WatchUi.loadResource(Rez.Drawables.Moon);
        _sky = WatchUi.loadResource(Rez.Drawables.Sky);
        _silver = new Graphics.BitmapTexture({:bitmap => WatchUi.loadResource(Rez.Drawables.Silver)});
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
        _white = isNight(clock.hour) ? LUME : 0xFFFFFF;
        var minute = clock.min / 60.0;
        var hour = (clock.hour % 12 + minute) / 12.0;
        dc.setAntiAlias(true);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        if (_asleep && System.getDeviceSettings().requiresBurnInProtection) {
            line(dc, C, hour, 50, 120, 3, _white == LUME ? 0x1F7A45 : Graphics.COLOR_DK_GRAY);
            line(dc, C, minute, 50, 190, 2, _white == LUME ? 0x1F7A45 : Graphics.COLOR_DK_GRAY);
            return;
        }

        dc.drawBitmap(0, 0, _sky);
        drawRing(dc);
        drawDate(dc);
        drawMoon(dc, clock.sec);

        hand(dc, hour, 129, 79);
        hand(dc, minute, 191, 109);
        dc.setColor(SILVER, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(C, C, 7);
        dc.setColor(0x50545C, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(C, C, 2);
    }

    private function drawRing(dc as Graphics.Dc) as Void {
        dc.setColor(_white, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawCircle(C, C, 195);
        for (var i = 1; i <= 12; i++) {
            marker(dc, i / 12.0);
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

    // Du coucher au lever du soleil ; 20 h - 7 h tant que la météo n'a pas donné la position
    private function isNight(hour) as Boolean {
        var day = Time.today().value();
        if (day != _sunDay) {
            var weather = Weather.getCurrentConditions();
            if (weather != null && weather.observationLocationPosition != null) {
                var sunrise = Weather.getSunrise(weather.observationLocationPosition, Time.now());
                var sunset = Weather.getSunset(weather.observationLocationPosition, Time.now());
                if (sunrise != null && sunset != null) {
                    _sunrise = sunrise.value();
                    _sunset = sunset.value();
                    _sunDay = day;
                }
            }
        }
        if (_sunrise == null) {
            return hour >= 20 || hour < 7;
        }
        // hors du jour calculé (position perdue), on garde les heures de la veille
        var sinceMidnight = Time.now().value() - day;
        return sinceMidnight < (_sunrise - _sunDay) || sinceMidnight > (_sunset - _sunDay);
    }

    // Grand quantième à deux guichets
    private function drawDate(dc as Graphics.Dc) as Void {
        var day = Time.Gregorian.info(Time.now(), Time.FORMAT_SHORT).day.format("%02d");
        for (var i = 0; i < 2; i++) {
            var x = 182 + i * 46;
            dc.setFill(_silver);
            dc.fillRectangle(x, 80, 44, 62);
            dc.setColor(_white, Graphics.COLOR_TRANSPARENT);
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
        var r = 52;

        dc.setColor(0x15245C, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(C, MOON_Y, 72);
        dc.drawBitmap(C - r, MOON_Y - r, _moon);

        // Ombre de la phase sur la photo, ligne par ligne (vue de l'hémisphère nord)
        dc.setAntiAlias(false);
        dc.setStroke(Graphics.createColor(215, 7, 11, 36));
        dc.setPenWidth(1);
        for (var dy = -r; dy <= r; dy++) {
            var half = Math.sqrt(r * r - dy * dy);
            var from = phase < 0.5 ? -half : -half * edge;
            var to = phase < 0.5 ? half * edge : half;
            if (to - from >= 1) {
                dc.drawLine(C + from, MOON_Y + dy, C + to, MOON_Y + dy);
            }
        }
        dc.setAntiAlias(true);

        // Couronne pointillée et petite seconde
        dc.setColor(_white == LUME ? LUME : Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < 60; i++) {
            var a = i * Math.PI / 30;
            dc.fillCircle(C + Math.sin(a) * 76, MOON_Y - Math.cos(a) * 76, i % 5 == 0 ? 3 : 1);
        }
        if (!_asleep) {
            line(dc, MOON_Y, sec / 60.0, -28, 70, 3, SILVER);
        }
        dc.setColor(SILVER, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(C, MOON_Y, 6);
    }

    // Aiguille « dauphine », proportions relevées sur la photo de référence
    private function hand(dc as Graphics.Dc, turn, length, lumeEnd) as Void {
        var a = turn * 2 * Math.PI;
        var sin = Math.sin(a);
        var cos = Math.cos(a);
        dc.setFill(_silver);
        dc.fillPolygon([
            point(sin, cos, length, 0),
            point(sin, cos, 18, 10),
            point(sin, cos, -36, 3),
            point(sin, cos, -36, -3),
            point(sin, cos, 18, -10)
        ]);
        // trait luminescent, centré sur l'aiguille
        dc.setColor(_white, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([
            point(sin, cos, 20, 2.5),
            point(sin, cos, lumeEnd, 2.5),
            point(sin, cos, lumeEnd, -2.5),
            point(sin, cos, 20, -2.5)
        ]);
    }

    // Point à la distance d du centre le long de l'aiguille, décalé de side sur le côté
    private function point(sin, cos, d, side) {
        return [C + sin * d + cos * side, C - cos * d + sin * side];
    }

    // Index rectangulaire à angles droits, aligné sur le rayon
    private function marker(dc as Graphics.Dc, turn) as Void {
        var sin = Math.sin(turn * 2 * Math.PI);
        var cos = Math.cos(turn * 2 * Math.PI);
        dc.setColor(_white, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon([point(sin, cos, 187, -9), point(sin, cos, 197, -9), point(sin, cos, 197, 9), point(sin, cos, 187, 9)]);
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
