import Clutter from 'gi://Clutter';
import Gio from 'gi://Gio';
import St from 'gi://St';

import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import * as PanelMenu from 'resource:///org/gnome/shell/ui/panelMenu.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

// Filled in by home.nix
const DOCK_SCHEMAS = '@dockSchemas@';

export default class DockButton extends Extension {
    enable() {
        const source = Gio.SettingsSchemaSource.new_from_directory(
            DOCK_SCHEMAS, Gio.SettingsSchemaSource.get_default(), false);
        this._settings = new Gio.Settings({
            settings_schema: source.lookup('org.gnome.shell.extensions.dash-to-dock', true),
        });

        this._icon = new St.Icon({style_class: 'system-status-icon'});
        this._button = new PanelMenu.Button(0.5, 'Show or hide the dock', true);
        this._button.can_focus = false;
        this._button.add_child(this._icon);

        const tap = new Clutter.ClickGesture();
        tap.connect('recognize', () => {
            // "manualhide" is Dash to Dock's own switch for hiding the dock
            this._settings.set_boolean('manualhide', !this._settings.get_boolean('manualhide'));
        });
        this._button.add_action(tap);

        this._changedId = this._settings.connect('changed::manualhide', () => this._updateIcon());
        this._updateIcon();

        // 0 = left end of the right corner, where extensions put their icons by default
        Main.panel.addToStatusArea(this.uuid, this._button, 0, 'right');
    }

    disable() {
        this._settings.disconnect(this._changedId);
        this._button.destroy();
        this._button = this._icon = this._settings = null;
    }

    _updateIcon() {
        const name = this._settings.get_boolean('manualhide') ? 'dock-off' : 'dock-on';
        this._icon.gicon = Gio.icon_new_for_string(`${this.path}/${name}-symbolic.svg`);
    }
}
