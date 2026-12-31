{ config, pkgs, lib, ... }:

let
  # ---------------------------------------------------------------- Terminal helpers
  # Kitty and Alacritty start this: it reopens the last tmux session that isn't
  # open in another window, or starts a new one if there is none. After a reboot it
  # first brings back what the resurrect plugin saved.
  tmuxResume = pkgs.writeShellScript "tmux-resume" ''
    tmux=${pkgs.tmux}/bin/tmux awk=${pkgs.gawk}/bin/awk
    saved="$HOME/.local/share/tmux/resurrect/last"

    if ! $tmux has-session 2>/dev/null && [ -s "$saved" ]; then
      new=$($tmux new-session -d -P -F '#{session_id}' -s starting)
      $tmux run-shell ${pkgs.tmuxPlugins.resurrect}/share/tmux-plugins/resurrect/scripts/restore.sh >/dev/null 2>&1
      if [ "$($tmux list-sessions | wc -l)" -gt 1 ]; then
        $tmux kill-session -t "$new"
        # Go back to the active windows and panes, then to the last session
        $awk -F '\t' '/^window/ && $5 == 1 { print "=" $2 ":" $3 }' "$saved" |
          while IFS= read -r w; do $tmux select-window -t "$w"; done
        $awk -F '\t' '/^pane/ && $9 == 1 { print "=" $2 ":" $3 "." $6 }' "$saved" |
          while IFS= read -r p; do $tmux select-pane -t "$p"; done
        name=$($awk -F '\t' '/^state/ { print $2 }' "$saved")
        if [ -n "$name" ] && $tmux has-session -t "=$name" 2>/dev/null; then
          exec $tmux attach-session -t "=$name"
        fi
      fi
    fi

    last=$($tmux list-sessions -F '#{session_attached} #{session_activity} #{session_id}' 2>/dev/null |
      $awk '$1 == 0 && $2+0 >= max { max = $2+0; id = $3 } END { print id }')
    if [ -n "$last" ]; then exec $tmux attach-session -t "$last"; fi
    exec $tmux new-session
  '';

  # ---------------------------------------------------------------- Game helpers
  # Starts Warcraft III at the size X11 programs see for the main screen. GNOME makes
  # that bigger than the real one when a screen is scaled (3840x2400 for the laptop at
  # 133%), and with any other size the game covers only part of the screen.
  warcraft3 = pkgs.writeShellScript "warcraft3" ''
    game=/run/media/flow/Storage/AppImages/warcraft3_appimage/Warcraft3-x86_64.AppImage
    settings="''${WC3_SAVE_DIR:-$game.saves}/settings.reg"
    size="" position=""
    while read -r name state rest; do
      [[ $state == connected && $rest =~ ([0-9]+x[0-9]+)(\+[0-9]+\+[0-9]+) ]] || continue
      if [[ $rest == primary* || -z $size ]]; then size=''${BASH_REMATCH[1]} position=''${BASH_REMATCH[2]}; fi
    done < <(${pkgs.xrandr}/bin/xrandr 2>/dev/null)
    if [[ $XDG_CURRENT_DESKTOP == *GNOME* && -n $position && $position != +0+0 ]]; then
      echo "If the game stays black: in Settings > Displays, make the top left screen the primary one." >&2
    fi
    if [[ "$size" =~ ^([0-9]+)x([0-9]+)$ && -s "$settings" ]]; then
      w=$(printf %08x "''${BASH_REMATCH[1]}") h=$(printf %08x "''${BASH_REMATCH[2]}")
      if (set -o pipefail
        ${pkgs.glibc.bin}/bin/iconv -f UTF-16 -t UTF-8 "$settings" |
          ${pkgs.gnused}/bin/sed -E "s/^(\"reswidth\"=dword:)[0-9a-f]+/\1$w/; s/^(\"resheight\"=dword:)[0-9a-f]+/\1$h/" |
          ${pkgs.glibc.bin}/bin/iconv -f UTF-8 -t UTF-16 > "$settings.tmp") && [ -s "$settings.tmp" ]
      then mv -f "$settings.tmp" "$settings"
      else rm -f "$settings.tmp"; fi
    fi
    exec "$game" "$@"
  '';

  # ---------------------------------------------------------------- KDE helpers
  # The settings that use these are in the "KDE Plasma" section below.

  # Plasma Keyboard with a drag handle, so the narrow keyboard can float anywhere.
  # If a Plasma update breaks the patch, set this to pkgs.kdePackages.plasma-keyboard
  # and OverlayVirtualKeyboardOnWindows (below) to false.
  plasmaKeyboard = pkgs.kdePackages.plasma-keyboard.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./plasma-keyboard/floating.patch ];
    postInstall = (old.postInstall or "") + ''
      substituteInPlace $out/share/applications/org.kde.plasma.keyboard.desktop \
        --replace-fail "Exec=plasma-keyboard" "Exec=$out/bin/plasma-keyboard"
    '';
  });

  # Gboard-style English layout. Plasma Keyboard reads a single layouts folder, so
  # this is the stock set with en_US replaced.
  plasmaKeyboardLayouts = pkgs.runCommand "plasma-keyboard-layouts" { } ''
    cp -r ${pkgs.kdePackages.plasma-keyboard}/share/plasma/keyboard/layouts $out
    chmod -R u+w $out
    rm -f $out/en_US/{main,symbols}.fallback
    cp ${./plasma-keyboard/main.qml} $out/en_US/main.qml
    cp ${./plasma-keyboard/symbols.qml} $out/en_US/symbols.qml
  '';

  # Some settings are owned by the running desktop and have to be changed through
  # it. This runs a command after the switch, or skips it outside a Plasma session.
  inPlasmaSession = description: command: lib.hm.dag.entryAfter [ "kconfig" ] ''
    if ${pkgs.systemd}/bin/busctl --user status org.kde.plasmashell >/dev/null 2>&1; then
      run ${command} || echo "Could not set ${description}"
    fi
  '';

  # Moves every system tray icon into the "^" popup
  hideTrayIcons = ''
    panels().forEach(p => {
      p.widgets("org.kde.plasma.systemtray").forEach(tray => {
        tray.currentConfigGroup = ["General"];
        tray.writeConfig("shownItems", "");
        tray.writeConfig("hiddenItems", tray.readConfig("extraItems"));
        tray.reloadConfig();
      });
    });
  '';

  # ---------------------------------------------------------------- GNOME helpers
  # Dash to Dock with a fix: when it rebuilt a hidden dock (after waking up, for
  # example), the dock came back on screen. If an update breaks this, use
  # pkgs.gnomeExtensions.dash-to-dock directly.
  dashToDock = pkgs.gnomeExtensions.dash-to-dock.overrideAttrs (old: {
    postInstall = (old.postInstall or "") + ''
      substituteInPlace $out/share/gnome-shell/extensions/${old.passthru.extensionUuid}/docking.js \
        --replace-fail "if (this.dockState === State.HIDDEN)" \
          "if (this.dockState === State.HIDDEN && this._slider.slideX === 0)"
    '';
  });

  # Top bar button that shows or hides Dash to Dock
  gnomeDockButton = pkgs.runCommand "gnome-dock-button" { } ''
    ext=$out/share/gnome-shell/extensions/dock-button@flow.local
    mkdir -p $ext
    cp ${./gnome-dock-button}/* $ext/
    substituteInPlace $ext/extension.js --replace-fail "@dockSchemas@" \
      "${dashToDock}/share/gnome-shell/extensions/${dashToDock.extensionUuid}/schemas"
  '';

  # Opens the on-screen keyboard when a text field is tapped, even with the keyboard
  # cover attached and in apps where GNOME misses it (Chromium and Electron)
  gnomeTouchKeyboard = pkgs.runCommand "gnome-touch-keyboard" { } ''
    ext=$out/share/gnome-shell/extensions/touch-keyboard@flow.local
    mkdir -p $ext
    cp ${./gnome-touch-keyboard}/* $ext/
  '';

  # Top bar button that opens the on-screen keyboard when GNOME doesn't do it itself
  gnomeKeyboardButton = pkgs.runCommand "gnome-keyboard-button" { } ''
    ext=$out/share/gnome-shell/extensions/keyboard-button@flow.local
    mkdir -p $ext
    cp ${./gnome-keyboard-button}/* $ext/
  '';

  # Makes GNOME's on-screen keyboard narrow and floating, like the KDE one
  gnomeFloatingKeyboard = pkgs.runCommand "gnome-floating-keyboard" { } ''
    ext=$out/share/gnome-shell/extensions/floating-keyboard@flow.local
    mkdir -p $ext
    cp ${./gnome-floating-keyboard}/* $ext/
  '';
in

{
  # Home Manager needs a bit of information about you and the paths it should
  # manage.
  home.username = "flow";
  home.homeDirectory = "/home/flow"; 
  
  # Packages that should be installed to the user profile.
  home.packages = with pkgs; [
    fish
    fastfetch
    btop
    tmux
    alacritty
    kitty
    ghostty
    yazi
    superfile
     
  ];
  
  programs.git = {
    enable = true;
    settings = {
      user = {
        name = "Khang Nguyen";
        email = "bakepolystudio@gmail.com";
      };
    };
  };

  programs.mpv = {
    enable = true;
    scripts = with pkgs.mpvScripts; [
      uosc               # Modern UI
      thumbfast          # Thumbnail previews
      mpv-webm           # WebM recording
      
    ];
    config = {
      profile = "high-quality";
    };
  };
 
  programs.alacritty = {
    enable = true; 
    settings = {
      terminal.shell = {
        program = "${tmuxResume}";
      };
      colors = {
        primary = {
	  background = "#282a36";
        };
      };
    };
  };

  programs.kitty = {
    enable = true;
    settings = {
      dynamic_background_opacity = true;
      background_opacity = "0.9";
      background_blur = 1;
      background = "#282a36";
      shell = "${tmuxResume}";
    };
    themeFile = "Dracula";
  };
 
  programs.bash = {
    enable = true;
    enableCompletion = true;
    # Append custom commands to .bashrc
    bashrcExtra = ''
      export PATH="$PATH:$HOME/bin"
    '';
    shellAliases = {
      ll = "ls -la";
    };
  };

  programs.fish = {
    enable = true;
    shellAliases = {
      wattage = "sudo turbostat --show 'PkgWatt' -i 5";

    };
    interactiveShellInit = ''
      set fish_greeting
    '';
  };

  # Games: type the name in a terminal (fish or bash) to start one
  home.shellAliases = let games = "/run/media/flow/Storage/AppImages"; in {
    cs16 = "${games}/cs1_6_appimage/CounterStrike16-x86_64.AppImage";
    cyberpunk = "${games}/cyberpunk2077_appimage/Cyberpunk2077-x86_64.AppImage";
    darksouls = "${games}/darksouls_appimage/DarkSoulsRemastered-x86_64.AppImage";
    diablo2 = "${games}/diable2_appimage/Diablo2-x86_64.AppImage";
    eldenring = "${games}/eldenring_appimage/ELDENRING-x86_64.AppImage";
    skyrim = "${games}/skyrim_appimage/Skyrim-x86_64.AppImage";
    starcraft2 = "${games}/starcraft2_appaimge/StarCraft2-x86_64.AppImage";
    warcraft3 = "${warcraft3}"; # sets the resolution first, see the top of this file
    wow = "${games}/wow335_appimage/WoW335-x86_64.AppImage";
  };

  programs.tmux = {
    enable = true;
    shell = "${pkgs.fish}/bin/fish";
    baseIndex = 1; # Start window index at 1
    mouse = true; # Enable mouse support
    prefix = "C-Space"; # Change prefi from C-b to C-Spacebar
    # Bring sessions back after a reboot: windows, panes and folders, not running programs
    plugins = with pkgs.tmuxPlugins; [
      {
        plugin = resurrect; # save now: Ctrl+Space, Ctrl+S; restore: Ctrl+Space, Ctrl+R
        extraConfig = "set -g @resurrect-dir '$HOME/.local/share/tmux/resurrect'"; # tmuxResume reads it
      }
      {
        plugin = continuum; # saves automatically; keep it last. tmuxResume does the restoring
        extraConfig = "set -g @continuum-save-interval '5'"; # minutes
      }
    ];
    extraConfig = ''
      set -g default-terminal screen-256color
      set -g history-limit 500000
      set -g status-style bg=default
      # Split horzontally with |
      bind '|' split-window -h -c "#{pane_current_path}"

      # Split vertical with -
      bind '-' split-window -v -c "#{pane_current_path}"

      # Keep new panes in the current directory
      bind c new-window -c "#{pane_current_path}"
    '';

  };

  programs.btop = {
    enable = true;

  # Customize btop.config options
    settings = {
      color_theme = "dracula";
    };
  }; 

  # Home Manager is pretty good at managing dotfiles. The primary way to manage
  # plain files is through 'home.file'.
  home.file = {
    # # Building this configuration will create a copy of 'dotfiles/screenrc' in
    # # the Nix store. Activating the configuration will then make '~/.screenrc' a
    # # symlink to the Nix store copy.
    # ".screenrc".source = dotfiles/screenrc;

    # # You can also set the file content immediately.
    # ".gradle/gradle.properties".text = ''
    #   org.gradle.console=verbose
    #   org.gradle.daemon.idletimeout=3600000
    # '';
  };

  # Home Manager can also manage your environment variables through
  # 'home.sessionVariables'. These will be explicitly sourced when using a
  # shell provided by Home Manager. If you don't want to manage your shell
  # through Home Manager then you have to manually source 'hm-session-vars.sh'
  # located at either
  #
  #  ~/.nix-profile/etc/profile.d/hm-session-vars.sh
  #
  # or
  #
  #  ~/.local/state/nix/profiles/profile/etc/profile.d/hm-session-vars.sh
  #
  # or
  #
  #  /etc/profiles/per-user/flow/etc/profile.d/hm-session-vars.sh
  #
  home.sessionVariables = {
    # EDITOR = "emacs";
  };
  
  # ---------------------------------------------------------------- KDE Plasma
  # Only the settings listed here are managed; everything else stays editable in
  # System Settings. Changes made there to these ones last until the next switch.

  # --- Touch
  # Always on, because KDE does not detect tablet mode on this device.
  # Auto-rotation follows it (its policy is "only in tablet mode").
  qt.kde.settings.kwinrc.Input.TabletMode = "on"; # "on", "off" or "auto"
  # Swipe up from the bottom edge for Overview (4 = bottom edge)
  qt.kde.settings.kwinrc."Effect-overview".TouchBorderActivate = 4;

  # --- On-screen keyboard
  qt.kde.settings.kwinrc.Wayland = {
    InputMethod = "${plasmaKeyboard}/share/applications/org.kde.plasma.keyboard.desktop";
    VirtualKeyboardEnabled = true;
  };
  # Float over windows instead of resizing them to make room
  qt.kde.settings.kwinrc.Windows.OverlayVirtualKeyboardOnWindows = true;
  qt.kde.settings.plasmakeyboardrc.General = {
    panelFillScreenWidth = false; # narrow and floating
    enabledLocales = "en_US";
  };
  xdg.dataFile."plasma/keyboard/layouts".source = plasmaKeyboardLayouts;

  # --- Appearance
  qt.kde.settings.kdeglobals.KDE.LookAndFeelPackage = "org.kde.breezedark.desktop"; # applied at login
  qt.kde.settings.kwinrc."org.kde.kdecoration2" = {
    library = "org.kde.kwin.aurorae";
    theme = "kwin4_decoration_qml_plastik"; # Plastik title bars
  };

  # --- Windows and virtual desktops
  qt.kde.settings.kwinrc.Windows.FocusPolicy = "FocusFollowsMouse";
  qt.kde.settings.kwinrc.Desktops = {
    Number = 3;
    Rows = 1;
  };
  qt.kde.settings.kwinrc.EdgeBarrier.CornerBarrier = false;
  # No title bar or frame for these apps
  qt.kde.settings.kwinrulesrc = {
    General.Order = lib.concatStringsSep "," [
      "dfc25265-573a-4af5-9f62-c1d81523b48d"
      "2b6195a7-7861-4729-a123-eb22f76260b9"
      "f386f9a6-53e9-4865-8da9-d3328a6369a4"
    ];
    "dfc25265-573a-4af5-9f62-c1d81523b48d" = {
      Description = "Application settings for Alacritty";
      decorationpolicy = "none";
      decorationpolicyrule = 3;
      wmclass = "alacritty Alacritty";
      wmclasscomplete = true;
      wmclassmatch = 1;
    };
    "2b6195a7-7861-4729-a123-eb22f76260b9" = {
      Description = "Application settings for mpv";
      decorationpolicy = "none";
      decorationpolicyrule = 3;
      wmclass = "mpv";
      wmclassmatch = 1;
    };
    "f386f9a6-53e9-4865-8da9-d3328a6369a4" = {
      Description = "Application settings for NouTube";
      decorationpolicy = "none";
      decorationpolicyrule = 3;
      wmclass = " NouTube"; # the leading space is part of the match
      wmclasscomplete = true;
      wmclassmatch = 1;
    };
  };

  # --- Shortcuts (format: current keys, default keys, description)
  qt.kde.settings.kglobalshortcutsrc = {
    kwin."Window Close" = "Alt+Q\tAlt+F4,Alt+F4,Close Window";
    org_kde_powerdevil = {
      PowerOff = "Power Off,none,Power Off";
      "Turn Off Screen" = "none,Power Off,Turn Off Screen";
    };
    # Frees Ctrl+Alt+T, which Ghostty claims by default
    services."com.mitchellh.ghostty.desktop"._launch = "none";
  };

  # --- Touchpad
  qt.kde.settings.kcminputrc.Libinput."2821"."6704"."ASUSTeK Computer Inc. GZ302EA-Keyboard Touchpad" = {
    NaturalScroll = true;
    TapToClick = true;
    TapAndDrag = false;
    MiddleButtonEmulation = false;
  };

  # --- Sound
  qt.kde.settings.plasmaparc.General.RaiseMaximumVolume = true; # allow above 100%

  # --- Display
  qt.kde.settings.kwinrc.Compositing.AllowTearing = false;
  qt.kde.settings.kdeglobals.KScreen.XwaylandClientsScale = false; # X11 apps scale themselves
  home.activation.kdeDisplayScale = inPlasmaSession "the display scale"
    "${pkgs.kdePackages.libkscreen}/bin/kscreen-doctor output.eDP-1.scale.1.75";

  # --- Panel
  home.activation.kdeSystemTray = inPlasmaSession "the system tray"
    "${pkgs.systemd}/bin/busctl --user call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell evaluateScript s ${lib.escapeShellArg hideTrayIcons}";

  # ---------------------------------------------------------------- GNOME
  # Only the settings listed here are managed; everything else stays editable in
  # GNOME Settings. Changes made there to these ones last until the next switch.
  #
  # Fonts, icons, cursor and title bar buttons are left out on purpose: KDE shares
  # them with GNOME, so setting them here would also change GTK apps in KDE.
  dconf.enable = true;
  dconf.settings = {
    # --- Appearance
    "org/gnome/desktop/interface" = {
      color-scheme = "prefer-dark"; # also used by GTK apps in KDE
      text-scaling-factor = 0.8; # smaller text, to balance the laptop screen at 200% (games need 100% or 200%)
      clock-format = "12h";
      show-battery-percentage = true;
      enable-hot-corners = false;
    };
    "org/gnome/desktop/background" = {
      picture-uri = "file:///run/current-system/sw/share/backgrounds/gnome/curvy-l.jxl";
      picture-uri-dark = "file:///run/current-system/sw/share/backgrounds/gnome/curvy-d.jxl";
    };
    "org/gnome/desktop/screensaver".picture-uri =
      "file:///run/current-system/sw/share/backgrounds/gnome/curvy-l.jxl";

    # --- Windows and workspaces
    # Not "sloppy" (focus follows mouse): GNOME crashed in that code after a graphics reset
    "org/gnome/desktop/wm/preferences".focus-mode = "click";
    "org/gnome/mutter".dynamic-workspaces = false; # fixed number of workspaces
    "org/gnome/shell/app-switcher".current-workspace-only = true;

    # --- Shortcuts
    "org/gnome/desktop/wm/keybindings".close = [ "<Super>q" ]; # replaces Alt+F4

    # --- Mouse
    "org/gnome/desktop/peripherals/mouse".accel-profile = "flat"; # no acceleration

    # --- Power
    "org/gnome/desktop/session".idle-delay = lib.hm.gvariant.mkUint32 0; # never blank the screen
    "org/gnome/settings-daemon/plugins/power".sleep-inactive-ac-type = "nothing"; # stay awake when plugged in

    # --- Dock (the extension itself is installed below)
    "org/gnome/shell/extensions/dash-to-dock".dock-fixed = true; # always visible
    # Pinned apps, in order
    "org/gnome/shell".favorite-apps = [
      "com.brave.Browser.desktop"
      #"org.mozilla.firefox.desktop"
      "org.gnome.Nautilus.desktop"
      "jp.nonbili.noutube.desktop"
      #"com.spotify.Client.desktop"
      #"org.virt_manager.virt-manager.desktop"
      #"net.lutris.Lutris.desktop"
      #"com.github.tchx84.Flatseal.desktop"
      #"com.mattjakeman.ExtensionManager.desktop"
      "kitty.desktop"
    ];
  };
  # GNOME's own dock only shows in the overview; Dash to Dock puts it on the desktop
  programs.gnome-shell = {
    enable = true;
    extensions = [
      { package = dashToDock; }
      { id = "dock-button@flow.local"; package = gnomeDockButton; } # top bar button to hide it
      { id = "touch-keyboard@flow.local"; package = gnomeTouchKeyboard; } # on-screen keyboard on touch
      { id = "keyboard-button@flow.local"; package = gnomeKeyboardButton; } # top bar button to open it by hand
      { id = "floating-keyboard@flow.local"; package = gnomeFloatingKeyboard; } # drag its handle to move it
    ];
  };

  home.stateVersion = "26.05"; # Please read the comment before changing.

  # Let Home Manager install and manage itself.
  programs.home-manager.enable = true;
}
