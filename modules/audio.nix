{ config, pkgs, ... }:

{
  #audio servies
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    # JACK API through PipeWire, for Reaper and other audio software; works alongside normal apps
    jack.enable = true;
    wireplumber.enable = true;
   };

  security.rtkit.enable = true;

  # Realtime priority and locked memory for members of the "audio" group (see user.nix), so DAWs
  # like Reaper can run their audio threads without dropouts.
  security.pam.loginLimits = [
    { domain = "@audio"; item = "rtprio"; type = "-"; value = "95"; }
    { domain = "@audio"; item = "memlock"; type = "-"; value = "unlimited"; }
    { domain = "@audio"; item = "nice"; type = "-"; value = "-19"; }
  ];
}
