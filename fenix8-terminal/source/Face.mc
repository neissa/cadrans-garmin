import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Application;
import Toybox.Background;
import Toybox.Communications;
import Toybox.Math;
import Toybox.Position;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;
import Toybox.Weather;

(:background)
class App extends Application.AppBase {
    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        // prochain vol Starship, via le téléphone : toutes les 6 h, ou 5 min tant qu'aucune date n'est arrivée
        schedule(Application.Storage.getValue("launch") == null ? 300 : 6 * 3600);
        var face = new Face();
        return [face, new FaceDelegate(face)];
    }

    // Réenregistrer efface l'attente en cours : à chaque redémarrage du cadran le délai repartait de zéro
    private function schedule(wait as Number) as Void {
        var current = Background.getTemporalEventRegisteredTime();
        if (!(current instanceof Time.Duration) || current.value() != wait) {
            Background.registerForTemporalEvent(new Time.Duration(wait));
        }
    }

    function getServiceDelegate() {
        return [new LaunchService()];
    }

    function onBackgroundData(data) {
        if (data instanceof Array) {
            Application.Storage.setValue("launch", data);
            schedule(6 * 3600);
        } else {
            Application.Storage.setValue("launchError", data);  // code HTTP ou liaison téléphone
        }
        WatchUi.requestUpdate();
    }
}

// Tâche de fond : [date du lancement, statut] ; base publique Launch Library 2, sans clé
(:background)
class LaunchService extends System.ServiceDelegate {
    function initialize() {
        ServiceDelegate.initialize();
    }

    function onTemporalEvent() {
        Communications.makeWebRequest("https://ll.thespacedevs.com/2.2.0/launch/upcoming/",
            {"search" => "Starship", "limit" => 1, "mode" => "list"},
            {:method => Communications.HTTP_REQUEST_METHOD_GET, :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON},
            method(:onReceive));
    }

