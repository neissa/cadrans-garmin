import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Application;
import Toybox.Math;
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
        var face = new Face();
        return [face, new FaceDelegate(face)];
    }
}

// Un cadran ne reçoit que l'appui long (pas sa durée), avec sa position
class FaceDelegate extends WatchUi.WatchFaceDelegate {
    private var _face;

    function initialize(face) {
        WatchFaceDelegate.initialize();
        _face = face;
    }

    function onPress(event) {
        var point = event.getCoordinates();
        _face.press(point[0], point[1]);
        return true;
    }
}

// Positions en pixels pour l'écran 454 x 454 de la fēnix 8 47 mm
class Face extends WatchUi.WatchFace {
    // Pastels proposés ; les trois premiers sont les roses
    private const PALETTE = [0xFFB3C6, 0xFF85A8, 0xF4C2E8, 0xFFA8A0, 0xFFC9A3, 0xFFF0A6,
                             0xC9F5A6, 0xA6F0CE, 0x7FE0FF, 0xA9C4FF, 0xCBB6FF, 0xF2F2F7];
    private const DIM = 0x17405C;
    private const BG = 0x020C18;
    private const CENTER = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;

    private const DAYS = ["Dimanche", "Lundi", "Mardi", "Mercredi", "Jeudi", "Vendredi", "Samedi"];

    private var _asleep as Boolean = false;
    private var _ink = 0x7FE0FF;
    private var _sprites = [];
    private var _paletteUntil = 0;
    private var _time = null;
    // Météo relue toutes les 30 min, coucher du soleil une fois par jour ;
    // tant que la donnée manque, nouvel essai à chaque mise à jour
    private var _today = null;
    private var _todayAt = 0;
    private var _sunset = "--:--";
    private var _sunsetDay = 0;
    private var _text = null;

    function initialize() {
        WatchFace.initialize();
        _time = font(112, Graphics.FONT_NUMBER_HOT);
        _text = font(36, Graphics.FONT_TINY);
        var saved = Application.Storage.getValue("ink");
        if (saved != null) { _ink = saved; }
        var ids = [Rez.Drawables.Licorne, Rez.Drawables.Starship, Rez.Drawables.Navette, Rez.Drawables.Trex, Rez.Drawables.Mascotte];
        for (var i = 0; i < ids.size(); i++) {
            _sprites.add(WatchUi.loadResource(ids[i]));
        }
    }

    private function font(size, fallback) {
        var f = Graphics.getVectorFont({:face => ["RobotoCondensedBold", "RobotoRegular"], :size => size});
        return f != null ? f : fallback;
    }

    function onEnterSleep() as Void {
        _asleep = true;
        _paletteUntil = 0;
        WatchUi.requestUpdate();
    }

