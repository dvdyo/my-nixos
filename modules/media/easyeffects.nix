{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.custom.media.easyeffects;
  inherit (lib)
    mkEnableOption
    mkIf
    mkOption
    types
    ;

  # Parametric EQ tuned for a built-in laptop mic (clean up rumble, boxiness,
  # and nasal resonance while adding gentle broadcast warmth and vocal clarity).
  eqBands = {
    # 24 dB/oct high-pass to cut fan vibration, desk bumps, and plosives
    band0 = {
      type = "Hi-pass";
      mode = "BWC (BT)";
      slope = "x2";
      frequency = 85.0;
      q = 0.71;
      gain = 0.0;
      width = 4.0;
      solo = false;
      mute = false;
    };
    # Subtle low-mid warmth ("radio body")
    band1 = {
      type = "Bell";
      mode = "RLC (BT)";
      slope = "x1";
      frequency = 140.0;
      q = 1.2;
      gain = 1.5;
      width = 4.0;
      solo = false;
      mute = false;
    };
    # Cut classic boxy / roomy laptop mic mud
    band2 = {
      type = "Bell";
      mode = "RLC (BT)";
      slope = "x1";
      frequency = 320.0;
      q = 1.5;
      gain = -3.0;
      width = 4.0;
      solo = false;
      mute = false;
    };
    # Tame nasal / tinny midrange harshness
    band3 = {
      type = "Bell";
      mode = "RLC (BT)";
      slope = "x1";
      frequency = 1500.0;
      q = 1.8;
      gain = -1.5;
      width = 4.0;
      solo = false;
      mute = false;
    };
    # Vocal clarity / presence boost
    band4 = {
      type = "Bell";
      mode = "RLC (BT)";
      slope = "x1";
      frequency = 3800.0;
      q = 1.1;
      gain = 2.0;
      width = 4.0;
      solo = false;
      mute = false;
    };
    # Gentle low-pass to roll off top-end mic hiss/fizz
    band5 = {
      type = "Lo-pass";
      mode = "BWC (BT)";
      slope = "x1";
      frequency = 14000.0;
      q = 0.71;
      gain = 0.0;
      width = 4.0;
      solo = false;
      mute = false;
    };
  };

  mkCleanMicPreset = denoiserName: denoiserConfig: {
    input = {
      blocklist = [ ];
      plugins_order = [
        denoiserName
        "expander#0"
        "equalizer#0"
        "compressor#0"
        "deesser#0"
        "limiter#0"
      ];

      "${denoiserName}" = denoiserConfig;

      # Gentle downward expander to quiet pauses naturally without hard-gating words
      "expander#0" = {
        bypass = false;
        input-gain = 0.0;
        output-gain = 0.0;
        dry = -80.01;
        wet = 0.0;
        dry-wet-balance = 100.0;
        mode = "Downward";
        attack = 10.0;
        release = 200.0;
        release-threshold = -80.01;
        threshold = -45.0;
        hold = 50.0;
        ratio = 2.0;
        knee = -6.0;
        makeup = 0.0;
        stereo-split = false;
        hpf-mode = "12 dB/oct";
        hpf-frequency = 100.0;
        lpf-mode = "Off";
        lpf-frequency = 20000.0;
        sidechain = {
          type = "Internal";
          mode = "RMS";
          source = "Middle";
          stereo-split-source = "Left/Right";
          preamp = 0.0;
          reactivity = 10.0;
          lookahead = 5.0;
        };
        input-to-sidechain = -80.01;
        input-to-link = -80.01;
        sidechain-to-input = -80.01;
        sidechain-to-link = -80.01;
        link-to-input = -80.01;
        link-to-sidechain = -80.01;
      };

      "equalizer#0" = {
        bypass = false;
        input-gain = 0.0;
        output-gain = 0.0;
        mode = "IIR";
        decramp = "Off";
        split-channels = false;
        balance = 0.0;
        pitch-left = 0.0;
        pitch-right = 0.0;
        num-bands = 6;
        left = eqBands;
        right = eqBands;
      };

      # Broadcast-style speech leveling (moderate ratio to avoid pulling up room reverb)
      "compressor#0" = {
        bypass = false;
        input-gain = 0.0;
        output-gain = 0.0;
        dry = -80.01;
        wet = 0.0;
        dry-wet-balance = 100.0;
        mode = "Downward";
        attack = 10.0;
        release = 150.0;
        release-threshold = -80.01;
        threshold = -22.0;
        hold = 0.0;
        ratio = 3.5;
        knee = -6.0;
        makeup = 4.0;
        boost-threshold = -72.0;
        boost-amount = 6.0;
        stereo-split = false;
        hpf-mode = "12 dB/oct";
        hpf-frequency = 100.0;
        lpf-mode = "Off";
        lpf-frequency = 20000.0;
        sidechain = {
          type = "Feed-forward";
          mode = "RMS";
          source = "Middle";
          stereo-split-source = "Left/Right";
          preamp = 0.0;
          reactivity = 10.0;
          lookahead = 2.0;
        };
        input-to-sidechain = -80.01;
        input-to-link = -80.01;
        sidechain-to-input = -80.01;
        sidechain-to-link = -80.01;
        link-to-input = -80.01;
        link-to-sidechain = -80.01;
      };

      # Split-band de-esser to tame sharp S/SH sounds after compression + EQ
      "deesser#0" = {
        bypass = false;
        input-gain = 0.0;
        output-gain = 0.0;
        detection = "RMS";
        mode = "Split";
        threshold = -20.0;
        ratio = 3.0;
        laxity = 15;
        makeup = 0.0;
        f1-freq = 4500.0;
        f2-freq = 6500.0;
        f1-level = 0.0;
        f2-level = 6.0;
        f2-q = 1.5;
        sc-listen = false;
      };

      # Final brickwall safety limiter (gain-boost disabled so noise floor stays flat)
      "limiter#0" = {
        bypass = false;
        input-gain = 0.0;
        output-gain = 0.0;
        mode = "Herm Thin";
        oversampling = "None";
        dithering = "None";
        sidechain-type = "Internal";
        lookahead = 5.0;
        attack = 2.0;
        release = 20.0;
        threshold = -1.5;
        gain-boost = false;
        sidechain-preamp = 0.0;
        stereo-link = 100.0;
        alr = true;
        alr-attack = 5.0;
        alr-release = 50.0;
        alr-knee = 0.0;
        alr-knee-smooth = -5.0;
        input-to-sidechain = -80.01;
        input-to-link = -80.01;
        sidechain-to-input = -80.01;
        sidechain-to-link = -80.01;
        link-to-input = -80.01;
        link-to-sidechain = -80.01;
      };
    };
  };

  cleanMicPreset = mkCleanMicPreset "rnnoise#0" {
    bypass = false;
    input-gain = 0.0;
    output-gain = 0.0;
    model-name = "";
    use-standard-model = true;
    enable-vad = false;
    vad-thres = 50.0;
    release = 20.0;
    wet = 0.0;
  };

  cleanMicDeepFilterPreset = mkCleanMicPreset "deepfilternet#0" {
    bypass = false;
    input-gain = 0.0;
    output-gain = 0.0;
    model = "DeepFilterNet";
    mono-processing = false;
    attenuation-limit = 100.0;
    min-processing-threshold = -10.0;
    max-erb-processing-threshold = 30.0;
    max-df-processing-threshold = 20.0;
    min-processing-buffer = 0;
    post-filter-beta = 0.02;
  };

  sanitizePathPart = builtins.replaceStrings [ "/" ] [ "_" ];

  autoloadFiles = builtins.listToAttrs (
    map (entry: {
      name = "easyeffects/autoload/input/${sanitizePathPart entry.device}:${sanitizePathPart entry.deviceProfile}.json";
      value = {
        text = builtins.toJSON {
          inherit (entry) device;
          device-description = entry.deviceDescription;
          device-profile = entry.deviceProfile;
          preset-name = entry.presetName;
        };
      };
    }) cfg.inputAutoloads
  );
in
{
  options.custom.media.easyeffects = {
    enable = mkEnableOption "Enable easyeffects (equalizer)";

    service.enable = mkOption {
      type = types.bool;
      default = true;
      description = "Run EasyEffects in the background as a systemd user service";
    };

    inputAutoloads = mkOption {
      type = types.listOf (
        types.submodule {
          options = {
            device = mkOption {
              type = types.str;
              description = "PipeWire source node.name";
            };
            deviceDescription = mkOption {
              type = types.str;
              description = "PipeWire source node.description";
            };
            deviceProfile = mkOption {
              type = types.str;
              description = "PipeWire active input route description";
            };
            presetName = mkOption {
              type = types.str;
              description = "EasyEffects input preset name (without .json)";
            };
          };
        }
      );
      default = [
        {
          device = "alsa_input.pci-0000_05_00.6.analog-stereo";
          deviceDescription = "Ryzen HD Audio Controller Analog Stereo";
          deviceProfile = "Internal Microphone";
          presetName = "clean-mic";
        }
      ];
      description = "Input device autoload rules mapping microphones to EasyEffects presets";
    };
  };

  config = mkIf cfg.enable {
    environment.systemPackages = [
      pkgs.easyeffects
    ];

    systemd.user.services.easyeffects = mkIf cfg.service.enable {
      description = "EasyEffects Audio Processing Service";
      wantedBy = [ "graphical-session.target" ];
      partOf = [ "graphical-session.target" ];
      after = [
        "graphical-session.target"
        "pipewire.service"
        "wireplumber.service"
      ];
      serviceConfig = {
        ExecStart = "${lib.getExe pkgs.easyeffects} --service-mode --hide-window";
        Restart = "on-failure";
        RestartSec = "3s";
      };
    };

    custom.hjem.cfg.xdg.data.files = {
      "easyeffects/input/clean-mic.json".text = builtins.toJSON cleanMicPreset;
      "easyeffects/input/clean-mic-deepfilter.json".text = builtins.toJSON cleanMicDeepFilterPreset;
    }
    // autoloadFiles;
  };
}
