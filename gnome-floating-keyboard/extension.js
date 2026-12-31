import Clutter from 'gi://Clutter';
import GLib from 'gi://GLib';
import St from 'gi://St';

import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import {Keyboard, KEYBOARD_ANIMATION_TIME} from 'resource:///org/gnome/shell/ui/keyboard.js';
import {Extension, InjectionManager} from 'resource:///org/gnome/shell/extensions/extension.js';

const WIDTH = 0.5; // part of the screen width
const MIN_WIDTH = 600; // for portrait, where half the screen is too narrow
const MAX_HEIGHT = 0.45; // part of the screen height, for number pads and the like
const SLIDE = 40; // how far it slides when it appears

const POSITION_FILE = GLib.build_filenamev([GLib.get_user_config_dir(), 'gnome-floating-keyboard.json']);
const DEFAULT_POSITION = {horizontal: 0.5, vertical: 1}; // bottom center

const clamp = (value, min, max) => Math.max(min, Math.min(max, value));

// GNOME keeps the keyboard in a box just below the screen and slides it up into view.
// The box stays there; this changes the keyboard's size and how far it is moved.
export default class FloatingKeyboard extends Extension {
    enable() {
        this._position = this._loadPosition();
        this._injections = new InjectionManager();
        const ext = this;
        const override = (name, create) =>
            this._injections.overrideMethod(Keyboard.prototype, name, create);

        override('_setupKeyboard', original => function () {
            this.add_style_class_name('floating-keyboard');
            this.x_align = Clutter.ActorAlign.START;
            this.add_child(ext._createHandle(this));
            original.call(this);
            this._suggestions.hide(); // an empty row; shown when there are suggestions
            this._relayout();
        });
        override('_relayout', () => function () {
            ext._layout(this);
        });
        // Number fields, terminals and so on have keyboards of other proportions
        override('_updateKeys', original => function () {
            original.call(this);
            this._relayout();
        });
        override('addSuggestion', original => function (...args) {
            original.apply(this, args);
            this._relayout();
        });
        override('resetSuggestions', original => function () {
            original.call(this);
            this._suggestions?.hide();
            this._relayout();
        });

        override('_animateShow', () => function () {
            global.compositor.disable_unredirect();
            Main.layoutManager.keyboardBox.show();
            const [x, y] = ext._target(this);
            this.remove_all_transitions();
            this.translation_x = x;
            this.translation_y = y + SLIDE;
            this.ease({
                translation_y: y,
                opacity: 255,
                duration: KEYBOARD_ANIMATION_TIME,
                mode: Clutter.AnimationMode.EASE_OUT_QUAD,
            });
            this._keyboardVisible = true;
            this.emit('visibility-changed');
        });
        override('_animateHide', () => function () {
            this.ease({
                translation_y: ext._target(this)[1] + SLIDE,
                opacity: 0,
                duration: KEYBOARD_ANIMATION_TIME,
                mode: Clutter.AnimationMode.EASE_IN_QUAD,
                onComplete: () => this._animateHideComplete(),
            });
            this._keyboardVisible = false;
            this.emit('visibility-changed');
        });
        // Swiping up from the bottom edge
        override('gestureProgress', () => function (delta) {
            this._gestureInProgress = true;
            Main.layoutManager.keyboardBox.show();
            const progress = Math.min(delta, this.height) / this.height;
            const [x, y] = ext._target(this);
            this.translation_x = x;
            this.translation_y = y + SLIDE * (1 - progress);
            this.opacity = 255 * progress;
        });

        // It floats, so windows don't make room for it, and moving one doesn't close it
        override('setCursorLocation', () => function () {});
        override('_onFocusWindowMoving', () => function () {});

        this._workareasId = global.display.connect('workareas-changed',
            () => Main.keyboard._keyboard?._relayout());
        this._rebuildKeyboard();
    }

    disable() {
        global.display.disconnect(this._workareasId);
        this._injections.clear();
        this._injections = null;
        this._rebuildKeyboard();
        this._position = null;
    }

    _layout(keyboard) {
        const monitor = Main.layoutManager.keyboardMonitor;
        if (!monitor || !keyboard._currentPage)
            return;

        const [columns, rows] = keyboard._currentPage.getRatio();
        const node = keyboard.get_theme_node();
        const sides = node.get_horizontal_padding();
        let extra = node.get_vertical_padding();
        for (const child of [keyboard._floatingHandle, keyboard._suggestions]) {
            if (child?.visible)
                extra += child.get_preferred_height(-1)[1];
        }

        const width = Math.min(Math.max(monitor.width * WIDTH, MIN_WIDTH), monitor.width);
        const keySize = Math.min((width - sides) / columns, (monitor.height * MAX_HEIGHT - extra) / rows);
        keyboard.set_size(Math.round(keySize * columns + sides), Math.round(keySize * rows + extra));

        if (keyboard._keyboardVisible)
            this._place(keyboard);
    }

