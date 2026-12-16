import Toybox.Activity;
import Toybox.ActivityMonitor;
import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

class CadranApp extends Application.AppBase {
    function initialize() {
        AppBase.initialize();
    }

    function getInitialView() {
        return [new CadranView()];
    }
}

class CadranView extends WatchUi.WatchFace {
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
        var w = dc.getWidth();
        var h = dc.getHeight();
        var center = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        var settings = System.getDeviceSettings();
        var clock = System.getClockTime();

        var hour = clock.hour;
        if (!settings.is24Hour) {
            hour = hour % 12;
            if (hour == 0) { hour = 12; }
        }
        var time = hour.format("%02d") + ":" + clock.min.format("%02d");

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        // Mode "toujours allumé" AMOLED : heure seule, grise, déplacée chaque minute contre le marquage
        if (_asleep && settings.requiresBurnInProtection) {
            var shift = (clock.min % 5 - 2) * 8;
            dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w / 2 + shift, h / 2 + shift, Graphics.FONT_NUMBER_MEDIUM, time, center);
            return;
        }

        var date = Time.Gregorian.info(Time.now(), Time.FORMAT_MEDIUM);
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, h * 0.22, Graphics.FONT_SMALL, date.day_of_week + " " + date.day + " " + date.month, center);

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, h / 2, Graphics.FONT_NUMBER_THAI_HOT, time, center);

        var steps = ActivityMonitor.getInfo().steps;
        var activity = Activity.getActivityInfo();
        var heartRate = activity == null ? null : activity.currentHeartRate;

        dc.setColor(Graphics.COLOR_BLUE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w * 0.3, h * 0.74, Graphics.FONT_TINY, (steps == null ? "--" : steps.toString()) + " pas", center);
        dc.setColor(Graphics.COLOR_RED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w * 0.7, h * 0.74, Graphics.FONT_TINY, (heartRate == null ? "--" : heartRate.toString()) + " bpm", center);
        dc.setColor(Graphics.COLOR_GREEN, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, h * 0.87, Graphics.FONT_TINY, System.getSystemStats().battery.format("%d") + " %", center);
    }
}
