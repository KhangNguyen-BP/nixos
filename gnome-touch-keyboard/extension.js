import Clutter from 'gi://Clutter';
import GLib from 'gi://GLib';

import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

const TAP_DISTANCE = 20; // pixels; further than this is a swipe
const TAP_TIME = 500; // ms; longer than this is a long press
const CHECKS = [100, 300, 600]; // ms after a tap; some apps are slow to activate a field

// 1. GNOME opens the on-screen keyboard only if the last input was a touch AND the
//    tablet is in "touch mode" (keyboard cover off). This answers "yes" to the second
//    question, so a touch is enough. Using the mouse or touchpad turns it off again.
// 2. GNOME waits for the app to announce a text field twice. Chromium and Electron apps
//    do it once, so nothing opened. This opens it after a tap if a text field is active.
export default class TouchKeyboard extends Extension {
    enable() {
        this._seat = Main.keyboard._seat;
        Main.keyboard._seat = {get_touch_mode: () => true};
        Main.keyboard._syncEnabled();

        this._timeouts = new Set();
        this._start = null;
        this._touchId = global.stage.connect('captured-event', (_stage, event) => {
            this._onEvent(event);
            return Clutter.EVENT_PROPAGATE;
        });
    }

    disable() {
        global.stage.disconnect(this._touchId);
        this._clearChecks();
        this._start = null;

        Main.keyboard._seat = this._seat;
        this._seat = null;
        Main.keyboard._syncEnabled();
    }

    _onEvent(event) {
        const type = event.type();
        if (type === Clutter.EventType.TOUCH_BEGIN) {
            this._clearChecks();
            const [x, y] = event.get_coords();
            this._start = {x, y, time: event.get_time()};
        } else if (type === Clutter.EventType.TOUCH_CANCEL) {
            this._start = null;
        } else if (type === Clutter.EventType.TOUCH_END && this._start) {
            const [x, y] = event.get_coords();
            const start = this._start;
            this._start = null;
            if (Math.hypot(x - start.x, y - start.y) <= TAP_DISTANCE &&
                event.get_time() - start.time <= TAP_TIME && !Main.keyboard.visible)
                this._checkAfterTap(x, y);
        }
    }

    _checkAfterTap(x, y) {
        for (const delay of CHECKS) {
            const id = GLib.timeout_add(GLib.PRIORITY_DEFAULT, delay, () => {
                this._timeouts.delete(id);
                this._openIfTyping(x, y);
                return GLib.SOURCE_REMOVE;
            });
            this._timeouts.add(id);
        }
    }

    _openIfTyping(x, y) {
        const rect = global.display.focus_window?.get_frame_rect();
        const inWindow = rect && x >= rect.x && x < rect.x + rect.width &&
            y >= rect.y && y < rect.y + rect.height;
        const refused = Main.inputMethod.content_hints & Clutter.InputContentHintFlags.INHIBIT_OSK;
        if (inWindow && !refused && Main.inputMethod.currentFocus && !Main.keyboard.visible) {
            this._clearChecks(); // opening again would restart GNOME's short delay
            Main.keyboard.open(Main.layoutManager.focusIndex);
        }
    }

    _clearChecks() {
        for (const id of this._timeouts)
            GLib.source_remove(id);
        this._timeouts.clear();
    }
}
