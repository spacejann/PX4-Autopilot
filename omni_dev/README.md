# omni-dev: omnidirectional quadrotor with gimballed rotors

This folder documents everything that the `omni-dev` branch adds on top of
upstream PX4. The vehicle is the dual-axes gimballed-rotor quadrotor from the
MASc thesis *Design, Modeling, and Control of an Omnidirectional Quadrotor
with Gimballed Rotors* (J. Cristobal, TMU, 2025), built on a Holybro X500 V2.

| Document | What it covers |
|---|---|
| [MODELS.md](MODELS.md) | How the Gazebo models are built: geometry, masses, inertias, joints, servos, rotors, and the values that are still estimates |
| [UPSTREAM_SYNC.md](UPSTREAM_SYNC.md) | How to pull new PX4 releases into the fork without touching upstream |
| [CHANGELOG.md](CHANGELOG.md) | Every change made on omni-dev, by date and file |

![Vehicle on the X500 V2 frame CAD](img/omni_dat_x500v2.png)

## Quick start

```bash
source ~/px4-spacejann/sitl_env.sh       # venv, OpenCV 4 path, ulimit
make px4_sitl gz_omni_dat                 # dual-axes tilt, 4 motors + 8 servos
make px4_sitl gz_omni_sat                 # single-axis mode, 4 motors + 4 servos
```

Open QGroundControl first, or add `HEADLESS=1` to skip the Gazebo window.

Setting up a new machine (macOS, Ubuntu 24.04, or Windows via WSL2) is covered
step by step in `docs/setup/` of `spacejann/px4_ros2_omni` (private), with
install scripts. On Ubuntu no environment script is needed: after PX4's
`Tools/setup/ubuntu.sh`, the `make` commands above work as is.
From the `pxh>` shell, `commander takeoff` and `commander land` work too.

| make target | Airframe (SYS_AUTOSTART) | Gazebo model | Servos driven |
|---|---|---|---|
| `gz_omni_dat` | `22001_gz_omni_dat` | `omni_dat` | 8: eta 1-4, beta 1-4 |
| `gz_omni_sat` | `22000_gz_omni_sat` | `omni_sat` | 4: eta 1-4 (beta locked at 0) |

There is no separate CAD for the single-axis design, so `omni_sat` is the same
DAT hardware (same parts, same 2.465 kg) with the lateral (beta) axis locked.
It is a mode of the DAT vehicle, not the original 55 g SAT gimbal.

### What flies today

Both airframes use PX4's stock multicopter allocator (`CA_AIRFRAME 0`), so the
rotors stay upright in normal flight and the vehicle flies as an X quad. Both
take off, hold 2.5 m at 0.65 throttle and land in SITL (tested 2026-12-06).

The servos are mapped to PX4 servo functions `Servo 1..8` (201-208). Anything
that publishes `actuator_servos` drives them:

- `actuator_test set -f 201 -v 0.5 -t 3` (disarmed): servo 1 to +22.5 deg
- offboard direct actuator control (`ActuatorMotors` + `ActuatorServos` over uXRCE-DDS)
- a custom omnidirectional allocator (thesis Ch. 5). It is not ported to omni-dev yet.

Servo mapping, identical in hardware and simulation:

| PX4 output | Function | Gazebo topic | Joint | Angle |
|---|---|---|---|---|
| Servo 1-4 | 201-204 | `/model/<name>/servo_0..3` | `ring_i_eta_joint` | eta_i, tilt about the arm axis |
| Servo 5-8 | 205-208 | `/model/<name>/servo_4..7` | `sphere_i_beta_joint` | beta_i, tilt about the lateral axis |

-1..+1 maps to -45..+45 deg (`SIM_GZ_SV_MINA/MAXA`, same as `CA_SV_TL{i}_MINA/MAXA`
on the prototype). Positive angles follow thesis eq. 4.8.

Known quirk: after `actuator_test` on a servo, PX4's gz bridge stops sending
servo values, so that joint stays at the last test angle until you restart the sim.

## Repositories and branches

| Repo | Your fork | Branch | Upstream (fetch only) |
|---|---|---|---|
| PX4-Autopilot | github.com/spacejann/PX4-Autopilot | `omni-dev` | PX4/PX4-Autopilot |
| PX4-gazebo-models (submodule `Tools/simulation/gz`) | github.com/spacejann/PX4-gazebo-models | `omni-dev` | PX4/PX4-gazebo-models |

Upstream is never modified. In both local clones the `upstream` remote's push
URL is set to `DISABLED_do_not_push_to_upstream`, so a push there fails by
design. `.gitmodules` points the gz submodule at your models fork, branch
`omni-dev`.

## Files added or changed

PX4-Autopilot (`omni-dev`):

```
ROMFS/px4fmu_common/init.d-posix/airframes/22000_gz_omni_sat   new airframe
ROMFS/px4fmu_common/init.d-posix/airframes/22001_gz_omni_dat   new airframe
ROMFS/px4fmu_common/init.d-posix/airframes/CMakeLists.txt      registers both (custom range 22000-22999)
.gitmodules                                                    gz submodule -> spacejann fork, omni-dev
Tools/simulation/gz                                            submodule pointer
omni_dev/                                                      these docs and the sync script
```

No flight-control C/C++ code is changed.

PX4-gazebo-models (`omni-dev`):

```
tools/omni_quad/generate_omni_quad.py   builds both models; all parameters live here
tools/omni_quad/x500_step_to_mesh.py    converts Holybro's X500 V2 STEP into the frame mesh + part data
models/omni_dat/                        model.sdf, model.config, meshes/ (3 gimbal STLs, X500 V2 frame STL + JSON)
models/omni_sat/                        model.sdf, model.config (uses omni_dat meshes)
```

`model.sdf` files are generated. Edit the parameters in the script, then run:

```bash
python3 Tools/simulation/gz/tools/omni_quad/generate_omni_quad.py
```

## Still open

- Port the omnidirectional control allocator (thesis Ch. 5) into PX4. This changes PX4 code, so it waits for a go-ahead.
- Rotor platform (Fig 3.2.4) has no CAD yet, so it is modelled as a 4 mm disc.
