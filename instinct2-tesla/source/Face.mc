import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Position;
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

// Positions en pixels pour l'écran 176 x 176 noir et blanc de l'Instinct 2 ;
// le rond en haut à droite est centré sur (144, 32), rayon 31
class Face extends WatchUi.WatchFace {
    private const LEFT = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
    private const RIGHT = Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER;
    private const CENTER = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;

    private const DAYS = ["Dim", "Lun", "Mar", "Mer", "Jeu", "Ven", "Sam"];

    function initialize() {
        WatchFace.initialize();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        var clock = System.getClockTime();
        var weather = Weather.getCurrentConditions();

        heartIcon(dc, 39, 15);
        var heartRate = readHeartRate();
        dc.drawText(49, 14, Graphics.FONT_SMALL, heartRate == null ? "--" : heartRate.toString(), LEFT);

        var battery = System.getSystemStats().battery;
        dc.setPenWidth(1);
        dc.drawRectangle(14, 28, 46, 10);
        dc.fillRectangle(14, 28, (46 * battery / 100).toNumber(), 10);
        dc.drawText(100, 32, Graphics.FONT_XTINY, battery.format("%d") + "%", RIGHT);

        // "TESLA" à la place de la carte du monde
        dc.drawLine(8, 43, 108, 43);
        dc.drawLine(8, 67, 108, 67);
        teslaText(dc, 8, 47);
        teslaLogo(dc, 144, 33);

        // toujours sur 24 h, quel que soit le réglage de la montre ; chiffres dessinés pour occuper la largeur, secondes à droite
        bigDigit(dc, 3, clock.hour / 10);
        bigDigit(dc, 38, clock.hour % 10);
        dc.fillRectangle(74, 81, 8, 8);
        dc.fillRectangle(74, 97, 8, 8);
        bigDigit(dc, 86, clock.min / 10);
        bigDigit(dc, 121, clock.min % 10);

        var count = System.getDeviceSettings().notificationCount;
        if (count > 0) {
            dc.fillRoundedRectangle(81, 5, 19, 15, 4);  // entre un pouls à 3 chiffres et le rond
            dc.fillPolygon([[84, 19], [84, 24], [89, 19]]);
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
            dc.drawText(91, 11, Graphics.FONT_XTINY, count > 9 ? "9+" : count.toString(), CENTER);
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        }
        var date = Time.Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        // day_of_week numérique : 1 = dimanche ; année affichée en janvier seulement
        dc.drawText(6, 123, Graphics.FONT_XTINY, DAYS[date.day_of_week - 1] + " " + date.day.format("%02d") + "/" + date.month.format("%02d") + (date.month == 1 ? "/" + (date.year % 100).format("%02d") : ""), LEFT);
        var steps = ActivityMonitor.getInfo().steps;
        dc.drawText(170, 123, Graphics.FONT_XTINY, steps == null ? "--" : steps.toString(), RIGHT);

        drawSun(dc, weather);
        drawSeconds(dc);
    }

    // En veille la montre n'appelle que ceci, une fois par seconde
    function onPartialUpdate(dc as Graphics.Dc) as Void {
        drawSeconds(dc);
    }

    // Secondes en bas à droite de l'heure ; seule cette zone est redessinée, pour ménager la batterie
    private function drawSeconds(dc as Graphics.Dc) as Void {
        dc.setClip(155, 98, 20, 17);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        dc.drawText(165, 106, Graphics.FONT_XTINY, System.getClockTime().sec.format("%02d"), CENTER);
        dc.clearClip();
    }

