---
name: supergfxctl
description: Use when user interacts with GPU modes on ASUS ROG G14/G15 or any supergfxctl/asusctl-managed laptop, touches supergfxctl/asusctl, switches Integrated/Hybrid/MUX, changes performance profiles, or debugs s2idle freezes, or runs Vulkan/ROCm/Ollama on selected GPU.
---

# supergfxctl + asusctl (ASUS ROG G14 GA402RJ - linux-g14)

> **Distinction:** `supergfxctl`/`supergfxd` = GPU multiplexer (modes, PCI rescan, Vulkan ICD). `asusctl`/`asusd` = platform (profiles, fan curves, Aura/Anime, battery). This G14 uses `supergfxctl 5.2.7` + `asusctl 6.3.7` (`plasmalogin` display-manager).

## Hardware context (this laptop)

- ASUS ROG Zephyrus G14 GA402RJ, BIOS GA402RJ.319, `linux-g14 7.1.4-arch1-1`, KDE Plasma Wayland (`plasmalogin`/`kwin_wayland` on `tty2`).
- AMD Ryzen 9 6900HS (8C/16T) + **iGPU Radeon 680M 0x1681 REMBRANDT** (`07:00.0`, `dri/card2`, `renderD129`, 12CU 2400MHz, 512MB carveout + ~7.9GiB shared) + **dGPU RX 6700S 0x73EF NAVI23 DIMGREY_CAVEFISH** (`03:00.0` via `01:00.0->02:00.0` PCIe switch, 28CU 2435MHz, 8192MB GDDR6, `dri/card0`, `renderD128`, `gfx1032`).
- No S3 - only `s2idle`. s2idle firmware re-enables dGPU on battery wake even in `Integrated`, which caused repeated freezes (`~/documents/projects/sleep-issue/README.md`).

## Modes (`supergfxctl -s`)

| Mode | What it does | Bus state | When to use |
|---|---|---|---|
| `Integrated` | dGPU driver `rmmod`, PCI `remove` via `/sys/bus/pci/slots/1/power`, `amdgpu` unbound | `lspci` no `03:00.x`, only `07:00.0` | Stable default, battery, avoids s2idle race. Documented freeze source. |
| `Hybrid` | Both GPUs on bus, `amdgpu` bound, `runtime PM Auto` (`BOCO`) | `lspci` shows both, `dri/card0`+`card2`, `supergfxctl -S: suspended` idle -> `active` on Vulkan/ROCm wake (`PSP is resuming...`) | Testing LLMs on either GPU, Vulkan/ROCm. Current `/etc/supergfxd.conf` mode. |
| `AsusMuxDgpu` | MUX switches display to dGPU, `iGPU` disabled | `card0` only, reboot | External display / dGPU-only, not needed for compute. |
| `Vfio` | `vfio-pci` bind for passthrough | dGPU hidden from `amdgpu` | VM passthrough only. Used transiently by `force-igpu` hook. |

Supporting: `Recommended` = follows mode policy; `AsusMuxDgpu` is MUX variant.

## Core commands

```bash
supergfxctl -g              # current mode
supergfxctl -s              # supported modes
supergfxctl -S              # power status: active / suspended / off
supergfxctl -V              # dGPU vendor: AMD
supergfxctl -p; supergfxctl -P # pending action/mode (after -m before logout)
supergfxctl -m Hybrid       # request switch (needs logout/TTY, see below)
supergfxctl --help; supergfxd --version # 5.2.7

cat /etc/supergfxd.conf     # persisted mode json: mode, vfio_enable, always_reboot, hotplug_type
systemctl status supergfxd  # daemon
systemctl status plasmalogin # display-manager alias (this machine: plasmalogin.service)
rocm-smi --showproductname; rocm-smi --showmeminfo vram
vulkaninfo --summary | grep -E "GPU|deviceName"; # GPU0 680M, GPU1 6700S (RADV)
cat /sys/bus/pci/devices/0000:03:00.0/power/runtime_status # active/suspended
ls /sys/class/drm/           # card0=6700S, card2=680M in Hybrid
```

## Safe switch procedure (critical for this machine)

**Do NOT `supergfxctl -m` from inside Plasma/terminal emulator** - it calls `StopDisplayManager` (`systemctl Stop/Start display-manager.service`) and rescans PCI (`do_rescan: Rescanning PCI bus`), which freezes the compositor (`kwin_wayland: Pageflip timed out`, `Fence fallback timer expired on ring gfx_0.0.0`) if a session is active.

1. Save work.
2. Logout to `plasmalogin` greeter **or** switch to TTY `Ctrl+Alt+F3`:
   ```bash
   loginctl list-sessions # should show only greeter c1 or TTY session
   ```
3. From TTY/greeter VT:
   ```bash
   supergfxctl -m Hybrid        # or Integrated / AsusMuxDgpu
   # If supergfxd reports WaitLogout FDO error: loginctl terminate-user patryk, sleep 3, retry
   ```
4. Either `systemctl reboot` (cleanest, required for `AsusMuxDgpu` and after s2idle races) or let `supergfxd` restart `plasmalogin` and re-login. If screen stays black >5s after `Hybrid` rescan, `chvt 2` / `loginctl activate 2` to return to `tty2`; if still frozen check `journalctl -b -u supergfxd`.

Config: `/etc/supergfxd.conf:always_reboot=false` (set true to force reboot on every switch), `logout_timeout_s=180`.

## Sleep hook (must not be changed without reading docs)

`/usr/lib/systemd/system-sleep/force-igpu` (current: debounced, `sleep 2` pre/post settle):

