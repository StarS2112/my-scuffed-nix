"""eac-update: bump the pinned CachyOS EAC packages (kernel, signed systemd-boot, EAC CA).

usage: eac-update [--check] [REPO]      (REPO defaults to ~/nixos-config)

Looks up the newest versions on CachyOS's mirror, downloads them, checks that the kernel and
systemd-boot are signed by the CachyOS EAC CA, refuses if the CA itself changed (that needs a new
BIOS db entry first), re-extracts kernel-config, writes pins.json and test-builds the system
without switching. If anything fails, pins.json and kernel-config are put back as they were.
Then: rebuild, reboot, `eac-boot status`.
"""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import urllib.parse
import zlib

MIRROR = "https://mirror.cachyos.org/repo/x86_64/cachyos"
ARCHIVE = "https://archive.cachyos.org/archive/cachyos"
HOST = os.environ.get("EAC_UPDATE_HOST", "nixos")


def die(msg):
    print(f"eac-update: {msg}", file=sys.stderr)
    sys.exit(1)


def vkey(v):
    return [int(p) if p.isdigit() else p for p in re.split(r"(\d+)", v)]


def run(cmd, **kw):
    return subprocess.run(cmd, check=True, text=True, capture_output=True, **kw).stdout


def prefetch(fname):
    """Download into the Nix store (mirror, else archive); returns (hash, store path)."""
    last = None
    for base in (MIRROR, ARCHIVE):
        r = subprocess.run(["nix", "store", "prefetch-file", "--json", f"{base}/{fname}"],
                           text=True, capture_output=True)
        if r.returncode == 0:
            d = json.loads(r.stdout)
            return d["hash"], d["storePath"]
        last = r.stderr.strip().splitlines()[-1:] or [""]
    die(f"could not download {fname}: {last[0]}")


def unpack(store_path, dest):
    os.makedirs(dest, exist_ok=True)
    run(["tar", "--zstd", "-xf", store_path, "-C", dest])
    return dest


def extract_ikconfig(vmlinuz):
    """The kernel's own .config (CONFIG_IKCONFIG), from inside the zstd-compressed bzImage."""
    img = open(vmlinuz, "rb").read()
    magic = b"\x28\xb5\x2f\xfd"
    i = img.find(magic)
    while i != -1:
        r = subprocess.run(["zstd", "-dc", "-q"], input=img[i:], capture_output=True)
        j = r.stdout.find(b"IKCFG_ST\x1f\x8b\x08")
        if j != -1:
            return zlib.decompressobj(16 + zlib.MAX_WBITS).decompress(r.stdout[j + 8:]).decode()
        i = img.find(magic, i + 1)
    die(f"no embedded kernel config found in {vmlinuz}")


