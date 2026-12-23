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
// le serpent et les chiffres sont générés par serpent.py
class Face extends WatchUi.WatchFace {
    private const LEFT = Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER;
    private const RIGHT = Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER;
    private const CENTER = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;

    private const DAYS = ["DIM", "LUN", "MAR", "MER", "JEU", "VEN", "SAM"];
    private const MONTHS = ["JAN", "FÉV", "MARS", "AVR", "MAI", "JUIN", "JUIL", "AOÛT", "SEP", "OCT", "NOV", "DÉC"];

    private var snake;
    private var digits;

    function initialize() {
        WatchFace.initialize();
        snake = WatchUi.loadResource(Rez.Drawables.Snake);
        digits = WatchUi.loadResource(Rez.Fonts.Digits);
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.drawBitmap(0, 0, snake);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);

        // toujours sur 24 h, quel que soit le réglage de la montre
        var clock = System.getClockTime();
        dc.drawText(107, 89, digits, clock.hour.format("%02d") + ":" + clock.min.format("%02d"), Graphics.TEXT_JUSTIFY_CENTER);
        dc.setColor(Graphics.COLOR_RED, Graphics.COLOR_TRANSPARENT);  // le blanc est réservé à l'heure

        // day_of_week numérique : 1 = dimanche
        var date = Time.Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        dc.drawText(181, 78, Graphics.FONT_XTINY, DAYS[date.day_of_week - 1] + " " + date.day + " " + MONTHS[date.month - 1], RIGHT);

        dc.drawText(141, 40, Graphics.FONT_XTINY, System.getSystemStats().battery.format("%d") + "%", CENTER);

        var heartRate = readHeartRate();
        dc.drawText(104, 148, Graphics.FONT_XTINY, heartRate == null ? "--" : heartRate.toString(), LEFT);
        var steps = ActivityMonitor.getInfo().steps;
        dc.drawText(104, 163, Graphics.FONT_XTINY, (steps == null ? "--" : steps.toString()) + " pas", CENTER);

        dc.fillCircle(91, 147, 3);
        dc.fillCircle(97, 147, 3);
        dc.fillPolygon([[88, 148], [100, 148], [94, 155]]);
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
