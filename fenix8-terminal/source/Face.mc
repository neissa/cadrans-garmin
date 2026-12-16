import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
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
    private const INK = 0x7FE0FF;
    private const DIM = 0x17405C;
    private const BG = 0x020C18;
    private const CENTER = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;

    private var _asleep as Boolean = false;
    private var _time = null;
    private var _text = null;
    private var _tab = null;

    function initialize() {
        WatchFace.initialize();
        _time = font(112, Graphics.FONT_NUMBER_HOT);
        _text = font(36, Graphics.FONT_TINY);
        _tab = font(28, Graphics.FONT_XTINY);
    }

    private function font(size, fallback) {
        var f = Graphics.getVectorFont({:face => ["RobotoCondensedBold", "RobotoRegular"], :size => size});
        return f != null ? f : fallback;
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
        var settings = System.getDeviceSettings();
        var clock = System.getClockTime();
        var time = formatTime(clock.hour, clock.min, settings.is24Hour);
        dc.setAntiAlias(true);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        if (_asleep && settings.requiresBurnInProtection) {
            var shift = (clock.min % 5 - 2) * 8;
            dc.setColor(DIM, Graphics.COLOR_TRANSPARENT);
            dc.drawText(227 + shift, 227 + shift, _time, time, CENTER);
            return;
        }

        // Fond à lignes de balayage
        dc.setColor(BG, Graphics.COLOR_TRANSPARENT);
        for (var y = 0; y < 454; y += 6) {
            dc.fillRectangle(0, y, 454, 4);
        }

        drawWeather(dc, settings);
        drawTabs(dc);

        dc.setColor(INK, Graphics.COLOR_TRANSPARENT);
        dc.drawText(170, 205, _time, time, CENTER);
        var date = Time.Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        dc.drawText(205, 270, _text, date.month.toUpper() + " " + date.day, CENTER);

        var activity = Activity.getActivityInfo();
        var heartRate = activity == null ? null : activity.currentHeartRate;
        var steps = ActivityMonitor.getInfo().steps;
        heartIcon(dc, 155, 315);
        value(dc, 138, 315, heartRate == null ? "--" : heartRate.toString());
        sunIcon(dc, 285, 315, 7);
        value(dc, 267, 315, sunset(settings.is24Hour));
        stepsIcon(dc, 155, 357);
        value(dc, 138, 357, steps == null ? "--" : steps.toString());
        batteryIcon(dc, 285, 357);
        value(dc, 267, 357, System.getSystemStats().battery.format("%d") + "%");

        drawMascot(dc, 350, 175);
        drawStatus(dc, settings);
        gearIcon(dc, 227, 410);
    }

    private function formatTime(hour, min, is24) as String {
        if (!is24) {
            hour = hour % 12;
            if (hour == 0) { hour = 12; }
        }
        return hour.format("%02d") + ":" + min.format("%02d");
    }

    private function value(dc as Graphics.Dc, x, y, text) as Void {
        dc.setColor(INK, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, _text, text, Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // La météo vient du téléphone : "--" tant qu'elle n'est pas synchronisée
    private function drawWeather(dc as Graphics.Dc, settings) as Void {
        var weather = Weather.getCurrentConditions();
        var temp = "--°";
        if (weather != null && weather.temperature != null) {
            var t = weather.temperature;
            if (settings.temperatureUnits == System.UNIT_STATUTE) { t = t * 9 / 5 + 32; }
            temp = t.format("%d") + "°";
        }
        dc.setColor(INK, Graphics.COLOR_TRANSPARENT);
        sunIcon(dc, 190, 42, 11);
        dc.drawText(227, 82, _text, temp, CENTER);
        dc.fillRectangle(125, 82, 62, 4);
        dc.fillRectangle(267, 82, 62, 4);
    }

    private function sunset(is24) as String {
        var weather = Weather.getCurrentConditions();
        if (weather == null || weather.observationLocationPosition == null) {
            return "--:--";
        }
        var moment = Weather.getSunset(weather.observationLocationPosition, Time.now());
        if (moment == null) {
            return "--:--";
        }
        var info = Time.Gregorian.info(moment, Time.FORMAT_SHORT);
        return formatTime(info.hour, info.min, is24);
    }

    private function drawTabs(dc as Graphics.Dc) as Void {
        var names = ["TIM", "STA", "WTR", "MAP"];
        var xs = [130, 196, 262, 328];
        dc.setColor(INK, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < 4; i++) {
            dc.drawText(xs[i], 133, _tab, names[i], CENTER);
        }
        dc.setPenWidth(4);
        // Cadre ouvert autour de l'onglet actif
        dc.drawLine(52, 133, 98, 133);
        dc.drawLine(98, 133, 98, 153);
        dc.drawLine(98, 153, 162, 153);
        dc.drawLine(162, 153, 162, 133);
        dc.drawLine(224, 133, 234, 133);
        dc.drawLine(290, 133, 300, 133);
        dc.drawLine(356, 133, 402, 133);
    }

    // Petit robot, personnage original
    private function drawMascot(dc as Graphics.Dc, x, y) as Void {
        dc.setColor(INK, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(4);
        dc.drawLine(x, y, x, y + 16);
        dc.fillCircle(x, y, 6);
        dc.fillRoundedRectangle(x - 32, y + 14, 64, 50, 14);
        dc.fillRoundedRectangle(x - 24, y + 70, 48, 56, 10);
        dc.setPenWidth(10);
        dc.drawLine(x - 28, y + 78, x - 42, y + 112);
        dc.drawLine(x + 28, y + 78, x + 44, y + 58);
        dc.drawLine(x - 12, y + 126, x - 16, y + 156);
        dc.drawLine(x + 12, y + 126, x + 20, y + 156);
        dc.setColor(BG, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x - 14, y + 35, 7);
        dc.fillCircle(x + 14, y + 35, 7);
        dc.fillRectangle(x - 14, y + 50, 28, 5);
        dc.fillCircle(x, y + 94, 9);
    }

    // Notifications, alarme, Bluetooth : clair si actif
    private function drawStatus(dc as Graphics.Dc, settings) as Void {
        var active = [settings.notificationCount > 0, settings.alarmCount > 0, settings.phoneConnected];
        for (var i = 0; i < 3; i++) {
            var y = 188 + i * 40;
            dc.setColor(active[i] ? INK : DIM, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(400, y, 32, 32);
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(3);
            if (i == 0) {
                dc.drawRectangle(405, y + 9, 22, 15);
                dc.drawLine(405, y + 9, 416, y + 18);
                dc.drawLine(416, y + 18, 427, y + 9);
            } else if (i == 1) {
                dc.drawCircle(416, y + 17, 10);
                dc.drawLine(416, y + 17, 416, y + 10);
                dc.drawLine(416, y + 17, 421, y + 17);
            } else {
                dc.drawLine(416, y + 5, 416, y + 27);
                dc.drawLine(416, y + 5, 423, y + 11);
                dc.drawLine(423, y + 11, 409, y + 22);
                dc.drawLine(416, y + 27, 423, y + 21);
                dc.drawLine(423, y + 21, 409, y + 10);
            }
        }
    }

    private function heartIcon(dc as Graphics.Dc, x, y) as Void {
        dc.setColor(INK, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x - 7, y - 5, 8);
        dc.fillCircle(x + 7, y - 5, 8);
        dc.fillPolygon([[x - 15, y - 2], [x + 15, y - 2], [x, y + 14]]);
    }

    private function sunIcon(dc as Graphics.Dc, x, y, r) as Void {
        dc.setColor(INK, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(4);
        dc.drawCircle(x, y, r);
        var d = r + 5;
        var e = r + 9;
        dc.drawLine(x - e, y, x - d, y);
        dc.drawLine(x + d, y, x + e, y);
        dc.drawLine(x, y - e, x, y - d);
        dc.drawLine(x, y + d, x, y + e);
        var f = d * 0.7;
        var g = e * 0.7;
        dc.drawLine(x - g, y - g, x - f, y - f);
        dc.drawLine(x + f, y - f, x + g, y - g);
        dc.drawLine(x - g, y + g, x - f, y + f);
        dc.drawLine(x + f, y + f, x + g, y + g);
    }

    private function stepsIcon(dc as Graphics.Dc, x, y) as Void {
        dc.setColor(INK, Graphics.COLOR_TRANSPARENT);
        dc.fillEllipse(x - 7, y - 4, 6, 10);
        dc.fillEllipse(x + 7, y + 3, 6, 10);
    }

    private function batteryIcon(dc as Graphics.Dc, x, y) as Void {
        dc.setColor(INK, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(3);
        dc.drawRectangle(x - 15, y - 9, 28, 18);
        dc.fillRectangle(x + 13, y - 4, 4, 8);
        dc.fillRectangle(x - 11, y - 5, (20 * System.getSystemStats().battery / 100).toNumber(), 10);
    }

    private function gearIcon(dc as Graphics.Dc, x, y) as Void {
        dc.setColor(INK, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(x - 95, y - 2, 55, 4);
        dc.fillRectangle(x + 40, y - 2, 55, 4);
        dc.fillRectangle(x - 5, y - 21, 10, 42);
        dc.fillRectangle(x - 21, y - 5, 42, 10);
        dc.fillPolygon([[x - 17, y - 11], [x - 11, y - 17], [x + 17, y + 11], [x + 11, y + 17]]);
        dc.fillPolygon([[x + 11, y - 17], [x + 17, y - 11], [x - 11, y + 17], [x - 17, y + 11]]);
        dc.fillCircle(x, y, 15);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, y, 6);
    }
}
