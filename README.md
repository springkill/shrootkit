# ShrootKit

ShrootKit is a collection of installation recipes for [Shroot](https://github.com/mekhontsev/shroot).
Shroot runs the ARM64 Linux environment. ShrootKit selects the image, installs
packages and can set up a desktop. For example, you can install a minimal
Alpine shell or Debian with Xfce, then manage either with the same `shroot` CLI.

## Quick start

Start in the **host console** where you want the environment to live:

- **Termux or ARM64 Linux:** install Shroot [in Termux](https://github.com/mekhontsev/shroot#install-in-termux) or [on Linux](https://github.com/mekhontsev/shroot#install-on-arm64-linux). The installer also uses `curl` for downloads.
- **[MagicDesk](https://github.com/mekhontsev/magicdesk):** open a **User** or **Shell** console. Each has its own Shroot library.

New installations need a Shroot CLI with `shroot --probe` (1.1.6 or newer).
The probe runs before any image download. Resume uses the existing environment.
The default locale and time zone come from the host; use `keep` to retain the guest settings.

```sh
curl -fL --proto '=https' -o ~/shrootkit https://github.com/mekhontsev/shrootkit/releases/latest/download/shrootkit &&
    sh ~/shrootkit
```

The installer asks which distribution and packages to prepare. Download it
before running it so it can read your answers from the terminal.
Use `sh ~/shrootkit --list` to see which desktops each recipe offers.

## Example: Alpine

To skip the prompts, give the installer a name and a profile. This creates a
console-only Alpine environment named `work` and opens a shell in it:

```sh
sh ~/shrootkit --yes --distro alpine --name work --gui none &&
    shroot login work
```

Type `exit` to return to the host. To add Xfce to the same installation:

```sh
sh ~/shrootkit --name work --resume --gui xfce
```

Use `--resume` without `--gui` to continue interrupted package setup without
changing the chosen desktop. Run it from the same host and library; it does
not download the base image again. `shroot --print-library` shows the library
for the current console.

For package, DNS, account and graphics options, run `sh ~/shrootkit --help`.
For display and audio in MagicDesk, see [Linux in MagicDesk](https://github.com/mekhontsev/magicdesk/blob/develop/docs/shroot.md).

## Graphics profiles

On supported Adreno devices, `--gpu turnip` builds a private Mesa stack.
OpenGL applications use Zink over Vulkan. The profile selects its own GLX
provider so a program that searches system libraries first still loads the
matching Mesa driver. An explicit GLX vendor override takes precedence.

On Wayland, Vulkan and Zink prefer DMA-BUF. If the compositor does not offer
`linux-dmabuf` v3 or newer, they can present GPU-rendered frames through
`wl_shm` instead. To rebuild an existing Turnip installation with a new
Mesa patch, run `sh ~/shrootkit --name work --resume --gpu turnip` using
your environment name and the updated installer.

Use `--resume --gpu keep` to refresh the launch profile without changing the
renderer. This reuses the installed private Mesa build. NixOS manages graphics
through its system generations instead. Start a new session to pick up the
profile; running applications keep their loaded libraries.

### Flatpak and Snap

Inside the guest, `magicdesk-flatpak-gl` prepares the local Flatpak GL extension.
It keeps a working driver, checking it again when a runtime changes. If a new
driver is needed, it tries the selected Mesa build and then completed SDK builds
of the same recipe. All runtimes sharing the extension must load the driver.
Reusing a verified build does not require its compiler, SDK or source tree.

Only `magicdesk-flatpak-gl --build-sdk` can compile a separate driver, using
the retained sources and a matching installed Flatpak SDK. Run it as the
owner of the Flatpak installation. Desktop startup and Flatpak triggers never
compile Mesa or install an SDK.

For Snap, run `magicdesk-snap-gpu` as guest root with snapd running. It reuses
matching installed or cached content. Creating a new package requires
Bubblewrap and squashfs-tools. Use `--build-only` to prepare the package
without installing it or changing connections.

## Boot system services

A normal `shroot login` starts a shell, not the distribution's services.
To boot an idle environment that has systemd, OpenRC or runit installed,
open a terminal on the host (including Termux):

```sh
shroot login work --user 0:0 --network routed
```

Run `exec shrootkit-init` **inside Linux** as guest root, not Android root.
Shut down from inside the guest with its init system's shutdown command.
Use `--resume` in the host console to update the helper in an existing installation.

## Desktops on several displays

On Ubuntu 26.04 with GPU acceleration, the private Plasma Wayland compositor
(KWin 6.6) implements MagicDesk's `magicdesk_desktop_outputs_v1` protocol. The
host announces the outputs of the nested desktop while it runs: KWin opens one
host window per output, adds or removes outputs as the host's displays connect
or disconnect, and places them where the host arranges them. Each output uses
the scale of the host display that shows it, and Plasma's display settings report
that scale. A scale chosen there goes to MagicDesk, which keeps it for that
display and applies it to every later Linux desktop shown there. While the desktop spans several outputs, KWin keeps the host pointer
captured and moves its own cursor between them; right Ctrl releases and takes
the pointer again. MagicDesk's Plasma sessions turn off KWin's edge barrier, so
the pointer and a dragged window cross between outputs without stopping; a
system or user `kwinrc` setting still takes precedence. Other compositors and KWin builds open one window. Run **Continue
setup** (`--resume`) to rebuild the compositor of an existing installation.

On systemd, early `systemd-sysusers` diagnostics go to the console or, for
a session without a terminal, to `/run/systemd-sysusers.log` until shutdown.
Loading kernel modules and crediting the kernel entropy pool belong to the
host. Their services, including `haveged`, are skipped in containers, not
disabled for a native boot.

## Installer front ends

ShrootKit releases use `major.minor.patch`, independently of Shroot,
MagicDesk and the catalog format below.

`sh shrootkit --list-json` reads the recipe catalog without a Shroot installation.
Check `format` (currently `1`) before using the distribution IDs, GUI choices and
new-install defaults. `supportsPackageOptions` covers custom fonts, extra packages
and package-cache settings, not graphics or account creation.

Run `sh shrootkit --events --yes ...` with separate stdout and stderr. Stdout
contains only newline-delimited records; the install log and prompts go to
stderr. A terminal may display both streams together. Stages can repeat or be
skipped; they are not percentages. For example:

```text
@@shrootkit stage packages
@@shrootkit result failed stage=packages status=23 retained=yes resume=yes
```

The last record is `result ok`, `result cancelled` (stopped before installation),
or `result failed` with the original exit status. On failure, `retained=yes`
means the installer identified or published the environment; `no` means this
run did not publish one, and `unknown` means its presence was not established.
Offer `--resume` only for `resume=yes`, not merely because the environment
exists. Require both `result ok` and exit status zero for success. If the
process is killed or the stream is lost, there may be no final record.

## Testing recipes

From a checkout, run:

```sh
python3 -m unittest discover -s tests
```

The tests exercise the installer and the scripts it runs inside the guest,
without installing a distribution.

For live Wayland presentation, run `sh tests/mesa_wayland.sh` inside a
Turnip guest with its graphics profile active, Weston 14+, `wayland-info`
and `vkcube` with Wayland support. It runs a Vulkan client inside a Zink
desktop whose parent accepts only shared-memory buffers. No Android window
or external monitor is needed.

License: [GPL-3.0-only](LICENSE).
