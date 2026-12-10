import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

class StatusDashboard extends WatchUi.View {
    private var _reading;
    private var _pending = false;
    private var _message = "";
    private var _clock;
    private var _refreshTimer;
    private var _visible = false;
    private var _connection;

    function initialize() {
        View.initialize();
        _clock = new Timer.Timer();
        _refreshTimer = new Timer.Timer();
    }

    function onShow() as Void {
        _visible = true;
        _connection = StatusSource.connection();
        _reading = StatusSource.cached();
        _clock.start(method(:redraw), 1000, true);
        scheduleRefresh();
        refresh();
    }

    function onHide() as Void {
        _visible = false;
        _clock.stop();
        _refreshTimer.stop();
    }

    function redraw() as Void {
        if (_reading != null) {
            WatchUi.requestUpdate();
        }
    }

    function settingsChanged() {
        if (_visible) {
            scheduleRefresh();
            WatchUi.requestUpdate();
        }
        if (!StatusSource.current(_connection)) {
            _connection = StatusSource.connection();
            StatusSource.clear();
            _reading = null;
            refresh();
        }
    }

    private function scheduleRefresh() {
        _refreshTimer.stop();
        var seconds = Application.Properties.getValue("refreshSeconds");
        if (seconds == 0) {
            return;
        }
        if (seconds != 30 && seconds != 60 && seconds != 120 && seconds != 300) {
            seconds = 60;
        }
        _refreshTimer.start(method(:refresh), seconds * 1000, true);
    }

    function refresh() {
        if (!_visible || _pending) {
            return;
        }
        _pending = true;
        _message = "Refreshing";
        try {
            if (!StatusSource.request(method(:onResponse))) {
                _pending = false;
                _message = "Set URL and token";
            }
        } catch (error) {
            _pending = false;
            _message = "Refresh failed";
        }
        WatchUi.requestUpdate();
    }

    function onResponse(code as Number, data, context) as Void {
        _pending = false;
        if (!StatusSource.current(context)) {
            refresh();
            return;
        }
        if (code == 200 && StatusReading.valid(data)) {
            _reading = data;
            StatusSource.save(data);
            _message = "";
        } else if (code == 401 || code == 403) {
            _message = "Check status token";
        } else if (code == 200) {
            _message = "Invalid reading";
        } else if (code <= 0) {
            _message = "Net error " + code.format("%d");
        } else {
            _message = "HTTP " + code.format("%d");
        }
        if (_visible) {
            WatchUi.requestUpdate();
        }
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        var compact = dc.getWidth() < 200;
        var hint = _message;
        if (hint.length() == 0) {
            hint = compact ? "GPS: Refresh" : "Select to refresh";
            if (!compact && System.getDeviceSettings().isTouchScreen) {
                hint = "Tap to refresh";
            }
        }
        if (compact) {
            drawSolar(dc, hint);
        } else {
            drawAmoled(dc, hint);
        }
    }

