{ ... }:
{
  # OpenTabletDriver for my drawing tablet (needs uinput; the kernel's own tablet drivers are
  # blacklisted so they don't grab the device first)
  boot.kernelModules = [ "uinput" ];
  hardware.opentabletdriver.enable = true;
  hardware.opentabletdriver.daemon.enable = true;
  hardware.opentabletdriver.blacklistedKernelModules = [
    "hid_uclogic"
    "wacom"
  ];
}
