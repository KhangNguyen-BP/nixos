import Clutter from 'gi://Clutter';
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import St from 'gi://St';

import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import * as PanelMenu from 'resource:///org/gnome/shell/ui/panelMenu.js';
import {Keyboard} from 'resource:///org/gnome/shell/ui/keyboard.js';
import {Extension, InjectionManager} from 'resource:///org/gnome/shell/extensions/extension.js';

// GNOME calls these when it thinks typing has ended (focus changed, window moved...).
// A keyboard opened with the button ignores that and stays until it is closed by hand.
const AUTOMATIC = [
    '_onKeyFocusChanged',
    '_onKeyboardStateChanged',
    '_onContentHintsChanged',
    '_onFocusWindowMoving',
];

export default class KeyboardButton extends Extension {
    enable() {
        this._pinned = false; // opened with the button
        this._automatic = false; // inside one of the functions above
        this._cleanupId = 0;
        const ext = this;

        // GNOME only has a keyboard after a touch, or with the accessibility setting
        // on. This makes that setting read as "on" while the keyboard is pinned.
        this._a11y = Main.keyboard._a11yApplicationsSettings;
        Main.keyboard._a11yApplicationsSettings = {
            get_boolean: key => this._pinned || this._a11y.get_boolean(key),
        };

        this._injections = new InjectionManager();
        for (const name of AUTOMATIC) {
            this._injections.overrideMethod(Keyboard.prototype, name, original => function (...args) {
                const before = ext._automatic;
                ext._automatic = true;
                try {
                    return original.apply(this, args);
                } finally {
                    ext._automatic = before;
                }
            });
        }
        this._injections.overrideMethod(Keyboard.prototype, 'close', original => function (...args) {
            if (ext._pinned && ext._automatic)
                return;
            if (ext._pinned)
                ext._unpin();
            original.apply(this, args);
        });
        this._rebuildKeyboard();

        this._icon = new St.Icon({style_class: 'system-status-icon'});
        this._button = new PanelMenu.Button(0.5, 'Show or hide the on-screen keyboard', true);
        this._button.can_focus = false; // the app being typed in keeps the focus
        this._button.add_child(this._icon);

        const tap = new Clutter.ClickGesture();
        tap.connect('recognize', () => this._toggle());
        this._button.add_action(tap);

        this._visibleId = Main.keyboard.connect('visibility-changed', () => this._updateIcon());
        this._updateIcon();

        // 0 = left end of the right corner, where extensions put their icons by default
        Main.panel.addToStatusArea(this.uuid, this._button, 0, 'right');
    }

    disable() {
        if (this._cleanupId)
            GLib.source_remove(this._cleanupId);
        this._cleanupId = 0;
        this._pinned = false;
        Main.keyboard.disconnect(this._visibleId);
        this._button.destroy();
        this._injections.clear();
        Main.keyboard._a11yApplicationsSettings = this._a11y;
        this._rebuildKeyboard();
        this._button = this._icon = this._injections = this._a11y = null;
    }

    _toggle() {
        if (Main.keyboard.visible) {
            Main.keyboard._keyboard.close(true);
            return;
        }
        this._pinned = true;
        Main.keyboard._syncEnabled();
        Main.layoutManager.keyboardIndex = Main.layoutManager.focusIndex;
        Main.keyboard._keyboard.open(true);
    }

    // Goes back to GNOME's own rules, once the closing animation is over
    _unpin() {
        this._pinned = false;
        if (this._cleanupId)
            GLib.source_remove(this._cleanupId);
        this._cleanupId = GLib.timeout_add(GLib.PRIORITY_DEFAULT, 500, () => {
            this._cleanupId = 0;
            Main.keyboard._syncEnabled();
            this._updateIcon();
            return GLib.SOURCE_REMOVE;
        });
    }

    // An existing keyboard is still connected to the functions from before the change
    _rebuildKeyboard() {
        const manager = Main.keyboard;
        if (!manager._keyboard)
            return;
        manager._keyboard.close(true);
        manager._keyboard.setCursorLocation(null);
        manager._keyboard.destroy();
        manager._keyboard = null;
        manager._bottomDragGesture.enabled = true;
        manager._syncEnabled();
    }

    _updateIcon() {
        const name = Main.keyboard.visible ? 'keyboard-on' : 'keyboard-off';
        this._icon.gicon = Gio.icon_new_for_string(`${this.path}/${name}-symbolic.svg`);
    }
}