    function onExitSleep() as Void {
        _asleep = false;
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var settings = System.getDeviceSettings();
        var clock = System.getClockTime();
        var time = formatTime(clock.hour, clock.min);
        dc.setAntiAlias(true);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        if (_asleep && settings.requiresBurnInProtection) {
            var shift = (clock.min % 5 - 2) * 8;
            dc.setColor(DIM, Graphics.COLOR_TRANSPARENT);
            dc.drawText(227 + shift, 227 + shift, _time, time, CENTER);
            return;
        }

        if (Time.now().value() < _paletteUntil) {
            drawPalette(dc, time, clock.min);
            return;
        }

        // Fond à lignes de balayage
        dc.setColor(BG, Graphics.COLOR_TRANSPARENT);
        for (var y = 0; y < 454; y += 6) {
            dc.fillRectangle(0, y, 454, 4);
        }

        var now = Time.now().value();
        if (_today == null || now - _todayAt >= 1800) {
            _today = readWeather();
            _todayAt = now;
        }
        var day = Time.today().value();
        if (day != _sunsetDay) {
            _sunset = sunset();
            if (!_sunset.equals("--:--")) { _sunsetDay = day; }
        }
        drawWeather(dc);

        dc.setColor(_ink, Graphics.COLOR_TRANSPARENT);
        dc.drawText(170, 205, _time, time, CENTER);
        // day_of_week numérique : 1 = dimanche
        var date = Time.Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        dc.drawText(188, 270, _text, DAYS[date.day_of_week - 1] + " " + date.day.format("%02d") + "/" + date.month.format("%02d"), CENTER);

        var heartRate = readHeartRate();
        var steps = ActivityMonitor.getInfo().steps;
        heartIcon(dc, 155, 315);
        value(dc, 138, 315, heartRate == null ? "--" : heartRate.toString());
        sunIcon(dc, 285, 315, 7);
        value(dc, 267, 315, _sunset);
        stepsIcon(dc, 155, 357);
        value(dc, 138, 357, steps == null ? "--" : steps.toString());

        drawSprite(dc, 352, 252, clock.min);
        dc.setColor(_ink, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(105, 404, 50, 4);
        dc.fillRectangle(305, 404, 50, 4);
        batteryIcon(dc, 190, 406);
        value(dc, 285, 406, System.getSystemStats().battery.format("%d") + "%");
    }

    // Mesure en direct, sinon la dernière enregistrée par la montre
    private function readHeartRate() {
        var activity = Activity.getActivityInfo();
        if (activity != null && activity.currentHeartRate != null) {
            return activity.currentHeartRate;
        }
        var sample = ActivityMonitor.getHeartRateHistory(1, true).next();
        if (sample != null && sample.heartRate != ActivityMonitor.INVALID_HR_SAMPLE) {
            return sample.heartRate;
        }
        return null;
    }

    // Une image différente à chaque minute, teintée à la couleur d'accent
    private function drawSprite(dc as Graphics.Dc, x, y, min) as Void {
        var sprite = _sprites[min % _sprites.size()];
        dc.drawBitmap2(x - sprite.getWidth() / 2, y - sprite.getHeight() / 2, sprite, {:tintColor => _ink});
    }

    private function swatch(i) {
        var a = i * 2 * Math.PI / PALETTE.size();
        return [227 + Math.sin(a) * 188, 227 - Math.cos(a) * 188];
    }

    private function drawPalette(dc as Graphics.Dc, time, min) as Void {
        for (var i = 0; i < PALETTE.size(); i++) {
            var c = swatch(i);
            dc.setColor(PALETTE[i], Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(c[0], c[1], 33);
            if (PALETTE[i] == _ink) {
                dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(4);
                dc.drawCircle(c[0], c[1], 38);
            }
        }
        dc.setColor(_ink, Graphics.COLOR_TRANSPARENT);
        dc.drawText(227, 108, _text, time, CENTER);
        drawSprite(dc, 227, 235, min);
        dc.drawText(227, 346, _text, "Appui long", CENTER);
    }

    // Appui long sur l'image : ouvre l'anneau. Appui long sur une couleur : la valide.
    function press(x, y) as Void {
        var now = Time.now().value();
        if (now < _paletteUntil) {
            for (var i = 0; i < PALETTE.size(); i++) {
                var c = swatch(i);
                var dx = x - c[0];
                var dy = y - c[1];
                if (dx * dx + dy * dy <= 44 * 44) {
                    _ink = PALETTE[i];
                    Application.Storage.setValue("ink", _ink);
                }
            }
            _paletteUntil = 0;
        } else if (x > 290 && y > 160 && y < 345) {
            _paletteUntil = now + 20;
        }
        WatchUi.requestUpdate();
    }

    // Toujours sur 24 h, quel que soit le réglage de la montre
    private function formatTime(hour, min) as String {
        return hour.format("%02d") + ":" + min.format("%02d");
    }

    private function value(dc as Graphics.Dc, x, y, text) as Void {
        dc.setColor(_ink, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, _text, text, Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // La météo vient du téléphone : "--" tant qu'elle n'est pas synchronisée
    private function readWeather() {
        var days = Weather.getDailyForecast();
        return days != null && days.size() > 0 ? days[0] : Weather.getCurrentConditions();
    }

    private function drawWeather(dc as Graphics.Dc) as Void {
        var today = _today;
        var condition = today == null ? null : today.condition;
        var low = today == null ? null : today.lowTemperature;
        var high = today == null ? null : today.highTemperature;

        weatherIcon(dc, 227, 62, condition);
        dc.setColor(_ink, Graphics.COLOR_TRANSPARENT);
        dc.drawText(227, 123, _text, degrees(low) + " / " + degrees(high), CENTER);
        dc.fillRectangle(80, 123, 60, 4);
        dc.fillRectangle(314, 123, 60, 4);
    }

    private function degrees(celsius) as String {
        if (celsius == null) { return "--°"; }
        return celsius.format("%d") + "°";
    }

    private function weatherIcon(dc as Graphics.Dc, x, y, c) as Void {
        dc.setColor(_ink, Graphics.COLOR_TRANSPARENT);
        if (c == null || c == Weather.CONDITION_CLEAR || c == Weather.CONDITION_MOSTLY_CLEAR || c == Weather.CONDITION_FAIR) {
            sunIcon(dc, x, y, 13);
            return;
        }
        if (c == Weather.CONDITION_PARTLY_CLOUDY || c == Weather.CONDITION_PARTLY_CLEAR) {
            sunIcon(dc, x + 12, y - 10, 9);
            cloudIcon(dc, x - 6, y + 4);
            return;
        }
        if (c == Weather.CONDITION_FOG || c == Weather.CONDITION_HAZY || c == Weather.CONDITION_HAZE || c == Weather.CONDITION_MIST
                || c == Weather.CONDITION_SMOKE || c == Weather.CONDITION_DUST) {
            for (var i = 0; i < 4; i++) {
                dc.fillRectangle(x - 26 + (i % 2) * 8, y - 16 + i * 10, 44, 4);
            }
            return;
        }
        cloudIcon(dc, x, y - 6);
        dc.setPenWidth(4);
        if (c == Weather.CONDITION_THUNDERSTORMS || c == Weather.CONDITION_SCATTERED_THUNDERSTORMS || c == Weather.CONDITION_CHANCE_OF_THUNDERSTORMS) {
            dc.fillPolygon([[x + 2, y + 8], [x - 10, y + 24], [x - 1, y + 23], [x - 6, y + 36], [x + 10, y + 18], [x + 1, y + 19]]);
        } else if (c == Weather.CONDITION_SNOW || c == Weather.CONDITION_LIGHT_SNOW || c == Weather.CONDITION_HEAVY_SNOW
                || c == Weather.CONDITION_FLURRIES || c == Weather.CONDITION_CHANCE_OF_SNOW || c == Weather.CONDITION_ICE_SNOW
                || c == Weather.CONDITION_WINTRY_MIX || c == Weather.CONDITION_RAIN_SNOW || c == Weather.CONDITION_LIGHT_RAIN_SNOW) {
            for (var i = -1; i <= 1; i++) {
                dc.fillCircle(x + i * 14, y + 18 + (i == 0 ? 8 : 0), 4);
            }
        } else if (c == Weather.CONDITION_RAIN || c == Weather.CONDITION_LIGHT_RAIN || c == Weather.CONDITION_HEAVY_RAIN
                || c == Weather.CONDITION_SHOWERS || c == Weather.CONDITION_LIGHT_SHOWERS || c == Weather.CONDITION_HEAVY_SHOWERS
                || c == Weather.CONDITION_SCATTERED_SHOWERS || c == Weather.CONDITION_CHANCE_OF_SHOWERS
                || c == Weather.CONDITION_DRIZZLE || c == Weather.CONDITION_CLOUDY_CHANCE_OF_RAIN) {
            for (var i = -1; i <= 1; i++) {
                dc.drawLine(x + i * 14 + 3, y + 14, x + i * 14 - 3, y + 28);
            }
        }
        // toute autre condition : nuage seul
    }

    private function cloudIcon(dc as Graphics.Dc, x, y) as Void {
        dc.fillCircle(x - 13, y, 11);
        dc.fillCircle(x + 3, y - 7, 15);
        dc.fillCircle(x + 17, y + 1, 10);
        dc.fillRectangle(x - 13, y, 30, 12);
    }

    private function sunset() as String {
        var weather = Weather.getCurrentConditions();
        if (weather == null || weather.observationLocationPosition == null) {
            return "--:--";
        }
        var moment = Weather.getSunset(weather.observationLocationPosition, Time.now());
        if (moment == null) {
            return "--:--";
        }
        var info = Time.Gregorian.info(moment, Time.FORMAT_SHORT);
        return formatTime(info.hour, info.min);
    }


    private function heartIcon(dc as Graphics.Dc, x, y) as Void {
        dc.setColor(_ink, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x - 7, y - 5, 8);
        dc.fillCircle(x + 7, y - 5, 8);
        dc.fillPolygon([[x - 15, y - 2], [x + 15, y - 2], [x, y + 14]]);
    }

    private function sunIcon(dc as Graphics.Dc, x, y, r) as Void {
        dc.setColor(_ink, Graphics.COLOR_TRANSPARENT);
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
        dc.setColor(_ink, Graphics.COLOR_TRANSPARENT);
        dc.fillEllipse(x - 7, y - 4, 6, 10);
        dc.fillEllipse(x + 7, y + 3, 6, 10);
    }

    private function batteryIcon(dc as Graphics.Dc, x, y) as Void {
        dc.setColor(_ink, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(3);
        dc.drawRectangle(x - 15, y - 9, 28, 18);
        dc.fillRectangle(x + 13, y - 4, 4, 8);
        dc.fillRectangle(x - 11, y - 5, (20 * System.getSystemStats().battery / 100).toNumber(), 10);
    }
}