    private function drawSolar(dc, hint) {
        var width = dc.getWidth();
        var height = dc.getHeight();
        var font = Graphics.FONT_XTINY;
        var inset = WatchUi has :getSubscreen ? WatchUi.getSubscreen() : null;
        var cpuDial = inset != null && inset.width >= 50;
        var rightTop = cpuDial ? inset.x - 16 : width - 22;
        var left = 19;
        var right = width - 22;
        var title = ServerLabel.name(cpuDial ? "SERVER" : "Server Status");
        dc.drawText(26, 8, font, ServerLabel.fit(dc, font, title, rightTop - 26), Graphics.TEXT_JUSTIFY_LEFT);

        if (_reading != null) {
            var dividerY = height * 42 / 100;
            if (cpuDial) {
                drawCpuDial(dc, inset);
                row(dc, left, rightTop, 28, font, "RAM", percent("ram"));
                row(dc, left, rightTop, 47, font, "Disk /", percent("disk"));
            } else {
                row(dc, left, right, 27, font, "CPU", percent("cpu"));
                row(dc, left, right, 45, font, "RAM", percent("ram"));
                row(dc, left, right, 63, font, "Disk /", percent("disk"));
                dividerY = 86;
            }
            dc.drawLine(left, dividerY, right, dividerY);
            row(dc, left, right, dividerY + 9, font, "Uptime", StatusReading.duration(_reading["uptime_s"]));
            var count = sshCount();
            if (count != null) {
                row(dc, left, right, dividerY + 28, font, "SSH fail 24h", count);
            }
            row(dc, left, right, dividerY + (count == null ? 28 : 47), font, "Age", StatusReading.age(_reading));
        } else {
            dc.drawText(width / 2, height / 2 - 8, font, "No reading yet", Graphics.TEXT_JUSTIFY_CENTER);
        }
        dc.drawText(width / 2, height - 26, font, hint, Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function drawCpuDial(dc, inset) {
        var x = inset.x + inset.width / 2;
        var y = inset.y + inset.height / 2;
        var value = percent("cpu");
        var font = Graphics.FONT_SMALL;
        if (dc.getTextWidthInPixels(value, font) > inset.width - 14) {
            font = Graphics.FONT_XTINY;
        }
        var centered = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
        dc.drawText(x, y - 10, Graphics.FONT_XTINY, "CPU", centered);
        dc.drawText(x, y + 9, font, value, centered);
    }

    private function drawAmoled(dc, hint) {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var rectangular = System.getDeviceSettings().screenShape == System.SCREEN_SHAPE_RECTANGLE;
        var left = w * (rectangular ? 10 : 21) / 100;
        var right = w - left;
        var small = Graphics.FONT_XTINY;
        var font = rectangular ? small : Graphics.FONT_TINY;
        var muted = 0xAAAAAA;
        var accent = 0x78E5C6;
        var titleFont = Graphics.FONT_SMALL;
        var title = ServerLabel.fit(dc, titleFont, ServerLabel.name("Server Status"), w * (rectangular ? 85 : 62) / 100);
        dc.drawText(w / 2, h * 12 / 100, titleFont, title, Graphics.TEXT_JUSTIFY_CENTER);
        if (_reading != null) {
            var meterLeft = rectangular ? left : w * 16 / 100;
            var meterRight = w - meterLeft;
            var gap = w / 40;
            var barStart = meterLeft + dc.getTextWidthInPixels("Disk /", font) + gap;
            var barEnd = meterRight - dc.getTextWidthInPixels("100%", font) - gap;
            var bar = [barStart, barEnd - barStart];
            meter(dc, meterLeft, meterRight, bar, h * 25 / 100, font, "CPU", "cpu", accent);
            meter(dc, meterLeft, meterRight, bar, h * 36 / 100, font, "RAM", "ram", accent);
            meter(dc, meterLeft, meterRight, bar, h * 47 / 100, font, "Disk /", "disk", accent);

            dc.setColor(0x343C3C, Graphics.COLOR_TRANSPARENT);
            dc.drawLine(left, h * 58 / 100, right, h * 58 / 100);
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            row(dc, left, right, h * 61 / 100, small, "Uptime",
                StatusReading.duration(_reading["uptime_s"]));
            var count = sshCount();
            if (count != null) {
                row(dc, left, right, h * 70 / 100, small, "SSH fail 24h", count);
            }
            dc.setColor(muted, Graphics.COLOR_TRANSPARENT);
            row(dc, left, right, h * (count == null ? 70 : 78) / 100, small, "Age", StatusReading.age(_reading));
        } else {
            dc.drawText(w / 2, h / 2 - 12, font, "No reading yet", Graphics.TEXT_JUSTIFY_CENTER);
        }
        dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, h * 87 / 100, small, hint, Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function meter(dc, left, right, bar, y, font, label, key, accent) {
        var start = bar[0];
        var length = bar[1];
        var barY = y + dc.getFontHeight(font) / 2;
        var radius = 3;
        dc.setColor(0x343C3C, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(start, barY - radius, length, 2 * radius, radius);
        dc.setColor(accent, Graphics.COLOR_TRANSPARENT);
        var filled = length * _reading[key] / 100;
        if (filled >= 2 * radius) {
            dc.fillRoundedRectangle(start, barY - radius, filled, 2 * radius, radius);
        } else if (filled > 0) {
            dc.fillRectangle(start, barY - radius, filled, 2 * radius);
        }
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        row(dc, left, right, y, font, label, percent(key));
    }

    private function row(dc, left, right, y, font, label, value) {
        var labelWidth = right - left - dc.getTextWidthInPixels(value, font) - 4;
        dc.drawText(left, y, font, ServerLabel.fit(dc, font, label, labelWidth), Graphics.TEXT_JUSTIFY_LEFT);
        dc.drawText(right, y, font, value, Graphics.TEXT_JUSTIFY_RIGHT);
    }

    private function percent(key) {
        return _reading[key].format("%d") + "%";
    }

    private function sshCount() {
        var count = _reading["ssh_failed_24h"];
        return count instanceof Number && count >= 0 ? count.format("%d") : null;
    }
}

class RefreshDelegate extends WatchUi.BehaviorDelegate {
    private var _view;

    function initialize(view) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    function onSelect() as Boolean {
        _view.refresh();
        return true;
    }

    function onTap(evt as ClickEvent) as Boolean {
        return onSelect();
    }
}