- `pre suspend 2s` + `post resume 2s` settle lets `680M` rings + `kwin_wayland` stabilize.
- **Only** does `Vfio->Integrated` dance after `hibernate` (`[[ $2 == hibernate ]] || exit 0`). Previous version did it after every `s2idle` resume (`+4s Switching gfx mode to Vfio`, `GPU posting now...`, BAR reassignment) while kwin was compositing on `680M` -> `Fence fallback`/`Pageflip timed out` freeze every battery wake (`~/documents/projects/sleep-issue` log 2026-08-24 09:44). Backup `force-igpu.orig-20260824` must stay `0644` (not `0755` executable) or it fires again.

Verify after wake:
```bash
journalctl -b 0 | grep -E 'Fence fallback|Pageflip timed out|Graphics mode changed'
lspci | grep -i vga  # Integrated: only 07:00.0; Hybrid: both
supergfxctl -g
```

## Vulkan / ROCm / Ollama selection (Hybrid, no mode change)

Hybrid keeps both GPUs `suspended`; waking is normal `runtime PM` (`suspended->active`), not a mode switch.

- Vulkan: `vulkaninfo` always shows both via `libvulkan_radeon.so` (`radeon_icd.json`). Ollama-Vulkan (`ollama-vulkan 0.33.2`, `6.84MiB`) discovers both as `Vulkan0`/`Vulkan1`.
  - Default `OLLAMA_IGPU_ENABLE` unset: drops `680M` (`dropping integrated GPU`), only `6700S 8.0GiB` used.
  - `OLLAMA_IGPU_ENABLE=1`: both visible (`total 15.9GiB`). Select via `GGML_VK_VISIBLE_DEVICES=0` (680M) / `1` (6700S) or let scheduler pick. Restart `ollama serve` after changing (`pkill ollama; OLLAMA_IGPU_ENABLE=1 ollama serve`).
  - Don't set `HSA_OVERRIDE_GFX_VERSION=10.3.0` with Vulkan - causes `user overrode visible devices` warning.

- ROCm: `rocminfo` HSA nodes: `Node1 gfx1030 680M 12CU`, `Node2 gfx1030 6700S 28CU` (`rocm_agent_enumerator: gfx1030` compat). `rocm-smi` shows `N/A` clocks when `suspended`. Needs `ollama-rocm 975MiB/3GiB` (`hipblas`). Same suspend/active wake.

- Check before LLM bench:
  ```bash
  cat /sys/bus/pci/devices/0000:03:00.0/gpu_busy_percent
  cat /sys/bus/pci/devices/0000:03:00.0/mem_info_vram_used
  ```

## Example: test LLM on each GPU without changing mode (Hybrid)

```bash
# pane 1: dGPU (default)
pkill ollama; ollama serve & # OLLAMA_IGPU_ENABLE unset -> 6700S
ollama pull qwen3:0.6b && ollama run qwen3:0.6b --verbose "prompt" # 29/29 layers offload to Vulkan0 6700S

# pane 2: iGPU
pkill ollama; OLLAMA_IGPU_ENABLE=1 GGML_VK_VISIBLE_DEVICES=0 ollama serve &
ollama run qwen3:0.6b --verbose "prompt" # KV on 680M

# pane 3: CPU fallback (no GPU)
pkill ollama; OLLAMA_VULKAN=false ollama serve &
```

Send commands to open tmux panes via `tmux send-keys -t 0:1 "cmd" C-m` and capture with `tmux capture-pane -p`.

## asusctl (platform) - not GPU mode

`asusctl` does not switch GPUs; use for profiles, firmware, LEDs on this `GA402RJ`:

```bash
asusctl info                 # v6.3.7 Product family: ROG Zephyrus G14 Board: GA402RJ
asusctl profile list         # Quiet / Balanced / Performance
asusctl profile get          # Active profile: Quiet (+ AC/Battery profile)
asusctl profile set Balanced # set (applies via platform_profile / amd_pstate)
asusctl profile next         # cycle
asusctl fan-curve --help     # per-profile fan curves (asusd)
asusctl armoury list/get/set # firmware attrs (see armoury --help)
asusctl aura --help          # Aura LED: aura power / effect
asusctl leds                 # keyboard brightness
asusctl battery limit 80     # charge limit 20-100, info, oneshot
asusctl backlight            # screenpad brightness/gamma
asusd --version; systemctl status asusd # daemon 6.3.7 (asusd-user for tray)
cat /sys/class/power_supply/BAT0/charge_control_end_threshold # 100 current
```

- Profiles map to `platform_profile` + `amd_pstate` (`powerprofilesctl: performance/balanced/power-saver` mirrors `asusctl profile`).
- Fan curves stored per-profile; change via `asusctl fan-curve` or `rog-control-center` GUI.
- Battery health: `asusctl battery limit 80` recommended for stationary use.

## Troubleshooting

- Freeze after switch: `journalctl -u supergfxd --no-pager | tail -100` shows `StopDisplayManager/RescanPci/LoadGpuDrivers`, `journalctl -b 0 -k | grep amdgpu` shows `Fence fallback`/`Pageflip timed out` if hook raced. Hard reset needed; check `journalctl --list-boots` gap.
- `rocm-smi: WARNING ... low-power state` = expected `suspended` in Hybrid, not error.
- `ERROR loader ... libGLX_nvidia.so.0` from `vulkaninfo` without `DISPLAY` = ignore, nvidia ICD inactive (`nvidia_icd.json_inactive` moved by `supergfxd` when mode != Hybrid).
- `HSA_OVERRIDE_GFX_VERSION` leftover in `env` breaks ROCm enumeration to `gfx1030` fallback - unset for Vulkan.
- `asusctl` vs `supergfxctl` confusion: `asusctl profile get` = CPU/power, `supergfxctl -g` = GPU mode; both daemons must run (`supergfxd`, `asusd`).