    // The free space the keyboard can move in: below the top bar and beside the dock
    _range(keyboard) {
        const area = Main.layoutManager.getWorkAreaForMonitor(Main.layoutManager.keyboardIndex);
        return {
            x: area.x,
            y: area.y,
            width: Math.max(0, area.width - keyboard.width),
            height: Math.max(0, area.height - keyboard.height),
        };
    }

    // Where to move the keyboard to, relative to its box
    _target(keyboard) {
        const monitor = Main.layoutManager.keyboardMonitor;
        const range = this._range(keyboard);
        return [
            Math.round(range.x + this._position.horizontal * range.width - monitor.x),
            Math.round(range.y + this._position.vertical * range.height - monitor.y - monitor.height),
        ];
    }

    _place(keyboard) {
        keyboard.remove_transition('translation_y');
        [keyboard.translation_x, keyboard.translation_y] = this._target(keyboard);
    }

    // Drag to move, double tap to go back to the bottom center
    _createHandle(keyboard) {
        const handle = new St.Widget({
            style_class: 'floating-keyboard-handle',
            layout_manager: new Clutter.BinLayout(),
            reactive: true,
            x_expand: true,
        });
        handle.add_child(new St.Widget({
            style_class: 'floating-keyboard-pill',
            x_align: Clutter.ActorAlign.CENTER,
            y_align: Clutter.ActorAlign.CENTER,
            x_expand: true,
            y_expand: true,
        }));
        keyboard._floatingHandle = handle;

        let start = null;
        const drag = new Clutter.PanGesture({begin_threshold: 4});
        const move = () => {
            const from = drag.get_begin_centroid_abs();
            const to = drag.get_centroid_abs();
            const range = this._range(keyboard);
            if (range.width > 0)
                this._position.horizontal = clamp(start.horizontal + (to.x - from.x) / range.width, 0, 1);
            if (range.height > 0)
                this._position.vertical = clamp(start.vertical + (to.y - from.y) / range.height, 0, 1);
            this._place(keyboard);
        };
        const stop = () => {
            start = null;
            handle.remove_style_class_name('dragging');
            this._savePosition();
        };
        drag.connect('recognize', () => {
            start = {...this._position};
            handle.add_style_class_name('dragging');
            move();
        });
        drag.connect('pan-update', () => start && move());
        drag.connect('end', () => start && stop());
        drag.connect('cancel', () => start && stop());
        handle.add_action(drag);

        const reset = new Clutter.ClickGesture({n_clicks_required: 2});
        reset.connect('recognize', () => {
            this._position = {...DEFAULT_POSITION};
            this._savePosition();
            const [x, y] = this._target(keyboard);
            keyboard.ease({
                translation_x: x,
                translation_y: y,
                duration: KEYBOARD_ANIMATION_TIME,
                mode: Clutter.AnimationMode.EASE_OUT_QUAD,
            });
        });
        handle.add_action(reset);
        return handle;
    }

    // Saved as a part of the free space, from 0 to 1, so that it survives rotation
    _loadPosition() {
        try {
            const [, contents] = GLib.file_get_contents(POSITION_FILE);
            const {horizontal, vertical} = JSON.parse(new TextDecoder().decode(contents));
            if (Number.isFinite(horizontal) && Number.isFinite(vertical))
                return {horizontal: clamp(horizontal, 0, 1), vertical: clamp(vertical, 0, 1)};
        } catch {
            // Not moved yet
        }
        return {...DEFAULT_POSITION};
    }

    _savePosition() {
        try {
            GLib.file_set_contents(POSITION_FILE, `${JSON.stringify(this._position)}\n`);
        } catch (e) {
            console.warn(`Floating keyboard: could not save the position: ${e.message}`);
        }
    }

    // An existing keyboard was built with the functions from before the change
    _rebuildKeyboard() {
        const manager = Main.keyboard;
        if (!manager._keyboard)
            return;
        manager._keyboard.close(true);
        manager._keyboard.destroy();
        manager._keyboard = null;
        manager._bottomDragGesture.enabled = true;
        manager._syncEnabled();
    }
}