def main():
    args = [a for a in sys.argv[1:]]
    check_only = "--check" in args
    args = [a for a in args if a != "--check"]
    repo = os.path.abspath(os.path.expanduser(args[0] if args else "~/nixos-config"))
    eac = os.path.join(repo, "modules", "eac")
    pins_path = os.path.join(eac, "pins.json")
    cfg_path = os.path.join(eac, "kernel-config")
    if not os.path.isfile(pins_path):
        die(f"{pins_path} not found (pass the repo path as an argument)")
    pins = json.load(open(pins_path))

    # --- what the mirror has now
    # (curl: the mirror answers 403 to Python's default client)
    r = subprocess.run(["curl", "-fsSL", "--max-time", "60", MIRROR + "/"], text=True, capture_output=True)
    if r.returncode != 0:
        die(f"could not read the CachyOS mirror: {r.stderr.strip()}")
    html = r.stdout
    files = {urllib.parse.unquote(f) for f in re.findall(r'href="([^"]+\.pkg\.tar\.zst)"', html)}

    def newest(pattern):
        found = [m.groups() for f in files if (m := re.fullmatch(pattern, f))]
        return max(found, key=lambda g: vkey("-".join(g))) if found else None

    k = newest(r"linux-cachyos-eac-([0-9][^-]*)-([0-9]+)-x86_64\.pkg\.tar\.zst")
    s = newest(r"systemd-boot-cachyos-signed-(.+)-x86_64\.pkg\.tar\.zst")
    c = newest(r"cachyos-eac-signing-key-(.+)-any\.pkg\.tar\.zst")
    if not (k and s and c):
        die("could not find the EAC packages on the CachyOS mirror")

    cur = {
        "kernel": f'{pins["kernel"]["pkgver"]}-{pins["kernel"]["pkgrel"]}',
        "systemdBoot": pins["systemdBoot"]["version"],
        "signingKey": pins["signingKey"]["version"],
    }
    new = {"kernel": f"{k[0]}-{k[1]}", "systemdBoot": s[0], "signingKey": c[0]}
    for name in cur:
        mark = "  (newer available)" if cur[name] != new[name] else ""
        print(f"{name:12} pinned {cur[name]:14} mirror {new[name]}{mark}")
    if cur == new:
        print("Everything is up to date.")
        return
    if check_only:
        print("Run eac-update (without --check) to update.")
        return

    tmp = tempfile.mkdtemp(prefix="eac-update.")
    backup = {p: open(p).read() for p in (pins_path, cfg_path)}
    try:
        # --- download (current CA too, to compare)
        print("Downloading...")
        kernel_file = f"linux-cachyos-eac-{new['kernel']}-x86_64.pkg.tar.zst"
        sd_file = f"systemd-boot-cachyos-signed-{new['systemdBoot']}-x86_64.pkg.tar.zst"
        key_file = f"cachyos-eac-signing-key-{new['signingKey']}-any.pkg.tar.zst"
        old_key_file = f"cachyos-eac-signing-key-{cur['signingKey']}-any.pkg.tar.zst"
        k_hash, k_path = prefetch(kernel_file)
        s_hash, s_path = prefetch(sd_file)
        c_hash, c_path = prefetch(key_file)
        _, oc_path = prefetch(old_key_file)

        kdir = unpack(k_path, os.path.join(tmp, "kernel"))
        sdir = unpack(s_path, os.path.join(tmp, "sdboot"))
        cdir = unpack(c_path, os.path.join(tmp, "key"))
        odir = unpack(oc_path, os.path.join(tmp, "oldkey"))

        # --- the CA must be the one already in the firmware's db
        der = "usr/share/cachyos-eac/cachyos-eac-ca.der"
        if open(os.path.join(cdir, der), "rb").read() != open(os.path.join(odir, der), "rb").read():
            die("CachyOS changed its EAC CA certificate. The new one must be appended to the BIOS db\n"
                "first (see modules/eac/README.md), otherwise the new kernel won't boot with Secure\n"
                "Boot on. Nothing was changed.")
        ca = os.path.join(cdir, "usr/share/cachyos-eac/cachyos-eac-ca.crt")

        # --- signatures
        moddir = f"{k[0]}-{k[1]}-cachyos-eac"
        vmlinuz = os.path.join(kdir, "usr/lib/modules", moddir, "vmlinuz")
        sdboot = os.path.join(sdir, "usr/lib/systemd/boot/efi/systemd-bootx64.efi.signed")
        for f in (vmlinuz, sdboot):
            if not os.path.isfile(f):
                die(f"unexpected package layout, missing {os.path.relpath(f, tmp)}")
            if subprocess.run(["sbverify", "--cert", ca, f], capture_output=True).returncode != 0:
                die(f"{os.path.relpath(f, tmp)} is NOT signed by the CachyOS EAC CA. Nothing was changed.")
        print("Signatures OK (kernel and systemd-boot signed by the CachyOS EAC CA).")

        # --- write pins + kernel-config
        config = extract_ikconfig(vmlinuz)
        pins["kernel"] = {"pkgver": k[0], "pkgrel": k[1], "hash": k_hash}
        pins["systemdBoot"] = {"version": s[0], "hash": s_hash}
        pins["signingKey"] = {"version": c[0], "hash": c_hash}
        with open(pins_path, "w") as fh:
            json.dump(pins, fh, indent=2)
            fh.write("\n")
        with open(cfg_path, "w") as fh:
            fh.write(config)

        # --- test build (no switch)
        print(f"Test-building nixosConfigurations.{HOST} ...")
        r = subprocess.run(["nix", "build", "--no-link", "--print-out-paths",
                            f"{repo}#nixosConfigurations.{HOST}.config.system.build.toplevel"],
                           text=True, capture_output=True)
        if r.returncode != 0:
            print(r.stderr[-3000:], file=sys.stderr)
            raise RuntimeError("test build failed")
    except BaseException as e:
        for p, content in backup.items():
            with open(p, "w") as fh:
                fh.write(content)
        if isinstance(e, SystemExit):
            raise
        die(f"{e}; pins.json and kernel-config restored.")
    finally:
        shutil.rmtree(tmp, ignore_errors=True)

    print(f"\nUpdated: kernel {cur['kernel']} -> {new['kernel']}, systemd-boot "
          f"{cur['systemdBoot']} -> {new['systemdBoot']}, CA package {cur['signingKey']} -> {new['signingKey']}.")
    print("Next: rebuild, reboot, then `eac-boot status`. To undo before rebuilding:\n"
          f"  git -C {repo} checkout -- modules/eac/pins.json modules/eac/kernel-config")


if __name__ == "__main__":
    main()
