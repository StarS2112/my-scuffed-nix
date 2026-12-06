{ pkgs, ... }:
{
  # Lets my mouse's (373b:1085) configuration software talk to it without root
  services.udev.packages = [
    (pkgs.writeTextFile {
      name = "mouse-hidraw-udev-rules";
      destination = "/etc/udev/rules.d/70-mouse-hidraw.rules";
      text = ''
        KERNEL=="hidraw*", SUBSYSTEM=="hidraw", ATTRS{idVendor}=="373b", ATTRS{idProduct}=="1085", TAG+="uaccess"
      '';
    })
  ];
}
