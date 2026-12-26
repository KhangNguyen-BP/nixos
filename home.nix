{ config, pkgs, ... }:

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
  
  dconf.enable = true;
  dconf.settings = {
    "org/gnome/desktop/interface" = {
      color-scheme = "prefer-dark";
    };
    "org/gnome/desktop/wm/keybindings" = {
      close = [ "<Super>q" ];   # Bind Super+Q to close window
    };
  };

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
        program = "${pkgs.tmux}/bin/tmux";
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
      shell = "${pkgs.tmux}/bin/tmux";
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

  programs.tmux = {
    enable = true;
    shell = "${pkgs.fish}/bin/fish";
    baseIndex = 1; # Start window index at 1
    mouse = true; # Enable mouse support
    prefix = "C-Space"; # Change prefi from C-b to C-Spacebar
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
  
  home.stateVersion = "26.05"; # Please read the comment before changing.

  # Let Home Manager install and manage itself.
  programs.home-manager.enable = true;
}