    function onReceive(code as Number, data as Dictionary or String or Null) as Void {
        var launch = null;
        if (code == 200 && data instanceof Dictionary) {
            var results = data["results"] as Array?;
            if (results != null && results.size() > 0) {
                var next = results[0] as Dictionary;
                var status = next["status"] as Dictionary;
                launch = [next["net"], status["id"]];
            }
        }
        Background.exit(launch == null ? code : launch);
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
    private const BG = 0x071A2C;  // bandes de fond, assez claires pour se voir sur l'AMOLED
    private const CENTER = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;

    private const NAMES = ["Licorne", "Starship", "Navette", "T-rex", "Mecano"];
    private const DAYS = ["Dimanche", "Lundi", "Mardi", "Mercredi", "Jeudi", "Vendredi", "Samedi"];

    private var _asleep as Boolean = false;
    private var _ink = 0x7FE0FF;
    private var _sprites = [];
    private var _full = false;  // veille : cadran complet atténué au lieu de la grande heure
    private var _mode = -1;  // -1 : toutes à la suite, sinon l'image choisie
    private var _digits = [];
    private var _paletteUntil = 0;
    private var _nightUntil = 0;
    // Vol du Starship (ms) : décollage, 5 s d'absence, retour du booster, retour du vaisseau
    private const LIFTOFF = 2300;
    private const BOOSTER = LIFTOFF + 5000;
    private const SHIP = BOOSTER + 2000;
    private const LANDED = SHIP + 2000;
    private var _flight = null;  // System.getTimer() au décollage, null : au sol
    private var _ship = null;
    private var _booster = null;
    private var _timer = new Timer.Timer();
    private var _time = null;
    // Météo relue toutes les 30 min, coucher du soleil une fois par jour ;
    // tant que la donnée manque, nouvel essai à chaque mise à jour
    private var _today = null;
    private var _todayAt = 0;
    private var _sunset = "--:--";
    private var _sunsetDay = 0;
    // Nuages prévus, en %, relus toutes les 10 min : le jour, une heure après le coucher ; la nuit, dans une heure
    private var _night = null;
    private var _sunrise = null;
    private var _moon = null;
    private var _clouds = null;
    private var _cloudsAt = 0;
    private var _text = null;
    private var _small = null;

    function initialize() {
        WatchFace.initialize();
        _time = font(112, Graphics.FONT_NUMBER_HOT);
        _text = font(36, Graphics.FONT_TINY);
        _small = font(26, Graphics.FONT_XTINY);
        _ship = WatchUi.loadResource(Rez.Drawables.Vaisseau);
        _booster = WatchUi.loadResource(Rez.Drawables.Booster);
        _moon = WatchUi.loadResource(Rez.Drawables.Lune);
        var digits = [Rez.Drawables.D0, Rez.Drawables.D1, Rez.Drawables.D2, Rez.Drawables.D3, Rez.Drawables.D4, Rez.Drawables.D5,
                      Rez.Drawables.D6, Rez.Drawables.D7, Rez.Drawables.D8, Rez.Drawables.D9, Rez.Drawables.D10];
        for (var i = 0; i < digits.size(); i++) {
            _digits.add(WatchUi.loadResource(digits[i]));
        }
        var saved = Application.Storage.getValue("ink");
        if (saved != null) { _ink = saved; }
        var mode = Application.Storage.getValue("image");
        if (mode != null) { _mode = mode; }
        _full = Application.Storage.getValue("full") == true;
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
        _nightUntil = 0;
        _timer.stop();  // interdit en veille
        WatchUi.requestUpdate();
    }

    function onExitSleep() as Void {
        _asleep = false;
        // la veille coupe l'animation : le retour se joue au réveil
        if (_flight != null) { fly(BOOSTER); }
        WatchUi.requestUpdate();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var settings = System.getDeviceSettings();
        var clock = System.getClockTime();
        var time = formatTime(clock.hour, clock.min);
        dc.setAntiAlias(true);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        var lowPower = _asleep && settings.requiresBurnInProtection;
        if (lowPower && !_full) {
            var shift = (clock.min % 5 - 2) * 8;
            dc.setColor(_ink, Graphics.COLOR_TRANSPARENT);
            thinTime(dc, 227 + shift, 227 + shift, time);
            return;
        }

        if (Time.now().value() < _paletteUntil) {
            drawPalette(dc, clock.min);
            return;
        }
        if (Time.now().value() < _nightUntil) {
            drawNightHours(dc);
            return;
        }

        var ink = _ink;
        if (lowPower) {
            _ink = (ink >> 1) & 0x7F7F7F;  // demi-luminosité, rétablie en fin de dessin
        } else {
            // Fond à lignes de balayage
            dc.setColor(BG, Graphics.COLOR_TRANSPARENT);
            for (var y = 0; y < 454; y += 6) {
                dc.fillRectangle(0, y, 454, 4);
            }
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
            _clouds = null;
        }
        if (_night != null && (_clouds == null || now - _cloudsAt >= 600)) {
            _clouds = readClouds(now);
            _cloudsAt = now;
        }
        drawNight(dc);
        drawWeather(dc);

        dc.setColor(_ink, Graphics.COLOR_TRANSPARENT);
        dc.drawText(150, 205, _time, time, CENTER);
        // day_of_week numérique : 1 = dimanche
        var date = Time.Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        dc.drawText(156, 270, _text, DAYS[date.day_of_week - 1] + " " + date.day.format("%02d") + "/" + date.month.format("%02d"), CENTER);

        var heartRate = readHeartRate();
        var steps = ActivityMonitor.getInfo().steps;
        heartIcon(dc, 148, 312);
        value(dc, 122, 312, heartRate == null ? "--" : heartRate.toString());
        sunIcon(dc, 270, 312, 7);
        value(dc, 251, 312, _sunset);
        // pas : centrés sous la ligne du dessus, du début des battements au bout du soleil (x = 286)
        var left = 122 - dc.getTextWidthInPixels(heartRate == null ? "--" : heartRate.toString(), _text);
        var count = steps == null ? "--" : steps.toString();
        var right = (left + 286) / 2 + (dc.getTextWidthInPixels(count, _text) - 36) / 2;
        value(dc, right, 357, count);
        stepsIcon(dc, right + 23, 357);

        if (_flight == null) { drawSprite(dc, 358, 248, clock.min); }
        if (spriteIndex(clock.min) == 1) {  // 1 = Starship
            drawLaunch(dc);
        }
        dc.setColor(_ink, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(105, 404, 50, 4);
        dc.fillRectangle(305, 404, 50, 4);
        batteryIcon(dc, 190, 406);
        value(dc, 285, 406, System.getSystemStats().battery.format("%d") + "%");
        drawCountdown(dc);
        if (_flight != null && !_asleep) { drawFlight(dc, System.getTimer() - _flight); }
        _ink = ink;
    }

    // Compte à rebours réglé dans Garmin Connect : nom et date "JJ/MM/AAAA" ; rien tant qu'il n'est pas réglé ou une fois passé
    private function drawCountdown(dc as Graphics.Dc) as Void {
        var parts = split(Application.Properties.getValue("eventDate") as String);
        if (parts == null) { return; }
        var today = Time.Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var days = (Time.Gregorian.moment({:year => parts[2], :month => parts[1], :day => parts[0]}).value()
                    - Time.Gregorian.moment({:year => today.year, :month => today.month, :day => today.day}).value()) / 86400;
        if (days < 0) { return; }
        var name = Application.Properties.getValue("eventName") as String;
        if (name.length() > 8) { name = name.substring(0, 8); }
        dc.setColor(_ink, Graphics.COLOR_TRANSPARENT);
        dc.drawText(227, 432, _small, (name.length() > 0 ? name + " " : "") + "J-" + days, CENTER);
    }

    // "JJ/MM/AAAA" -> [jour, mois, année], ou null si la saisie est invalide
    private function split(text as String?) as Array<Number>? {
        if (text == null || text.length() != 10 || text.substring(2, 3).equals("/") == false || text.substring(5, 6).equals("/") == false) { return null; }
        var day = text.substring(0, 2).toNumber();
        var month = text.substring(3, 5).toNumber();
        var year = text.substring(6, 10).toNumber();
        if (day == null || month == null || year == null || day < 1 || day > 31 || month < 1 || month > 12 || year < 2000) { return null; }
        return [day, month, year];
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

    private function spriteIndex(min) {
        if (_flight != null) { return 1; }
        return _mode < 0 ? min % _sprites.size() : _mode;
    }

    // Image choisie (ou une différente à chaque minute), teintée à la couleur d'accent
    private function drawSprite(dc as Graphics.Dc, x, y, min) as Void {
        var sprite = _sprites[spriteIndex(min)];
        dc.drawBitmap2(x - sprite.getWidth() / 2, y - sprite.getHeight() / 2, sprite, {:tintColor => _ink});
    }

    // Lance l'animation, à l'instant donné du vol
    private function fly(at) as Void {
        _flight = System.getTimer() - at;
        _timer.start(method(:tick), 60, true);
    }

    function tick() as Void {
        if (_flight != null && System.getTimer() - _flight >= LANDED) {
            _flight = null;
            _timer.stop();
        }
        WatchUi.requestUpdate();
    }

    // Posé, le booster a sa base à y = 343 et le vaisseau, sur lui, à y = 233
    private function drawFlight(dc as Graphics.Dc, t) as Void {
        if (t < LIFTOFF) {
            var smoke = t.toFloat() / LIFTOFF;
            dc.setFill(((150 * (1 - smoke)).toNumber() << 24) | _ink);
            for (var i = -3; i <= 3; i++) {
                dc.fillCircle(358 + i * (5 + 14 * smoke), 340 - (i % 2).abs() * 5, 6 + 8 * smoke);
            }
            var up = t < 500 ? 0 : (t - 500) / 1000.0;
            drawStage(dc, _sprites[1], 358, 343 - 125 * up * up, 0, t < 500 ? t / 500.0 : 1);
            return;
        }
        if (t < BOOSTER) { return; }
        drawReturn(dc, _booster, 343, (t - BOOSTER) / 2000.0);
        if (t >= SHIP) {
            drawReturn(dc, _ship, 233, (t - SHIP) / 2000.0);
        }
    }

    // Du coin haut gauche jusqu'à sa place : incliné, puis redressé et freiné à la verticale
    private function drawReturn(dc as Graphics.Dc, sprite, ground, p) as Void {
        if (p >= 1) {
            drawStage(dc, sprite, 358, ground, 0, 0);
            return;
        }
        var left = p < 0.8 ? 1 - p / 0.8 : 0;
        drawStage(dc, sprite, 358 - 400 * left * left, ground * p * p * (3 - 2 * p), -0.9 * left, p < 0.45 ? 0 : 0.7);
    }

    // Une image, sa base centrée en (x, y), tournée de angle ; flamme de 0 (éteinte) à 1
    private function drawStage(dc as Graphics.Dc, sprite, x, y, angle, flame) as Void {
        if (flame > 0) {
            var length = flame * (38 + Math.rand() % 14);
            var sin = Math.sin(angle);
            var cos = Math.cos(angle);
            for (var i = 0; i < 2; i++) {
                var w = i == 0 ? 9 : 5;
                var l = i == 0 ? length : length * 0.55;
                dc.setColor(i == 0 ? shade(0.6) : Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
                dc.fillPolygon([[x - w * cos, y - w * sin], [x + w * cos, y + w * sin],
                                [x + w * 0.8 * cos - l * 0.5 * sin, y + w * 0.8 * sin + l * 0.5 * cos],
                                [x - l * sin, y + l * cos],
                                [x - w * 0.8 * cos - l * 0.5 * sin, y - w * 0.8 * sin + l * 0.5 * cos]]);
            }
        }
        var transform = new Graphics.AffineTransform();
        transform.rotate(angle);
        transform.translate(-sprite.getWidth() / 2.0, -sprite.getHeight());
        dc.drawBitmap2(x, y, sprite, {:transform => transform, :filterMode => Graphics.FILTER_MODE_BILINEAR, :tintColor => _ink});
    }

    // Date locale "JJ/MM" sous la fusée ; "?" tant que la date n'est pas confirmée (statut 1)
    private function drawLaunch(dc as Graphics.Dc) as Void {
        var launch = Application.Storage.getValue("launch") as Array?;
        dc.setColor(_ink, Graphics.COLOR_TRANSPARENT);
        if (launch == null) {
            var error = Application.Storage.getValue("launchError");
            dc.drawText(342, 368, _text, error == null ? "--/--" : "err " + error, CENTER);
            return;
        }
        var net = launch[0] as String;  // "2026-12-20T21:00:00Z"
        var moment = Time.Gregorian.moment({
            :year => net.substring(0, 4).toNumber(), :month => net.substring(5, 7).toNumber(), :day => net.substring(8, 10).toNumber(),
            :hour => net.substring(11, 13).toNumber(), :minute => net.substring(14, 16).toNumber()
        });
        // une date passée depuis plus d'un jour n'est plus "le prochain vol"
        if (moment.value() < Time.now().value() - 86400) { return; }
        // compte à rebours au-dessus de la fusée (haut de l'image : y = 153), dès J-7
        var days = Math.floor((moment.value() - Time.today().value()) / 86400.0).toNumber();
        if (days >= 0 && days <= 7) {
            dc.drawText(358, 130, _text, "J-" + days, CENTER);
        }
        // le jour J, l'heure prévue (heure de Paris) remplace la date
        var date = Time.Gregorian.utcInfo(new Time.Moment(moment.value() + parisOffset(moment) * 3600), Time.FORMAT_SHORT);
        var label = days == 0 ? date.hour.format("%02d") + ":" + date.min.format("%02d") : date.day.format("%02d") + "/" + date.month.format("%02d");
        dc.drawText(358, 368, _text, label + (launch[1] == 1 ? "" : "?"), CENTER);
    }

    // Décalage de Paris par rapport à UTC en heures : 2 en été (du dernier dimanche de mars au dernier dimanche d'octobre, 01:00 UTC), sinon 1
    private function parisOffset(moment) as Number {
        var year = Time.Gregorian.utcInfo(moment, Time.FORMAT_SHORT).year;
        var march = lastSunday(year, 3);
        var october = lastSunday(year, 10);
        var start = Time.Gregorian.moment({:year => year, :month => 3, :day => march, :hour => 1}).value();
        var end = Time.Gregorian.moment({:year => year, :month => 10, :day => october, :hour => 1}).value();
        return moment.value() >= start && moment.value() < end ? 2 : 1;
    }

    // Jour du mois du dernier dimanche (mars et octobre ont 31 jours)
    private function lastSunday(year, month) as Number {
        var weekday = Time.Gregorian.utcInfo(Time.Gregorian.moment({:year => year, :month => month, :day => 31}), Time.FORMAT_SHORT).day_of_week;
        return 31 - (weekday - 1);  // 1 = dimanche
    }

    private function swatch(i) {
        var a = i * 2 * Math.PI / PALETTE.size();
        return [227 + Math.sin(a) * 188, 227 - Math.cos(a) * 188];
    }

    private function drawPalette(dc as Graphics.Dc, min) as Void {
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
        dc.drawText(227, 118, _text, _full ? "Veille: cadran" : "Veille: heure", CENTER);
        drawSprite(dc, 227, 242, min);
        dc.drawText(227, 362, _text, _mode < 0 ? "Toutes" : NAMES[_mode], CENTER);
    }

    // Appui long sur la ligne de la lune : nuages heure par heure, jusqu'à un nouvel appui ou 20 s.
    // Appui long sur le Starship : décollage. Sur l'heure : ouvre l'anneau. Au centre : image suivante. Sur une couleur : la valide.
    function press(x, y) as Void {
        if (_flight != null || _asleep) { return; }
        var now = Time.now().value();
        if (now < _paletteUntil) {
            // texte du haut : choix de l'affichage en veille
            if (y > 95 && y < 140 && x > 127 && x < 327) {
                _full = !_full;
                Application.Storage.setValue("full", _full);
                _paletteUntil = now + 20;
                WatchUi.requestUpdate();
                return;
            }
            var cx = x - 227;
            var cy = y - 227;
            if (cx * cx + cy * cy <= 100 * 100) {
                _mode = _mode + 1 < _sprites.size() ? _mode + 1 : -1;
                Application.Storage.setValue("image", _mode);
                _paletteUntil = now + 20;
                WatchUi.requestUpdate();
                return;
            }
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
        } else if (now < _nightUntil) {
            _nightUntil = 0;
        } else if (y < 75) {
            _nightUntil = now + 20;
        } else if (x > 280 && y > 140 && y < 360 && spriteIndex(System.getClockTime().min) == 1) {
            fly(0);
        } else if (y > 140 && y < 250 && x <= 280) {
            _paletteUntil = now + 20;
        }
        WatchUi.requestUpdate();
    }

    // Toujours sur 24 h, quel que soit le réglage de la montre
    private function formatTime(hour, min) as String {
        return hour.format("%02d") + ":" + min.format("%02d");
    }

    // "HH:MM" en Open Sans Light (images d0 à d9, d10 = deux-points), centré sur (cx, cy)
    private function thinTime(dc as Graphics.Dc, cx, cy, time) as Void {
        var chars = time.toCharArray();
        var glyphs = [];
        var width = 0;
        for (var i = 0; i < chars.size(); i++) {
            var glyph = _digits[chars[i] == ':' ? 10 : chars[i].toNumber() - 48];
            glyphs.add(glyph);
            width += glyph.getWidth();
        }
        var x = cx - width / 2;
        for (var i = 0; i < glyphs.size(); i++) {
            dc.drawBitmap2(x, cy - glyphs[i].getHeight() / 2, glyphs[i], {:tintColor => _ink});
            x += glyphs[i].getWidth();
        }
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

        // icône (52 px de large) puis températures, l'ensemble centré
        var text = degrees(low) + " / " + degrees(high);
        var left = 227 - (68 + dc.getTextWidthInPixels(text, _text)) / 2;
        weatherIcon(dc, left + 25, 104, condition);
        dc.setColor(_ink, Graphics.COLOR_TRANSPARENT);
        dc.drawText(left + 68, 103, _text, text, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.fillRectangle(62, 103, 50, 4);
        dc.fillRectangle(342, 103, 50, 4);
    }

    // Prévision la plus proche, à 30 min près : une heure après le coucher tant qu'il fait jour,
    // puis dans une heure, du coucher jusqu'au lever
    private function readClouds(now) {
        var target = isNight(now) ? now + 3600 : _night;
        var hours = Weather.getHourlyForecast();
        var best = null;
        var gap = 1801;
        for (var i = 0; hours != null && i < hours.size(); i++) {
            var hour = hours[i];
            // cloudCover : absent avant l'API 5.1
            if (hour.forecastTime == null || !(hour has :cloudCover) || hour.cloudCover == null) { continue; }
            var distance = (hour.forecastTime.value() - target).abs();
            if (distance < gap) {
                gap = distance;
                best = hour.cloudCover;
            }
        }
        return best;
    }
    private function isNight(now) {
        return now >= _night - 3600 || (_sunrise != null && now < _sunrise);
    }

    // Heures restantes de la nuit en cours, ou toute la nuit prochaine : [[heure, %], ...]
    private function nightHours(now) {
        var list = [];
        var hours = Weather.getHourlyForecast();
        if (_night == null || hours == null) { return list; }
        var start = isNight(now) ? now : _night - 3600;
        var end = _sunrise == null ? start + 16 * 3600 : (now < _sunrise ? _sunrise : _sunrise + 86400);
        for (var i = 0; i < hours.size(); i++) {
            var hour = hours[i];
            if (hour.forecastTime == null || !(hour has :cloudCover) || hour.cloudCover == null) { continue; }
            var time = hour.forecastTime.value();
            if (time > start - 1800 && time <= end) {
                list.add([Time.Gregorian.info(hour.forecastTime, Time.FORMAT_SHORT).hour, hour.cloudCover]);
            }
        }
        return list;
    }

    // Cadran de 24 h, minuit en haut : un segment par heure de nuit, d'autant plus lumineux que le ciel est couvert
    private function drawNightHours(dc as Graphics.Dc) as Void {
        var list = nightHours(Time.now().value());
        dc.setColor(_ink, Graphics.COLOR_TRANSPARENT);
        for (var h = 0; h < 24; h++) {
            var dot = dial(h, 157);
            dc.fillCircle(dot[0], dot[1], 2);
        }
        for (var i = 0; i < list.size(); i++) {
            var hour = list[i][0];
            var cover = list[i][1];
            dc.setColor(shade(0.16 + 0.84 * cover / 100), Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon([dial(hour - 0.46, 184), dial(hour, 185), dial(hour + 0.46, 184),
                            dial(hour + 0.45, 130), dial(hour, 131), dial(hour - 0.45, 130)]);
            var middle = dial(hour, 158);
            dc.setColor(cover < 50 ? Graphics.COLOR_WHITE : Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
            dc.drawText(middle[0], middle[1], _small, cover.format("%d"), CENTER);
            var label = dial(hour, 205);
            dc.setColor(_ink, Graphics.COLOR_TRANSPARENT);
            dc.drawText(label[0], label[1], _small, hour.format("%d"), CENTER);
        }
        moonIcon(dc, 227, 172);
        dc.setColor(_ink, Graphics.COLOR_TRANSPARENT);
        dc.drawText(227, 227, _text, list.size() == 0 ? "Pas de prévision" : "Nuages %", CENTER);
        if (_sunrise != null) {
            var info = Time.Gregorian.info(new Time.Moment(_sunrise), Time.FORMAT_SHORT);
            dc.drawText(227, 266, _small, _sunset + " - " + formatTime(info.hour, info.min), CENTER);
        }
    }

    // Point du cadran de 24 h, à la distance r du centre
    private function dial(hour, r) {
        var a = hour * Math.PI / 12;
        return [227 + Math.sin(a) * r, 227 - Math.cos(a) * r];
    }

    // Couleur d'accent assombrie : 0 = noir, 1 = pleine
    private function shade(f) {
        return ((((_ink >> 16) & 0xFF) * f).toNumber() << 16) | ((((_ink >> 8) & 0xFF) * f).toNumber() << 8) | ((_ink & 0xFF) * f).toNumber();
    }

    // Tout en haut : phase de la lune, puis nuages de la nuit, l'ensemble centré
    private function drawNight(dc as Graphics.Dc) as Void {
        var text = _clouds == null ? "--%" : _clouds.format("%d") + "%";
        var left = 227 - (119 + dc.getTextWidthInPixels(text, _text)) / 2;
        moonIcon(dc, left + 23, 46);
        skyIcon(dc, left + 82, 47);
        dc.drawText(left + 119, 47, _text, text, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Ciel de nuit : étoiles si dégagé, étoiles et nuage si partagé, nuage seul si couvert
    private function skyIcon(dc as Graphics.Dc, x, y) as Void {
        dc.setColor(_ink, Graphics.COLOR_TRANSPARENT);
        if (_clouds != null && _clouds <= 20) {
            star(dc, x - 7, y + 2, 15);
            star(dc, x + 14, y - 10, 9);
            star(dc, x + 14, y + 11, 7);
            return;
        }
        cloudIcon(dc, x - 2, y + 5);
        if (_clouds != null && _clouds < 80) {
            star(dc, x + 24, y - 15, 10);
            star(dc, x - 21, y - 14, 7);
        }
    }

    // Étoile à quatre branches
    private function star(dc as Graphics.Dc, x, y, r) as Void {
        var d = r * 0.25;
        dc.fillPolygon([[x, y - r], [x + d, y - d], [x + r, y], [x + d, y + d], [x, y + r], [x - d, y + d], [x - r, y], [x - d, y - d]]);
    }

    // Fraction du cycle lunaire : 0 = nouvelle lune, 0.5 = pleine lune.
    // shortcut: cycle moyen (écart possible d'environ 15 h), des éphémérides si plus de précision voulue
    private function moonPhase() {
        var cycles = (Time.now().value() - 947182440) / 86400.0 / 29.530588853;
        return cycles - Math.floor(cycles);
    }

    // Lune teintée, puis ombre de la phase ligne par ligne (vue de l'hémisphère nord) ;
    // trois passes décalées adoucissent la limite et laissent deviner la partie sombre
    private function moonIcon(dc as Graphics.Dc, x, y) as Void {
        var phase = moonPhase();
        var edge = Math.cos(phase * 2 * Math.PI);
        dc.drawBitmap2(x - 23, y - 23, _moon, {:tintColor => _ink});
        dc.setPenWidth(1);
        dc.setAntiAlias(false);
        dc.setStroke(Graphics.createColor(125, 0, 0, 0));
        for (var dy = -23; dy < 23; dy++) {
            var half = Math.sqrt(23 * 23 - (dy + 0.5) * (dy + 0.5));
            for (var i = -1; i <= 1; i++) {
                var from = phase < 0.5 ? -half : -half * edge + i * 2;
                var to = phase < 0.5 ? half * edge + i * 2 : half;
                if (to > half) { to = half; }
                if (from < -half) { from = -half; }
                if (to - from >= 1) {
                    dc.drawLine(x + from, y + dy, x + to, y + dy);
                }
            }
        }
        dc.setAntiAlias(true);
    }

    private function degrees(celsius) as String {
        if (celsius == null) { return "--°"; }
        return celsius.format("%d") + "°";
    }

    // Chaque dessin est centré en hauteur sur y
    private function weatherIcon(dc as Graphics.Dc, x, y, c) as Void {
        dc.setColor(_ink, Graphics.COLOR_TRANSPARENT);
        if (c == null || c == Weather.CONDITION_CLEAR || c == Weather.CONDITION_MOSTLY_CLEAR || c == Weather.CONDITION_FAIR) {
            sunIcon(dc, x, y, 13);
            return;
        }
        if (c == Weather.CONDITION_PARTLY_CLOUDY || c == Weather.CONDITION_PARTLY_CLEAR) {
            sunIcon(dc, x + 12, y - 4, 9);
            cloudIcon(dc, x - 6, y + 10);
            return;
        }
        if (c == Weather.CONDITION_FOG || c == Weather.CONDITION_HAZY || c == Weather.CONDITION_HAZE || c == Weather.CONDITION_MIST
                || c == Weather.CONDITION_SMOKE || c == Weather.CONDITION_DUST) {
            for (var i = 0; i < 4; i++) {
                dc.fillRectangle(x - 26 + (i % 2) * 8, y - 17 + i * 10, 44, 4);
            }
            return;
        }
        dc.setPenWidth(4);
        if (c == Weather.CONDITION_THUNDERSTORMS || c == Weather.CONDITION_SCATTERED_THUNDERSTORMS || c == Weather.CONDITION_CHANCE_OF_THUNDERSTORMS) {
            y -= 4;
            cloudIcon(dc, x, y - 6);
            dc.fillPolygon([[x + 2, y + 8], [x - 10, y + 24], [x - 1, y + 23], [x - 6, y + 36], [x + 10, y + 18], [x + 1, y + 19]]);
        } else if (c == Weather.CONDITION_SNOW || c == Weather.CONDITION_LIGHT_SNOW || c == Weather.CONDITION_HEAVY_SNOW
                || c == Weather.CONDITION_FLURRIES || c == Weather.CONDITION_CHANCE_OF_SNOW || c == Weather.CONDITION_ICE_SNOW
                || c == Weather.CONDITION_WINTRY_MIX || c == Weather.CONDITION_RAIN_SNOW || c == Weather.CONDITION_LIGHT_RAIN_SNOW) {
            y -= 1;
            cloudIcon(dc, x, y - 6);
            for (var i = -1; i <= 1; i++) {
                dc.fillCircle(x + i * 14, y + 18 + (i == 0 ? 8 : 0), 4);
            }
        } else if (c == Weather.CONDITION_RAIN || c == Weather.CONDITION_LIGHT_RAIN || c == Weather.CONDITION_HEAVY_RAIN
                || c == Weather.CONDITION_SHOWERS || c == Weather.CONDITION_LIGHT_SHOWERS || c == Weather.CONDITION_HEAVY_SHOWERS
                || c == Weather.CONDITION_SCATTERED_SHOWERS || c == Weather.CONDITION_CHANCE_OF_SHOWERS
                || c == Weather.CONDITION_DRIZZLE || c == Weather.CONDITION_CLOUDY_CHANCE_OF_RAIN) {
            cloudIcon(dc, x, y - 6);
            for (var i = -1; i <= 1; i++) {
                dc.drawLine(x + i * 14 + 3, y + 14, x + i * 14 - 3, y + 28);
            }
        } else {  // toute autre condition : nuage seul
            cloudIcon(dc, x, y + 5);
        }
    }

    private function cloudIcon(dc as Graphics.Dc, x, y) as Void {
        dc.fillCircle(x - 13, y, 11);
        dc.fillCircle(x + 3, y - 7, 15);
        dc.fillCircle(x + 17, y + 1, 10);
        dc.fillRectangle(x - 13, y, 30, 12);
    }

    // Position de la météo, sinon de la dernière activité GPS, sinon la dernière mémorisée
    private function position() {
        var weather = Weather.getCurrentConditions();
        var position = weather == null ? null : weather.observationLocationPosition;
        if (position == null) {
            var activity = Activity.getActivityInfo();
            position = activity == null ? null : activity.currentLocation;
        }
        if (position != null) {
            Application.Storage.setValue("position", position.toDegrees());
            return position;
        }
        var saved = Application.Storage.getValue("position") as Array?;
        return saved == null ? null : new Position.Location({:latitude => saved[0], :longitude => saved[1], :format => :degrees});
    }

    private function sunset() as String {
        var position = position();
        if (position == null) {
            return "--:--";
        }
        var moment = Weather.getSunset(position, Time.now());
        if (moment == null) {
            return "--:--";
        }
        _night = moment.value() + 3600;
        if (_night < Time.today().value()) { _night += 86400; }  // juste après minuit, le coucher renvoyé peut être celui de la veille
        var sunrise = Weather.getSunrise(position, Time.now());
        _sunrise = sunrise == null ? null : sunrise.value();
        if (_sunrise != null && _sunrise < Time.today().value()) { _sunrise += 86400; }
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