    // Arc du jour : l'icône météo avance du lever (à gauche) au coucher (à droite) ; heures dans le bandeau du bas
    private function drawSun(dc as Graphics.Dc, weather) as Void {
        var now = Time.now();
        var position = position(weather);
        var rise = null;
        var set = null;
        if (position != null && Weather has :getSunrise) {  // absent avant l'API 3.3
            rise = Weather.getSunrise(position, now);
            set = Weather.getSunset(position, now);
        }
        var part = 0.5;
        if (rise != null && set != null && set.value() > rise.value()) {
            part = (now.value() - rise.value()).toFloat() / (set.value() - rise.value());
            part = part < 0 ? 0.0 : (part > 1 ? 1.0 : part);
        }
        // arc d'un cercle de rayon 200 centré sous l'écran, de x = 30 à x = 146
        dc.setPenWidth(1);
        dc.drawArc(88, 341, 200, Graphics.ARC_CLOCKWISE, 107, 73);
        var x = 30 + 116 * part;
        var y = 341 - Math.sqrt(200 * 200 - (x - 88) * (x - 88));
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, y, 10);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        weatherIcon(dc, x, y, weather == null ? null : weather.condition);
        // température à côté de l'icône, du côté où il reste de la place ; fond noir pour couper l'arc
        var temperature = weather == null ? null : weather.temperature;
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.drawText(part < 0.5 ? x + 13 : x - 13, y, Graphics.FONT_XTINY, temperature == null ? "--°" : temperature.format("%d") + "°C", part < 0.5 ? LEFT : RIGHT);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);

        // fond blanc jusqu'au bas de l'écran, dessus bombé : haut d'un grand disque centré sous l'écran
        dc.fillCircle(88, 454, 300);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(88, 154, 88, 176);
        dc.drawText(60, 166, Graphics.FONT_XTINY, hour(rise), CENTER);
        dc.drawText(116, 166, Graphics.FONT_XTINY, hour(set), CENTER);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
    }

    private function hour(moment) as String {
        if (moment == null) { return "--:--"; }
        var info = Time.Gregorian.info(moment, Time.FORMAT_SHORT);
        return formatTime(info.hour, info.min);
    }

    private function formatTime(hour, min) as String {
        return hour.format("%02d") + ":" + min.format("%02d");
    }

    // Position de la météo, sinon de la dernière activité GPS, sinon la dernière mémorisée
    private function position(weather) {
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

    // Chiffre à sept segments de 32 x 42 px, haut en y = 72 ; un bit par segment : haut, haut droit, bas droit, bas, bas gauche, haut gauche, milieu
    private function bigDigit(dc as Graphics.Dc, x, digit) as Void {
        var mask = [63, 6, 91, 79, 102, 109, 125, 7, 127, 111][digit];
        if (mask & 1) { dc.fillRectangle(x, 72, 32, 8); }
        if (mask & 2) { dc.fillRectangle(x + 24, 72, 8, 21); }
        if (mask & 4) { dc.fillRectangle(x + 24, 93, 8, 21); }
        if (mask & 8) { dc.fillRectangle(x, 106, 32, 8); }
        if (mask & 16) { dc.fillRectangle(x, 93, 8, 21); }
        if (mask & 32) { dc.fillRectangle(x, 72, 8, 21); }
        if (mask & 64) { dc.fillRectangle(x, 89, 32, 8); }
    }

    // Lettrage du logo, 92 x 17 px : E en trois barres, A à barre détachée ; rectangles [x, y, largeur, hauteur]
    private function teslaText(dc as Graphics.Dc, x, y) as Void {
        var bars = [[0, 0, 16, 3], [6, 3, 4, 14],
                    [19, 0, 16, 3], [19, 7, 16, 3], [19, 14, 16, 3],
                    [38, 0, 16, 3], [38, 3, 3, 4], [38, 7, 16, 3], [51, 10, 3, 4], [38, 14, 16, 3],
                    [57, 0, 3, 14], [57, 14, 16, 3],
                    [76, 0, 16, 3], [76, 7, 16, 3], [76, 10, 3, 7], [89, 10, 3, 7]];
        for (var i = 0; i < bars.size(); i++) {
            dc.fillRectangle(x + bars[i][0], y + bars[i][1], bars[i][2], bars[i][3]);
        }
    }

    // Arc du haut puis le T, dans un carré de 44 px centré sur (x, y)
    private function teslaLogo(dc as Graphics.Dc, x, y) as Void {
        dc.setPenWidth(3);
        dc.drawArc(x, y + 16, 38, Graphics.ARC_CLOCKWISE, 125, 55);
        dc.fillPolygon([[x - 22, y - 11], [x - 11, y - 16], [x - 4, y - 17], [x, y - 13], [x + 4, y - 17], [x + 11, y - 16],
                        [x + 22, y - 11], [x + 13, y - 10], [x + 6, y - 9], [x, y + 22], [x - 6, y - 9], [x - 13, y - 10]]);
    }

    private function heartIcon(dc as Graphics.Dc, x, y) as Void {
        dc.fillCircle(x - 4, y - 3, 4);
        dc.fillCircle(x + 4, y - 3, 4);
        dc.fillPolygon([[x - 8, y - 1], [x + 8, y - 1], [x, y + 8]]);
    }

    // Soleil, nuage ou nuage de pluie : l'écran est trop petit pour plus de nuances
    private function weatherIcon(dc as Graphics.Dc, x, y, c) as Void {
        if (c == null || c == Weather.CONDITION_CLEAR || c == Weather.CONDITION_MOSTLY_CLEAR || c == Weather.CONDITION_FAIR
                || c == Weather.CONDITION_PARTLY_CLOUDY || c == Weather.CONDITION_PARTLY_CLEAR) {
            dc.fillCircle(x, y, 4);
            for (var i = 0; i < 8; i++) {
                var a = i * Math.PI / 4;
                dc.drawLine(x + Math.cos(a) * 6, y + Math.sin(a) * 6, x + Math.cos(a) * 9, y + Math.sin(a) * 9);
            }
            return;
        }
        dc.fillCircle(x - 5, y, 4);
        dc.fillCircle(x + 1, y - 3, 6);
        dc.fillCircle(x + 6, y + 1, 3);
        dc.fillRectangle(x - 5, y, 11, 5);
        if (c == Weather.CONDITION_RAIN || c == Weather.CONDITION_LIGHT_RAIN || c == Weather.CONDITION_HEAVY_RAIN
                || c == Weather.CONDITION_SHOWERS || c == Weather.CONDITION_LIGHT_SHOWERS || c == Weather.CONDITION_HEAVY_SHOWERS
                || c == Weather.CONDITION_SCATTERED_SHOWERS || c == Weather.CONDITION_CHANCE_OF_SHOWERS
                || c == Weather.CONDITION_DRIZZLE || c == Weather.CONDITION_CLOUDY_CHANCE_OF_RAIN
                || c == Weather.CONDITION_THUNDERSTORMS || c == Weather.CONDITION_SCATTERED_THUNDERSTORMS) {
            for (var i = -1; i <= 1; i++) {
                dc.drawLine(x + i * 5 + 1, y + 6, x + i * 5 - 1, y + 10);
            }
        }
    }
}
