import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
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

// Positions en pixels pour l'écran rond 208 x 208, 8 couleurs, de la Forerunner 55 ;
// le fond et les chiffres sont générés par images.py
class Face extends WatchUi.WatchFace {
    private const CENTER = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;

    private const DAYS = ["DIM", "LUN", "MAR", "MER", "JEU", "VEN", "SAM"];
    private const MONTHS = ["JAN", "FÉV", "MARS", "AVR", "MAI", "JUIN", "JUIL", "AOÛT", "SEP", "OCT", "NOV", "DÉC"];

    private var background;
    private var outline;
    private var digits;

    function initialize() {
        WatchFace.initialize();
        background = WatchUi.loadResource(Rez.Drawables.Background);
        outline = WatchUi.loadResource(Rez.Fonts.Outline);
        digits = WatchUi.loadResource(Rez.Fonts.Digits);
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var clock = System.getClockTime();
        var date = Time.Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var battery = System.getSystemStats().battery;
        var info = ActivityMonitor.getInfo();
        var steps = info.steps;
        var goal = info.stepGoal;
        var distance = info.distance;  // en centimètres
        var heartRate = readHeartRate();

        dc.drawBitmap(0, 0, background);

        // toujours sur 24 h, quel que soit le réglage de la montre
        var time = clock.hour.format("%02d") + ":" + clock.min.format("%02d");
        dc.setColor(Graphics.COLOR_RED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(107, 80, outline, time, Graphics.TEXT_JUSTIFY_CENTER);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(107, 80, digits, time, Graphics.TEXT_JUSTIFY_CENTER);
        // day_of_week numérique : 1 = dimanche
        dc.drawText(114, 133, Graphics.FONT_XTINY, DAYS[date.day_of_week - 1] + " " + date.day + " " + MONTHS[date.month - 1], CENTER);
        dc.setColor(Graphics.COLOR_RED, Graphics.COLOR_TRANSPARENT);

        dc.drawText(105, 17, Graphics.FONT_XTINY, battery.format("%d") + "%", CENTER);

        footprint(dc, 104, 55);
        footprint(dc, 113, 59);
        dc.drawText(122, 61, Graphics.FONT_SMALL, steps == null ? "--" : steps.toString(), Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.fillCircle(183, 95, 3);
        dc.fillCircle(189, 95, 3);
        dc.fillPolygon([[180, 96], [192, 96], [186, 103]]);
        dc.drawText(186, 112, Graphics.FONT_XTINY, heartRate == null ? "--" : heartRate.toString(), CENTER);

        dc.setPenWidth(1);
        dc.drawText(88, 154, Graphics.FONT_XTINY, distance == null ? "--" : (distance / 100000.0).format("%.1f") + " km", CENTER);
        if (System.getDeviceSettings().phoneConnected) {
            dc.drawLine(106, 176, 106, 192);
            dc.drawLine(106, 176, 110, 180);
            dc.drawLine(110, 180, 102, 188);
            dc.drawLine(102, 180, 110, 188);
            dc.drawLine(110, 188, 106, 192);
        }

        // jauges du bord : pas du jour à droite (12 h vers 4 h), batterie à gauche (de bas en haut)
        if (steps != null && goal != null && goal > 0) {
            gauge(dc, 90, -120, steps.toFloat() / goal);
        }
        gauge(dc, 210, -60, battery / 100);
    }

    // Arc fin sur toute la course, épais sur la partie atteinte
    private function gauge(dc as Graphics.Dc, start, sweep, part) as Void {
        dc.setPenWidth(1);
        dc.drawArc(104, 104, 102, Graphics.ARC_CLOCKWISE, start, start + sweep);
        var filled = (sweep * (part > 1 ? 1 : part)).toNumber();
        if (filled != 0) {  // un arc de 0° ferait un tour complet
            dc.setPenWidth(4);
            dc.drawArc(104, 104, 101, Graphics.ARC_CLOCKWISE, start, start + filled);
        }
    }

    private function footprint(dc as Graphics.Dc, x, y) as Void {
        dc.fillEllipse(x, y, 3, 4);
        dc.fillCircle(x, y + 8, 2);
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
}
