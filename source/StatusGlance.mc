import Toybox.Graphics;
import Toybox.System;
import Toybox.WatchUi;

(:glance)
class StatusGlance extends WatchUi.GlanceView {
    function initialize() {
        GlanceView.initialize();
    }

    function onUpdate(dc as Dc) as Void {
        var reading = StatusSource.cached();
        var device = System.getDeviceSettings();
        var mono = device.screenWidth < 200;
        var round = device.screenShape == System.SCREEN_SHAPE_ROUND;
        var font = Graphics.FONT_XTINY;
        var height = dc.getFontHeight(font);
        var y = (dc.getHeight() - height * 3) / 2;
        var title = ServerLabel.name(mono ? "Server" : "Server Status");
        var titleWidth = dc.getWidth() * (round || mono ? 55 : 80) / 100;
        var x = mono ? 3 : dc.getWidth() * (round ? 40 : 50) / 100;
        if (round && dc.getTextWidthInPixels(title, font) > titleWidth) {
            title = ServerLabel.name("Server");
        }
        var prompt = ServerLabel.fit(dc, font, "Open to refresh", titleWidth);
        var alignment = mono ? Graphics.TEXT_JUSTIFY_LEFT : Graphics.TEXT_JUSTIFY_CENTER;

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        if (reading == null) {
            dc.drawText(x, y, font, ServerLabel.fit(dc, font, title, titleWidth), alignment);
            if (mono) {
                dc.drawText(x, y + height, font, "Open to", alignment);
                dc.drawText(x, y + height * 2, font, "refresh", alignment);
            } else {
                dc.drawText(x, y + height, font, prompt, alignment);
            }
            return;
        }
        var cpu = "CPU " + reading["cpu"].format("%d") + "%";
        var ram = "RAM " + reading["ram"].format("%d") + "%";
        var age = StatusReading.age(reading);
        if (mono) {
            if (age.equals("Check clock")) {
                age = "!";
            }
            var nextUnit = age.find(" ");
            if (nextUnit != null) {
                age = age.substring(0, nextUnit);
            }
            var ageSuffix = " · " + age;
            var fitted = ServerLabel.fit(dc, font, title, titleWidth - dc.getTextWidthInPixels(ageSuffix, font));
            dc.drawText(3, y, font, fitted + ageSuffix, Graphics.TEXT_JUSTIFY_LEFT);
            dc.drawText(3, y + height, font, cpu, Graphics.TEXT_JUSTIFY_LEFT);
            dc.drawText(3, y + height * 2, font, ram, Graphics.TEXT_JUSTIFY_LEFT);
        } else {
            var metrics = cpu + "   " + ram;
            if (dc.getTextWidthInPixels(metrics, font) > titleWidth) {
                dc.drawText(x, y, font, ServerLabel.fit(dc, font, title, titleWidth), alignment);
                dc.drawText(x, y + height, font, cpu, alignment);
                dc.drawText(x, y + height * 2, font, ram, alignment);
                return;
            }
            dc.drawText(x, y, font, ServerLabel.fit(dc, font, title, titleWidth), alignment);
            dc.drawText(x, y + height, font, metrics, alignment);
            dc.setColor(0xAAAAAA, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, y + height * 2, font, ServerLabel.fit(dc, font, "Age " + age, titleWidth), alignment);
        }
    }
}
