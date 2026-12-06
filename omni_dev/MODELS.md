# Gazebo models: how they are built

Both models are written by
`Tools/simulation/gz/tools/omni_quad/generate_omni_quad.py`. Every number below
comes from the `P` dictionary in that script, where each entry also names its
source. Values marked **estimate** are not in the thesis or the CAD files.

## 1. Sources

| Source | Used for |
|---|---|
| DAT CAD parts from Jann (`models/omni_dat/meshes/`) | Gimbal geometry, where the gimbal sits on the arm, visuals, part inertias |
| Thesis tables 3.1/3.2 (bill of materials) | All masses |
| Thesis sec. 3.2.2, 6.2.2.1 | Tilt ranges, ±45 deg on both axes |
| Thesis sec. 3.3 | Servo SV-1232MG: 23 g, 0.49 N m, 20.94 rad/s |
| Thesis Fig. 6.8 (wind-tunnel test) | Rotor thrust and torque coefficients |
| Thesis eq. 4.6, 4.8 | Rotor frames, tilt sign conventions |
| Holybro X500 V2 frame STEP (from Holybro, `meshes/x500v2_frame.stl`) | Frame visual, arm tube length, frame mass distribution and inertia, payload mounting points, collisions |
| PX4 `x500_base` model | IMU/mag/baro/GPS sensor blocks, propeller mesh |

## 2. Frames and conventions

- The model frame is FLU (x forward, y left, z up), like every Gazebo model.
  PX4 handles the FRD/NED conversion in the gz bridge.
- Rotor i frame `R_i = Rz(psi_i)` has x_R along the arm (outward), y_R lateral and z_R up.
  `psi = 315, 135, 45, 225 deg` for rotors 1-4, which matches PX4 motor order
  (front-right, rear-left, front-left, rear-right). Rotors 1-2 spin CCW and 3-4 spin CW.
- Thrust of rotor i in R_i (thesis eq. 4.8):
  `f = T [-sin(beta), cos(beta) sin(eta), cos(beta) cos(eta)]`
  - eta: the ring rotates about the arm (longitudinal) axis.
  - beta: the sphere rotates about the lateral axis, inside the ring.
  - Joint axes are `-x_R` (eta) and `-y_R` (beta). With these, a positive servo
    command gives the thesis' positive angle. The ring is the outer gimbal and
    carries the sphere, so `f = Rx(-eta) Ry(-beta) z`.

## 3. Gimbal geometry from the CAD

The three STL files are in millimetres. In each part's frame, x is lateral, y
points outward along the arm, and z is up.

| Part | File | Volume | Moves with | Key features measured |
|---|---|---|---|---|
| Base clamp (Fig 3.2.1) | `clamp_square_3_v22.stl` | 125.7 cm³ | arm (fixed) | arm bore Ø16 mm on axis x=0, z=-60 mm, bore ends at y=-45 mm. Spherical pocket centre (0, 65, 0) mm, R≈32 mm. Servo-1 pocket y 4..30 mm |
| Ring (Fig 3.2.2) | `first_dof_2_v8.stl` | 15.9 cm³ | eta joint | outer circle R 31.5 mm centred (0, 29.81, 0); horn boss on its y axis |
| Sphere (Fig 3.2.3) | `second_dof_v16.stl` | 24.0 cm³ | beta joint | R 21 mm centred (17.5, 0, 0); pivots on its x axis; flat motor seat at z=+15 mm |

The pocket centre was found by fitting circles to slices of the clamp mesh,
and the ring and sphere centres the same way. The eta and beta axes meet at the
pocket centre, which this document calls the **gimbal centre**. In the model
the ring and the sphere are placed so that their centres land on it.
`img/gimbal_assembly.png` shows the parts assembled on one arm.

![Gimbal assembly](img/gimbal_assembly.png)

Placement on the X500:

| Quantity | Value | Source |
|---|---|---|
| Arm tube centreline height above `base_link` | 0.024 m | x500_base model (frame mesh placed so its tube axis lands here) |
| Arm tube | Ø15.4 mm carbon, 162 mm long | X500 V2 STEP |
| End of carbon tube (bottom of the clamp bore) from frame centre | 0.229 m | X500 V2 STEP (stock motor mounts removed; the clamp slides onto the bare tube) |
| Gimbal centre beyond tube end | 0.110 m | CAD (65 - (-45) mm) |
| Gimbal centre above arm centreline | 0.060 m | CAD (0 - (-60) mm) |
| **Gimbal centre radius (rotor arm length l)** | **0.339 m** | gives `CA_ROTOR*_PX/PY = ±0.240` |
| Gimbal centre height above `base_link` | 0.084 m | |
| Motor seat above gimbal centre | 0.015 m sphere top + 0.004 m platform (**estimate**, no CAD for Fig 3.2.4) | |
| Propeller plane above gimbal centre | 0.051 m | |

The earlier estimate of 0.255 m for the tube end (from the stock motor centres at 0.251 m) is replaced by the STEP value. If the clamp on the real vehicle sits further out or in than the bare tube end, change `arm_end_radius` and
re-run the script. The airframe `CA_ROTOR*_PX/PY` must then be updated to
`l/√2`. The script prints the value.

## 4. Masses

Total: **2.465 kg**, matching thesis table 3.2.

Per gimbal (160 g from the BOM):

| Item | Mass | Link | How |
|---|---|---|---|
| Base clamp | 72.2 g | base_link | CAD volume × effective density |
| Servo 1 (eta) | 23 g | base_link | in the clamp pocket |
| Ring | 9.1 g | ring_i | CAD volume × effective density |
| 2× 606ZZ bearing + 2× horn adaptor | 16 g | ring_i | **estimate** |
| Sphere | 13.8 g | sphere_i | CAD volume × effective density |
| Servo 2 (beta) | 23 g | sphere_i | inside the sphere |
| Rotor platform | 2.9 g | sphere_i | **estimate** 5 cm³ |

The effective density of the prints is 0.575 g/cm³. It is set so that the
printed parts make up what the BOM leaves after servos and hardware:
(160 - 46 - 16) g / 170.5 cm³. That is about 54 % of solid PAHT-CF
(1.06 g/cm³), which is a plausible infill.

Per rotor (75 g propulsion, from the BOM): 2216-920KV motor 62 g on sphere_i,
and a 10x4.5 propeller 13 g on rotor_i.

Body (`base_link`, 1.906 kg):

| Item | Mass | Where | How |
|---|---|---|---|
| X500 V2 frame | 610 g (BOM) | every part at its CAD position | see below |
| Battery 4S | 500 g | under the battery pad, z = -0.058 m | 0.14×0.045×0.035 m box (**estimate** size) |
| Flight computer | 175 g | rear platform plate, x = -0.099 m | 0.09×0.06×0.03 m box (**estimate** position) |
| Flight controller | 40 g | top plate | box (**estimate** position) |
| Communications | 30 g | top plate, x = -0.05 m | box (**estimate** position) |
| Misc (ESCs, wiring, power module) | 170 g | between the plates | 0.12×0.12×0.025 m box (**estimate**) |
| 4 clamps + 4 servo 1 | 380 g | arm ends | as in the gimbal table above |

Frame: `tools/omni_quad/x500_step_to_mesh.py` reads Holybro's STEP and writes
the visual mesh and `x500v2_frame_parts.json` (volume, centroid and inertia of
every solid). The stock motor mounts, motors and their screws are dropped
because the gimbal clamps replace them; the PCB, XT60 and fasteners are kept
for mass but left out of the visual. Each part gets a density by material
(carbon 1.55, nylon 1.30, EVA foam 0.12, steel 7.85, aluminium 2.70, PCB 1.90
g/cm³). That gives 490 g, so every part is scaled by 610/490 to match the BOM
(the difference is likely glue, cables and denser nylon). The landing gear,
GPS mast and plates therefore sit where they really are, which moves the body
CoM 1 cm aft and 8 mm down compared with the old box hub.

## 5. Inertias

The inertia of each CAD part is integrated exactly from its mesh (signed
tetrahedra), scaled by the effective density, then rotated and shifted into
place. Servos are boxes, motors are cylinders, bearings are a lumped sphere.
Each link's inertia is the parallel-axis sum of its parts.

| Link | Mass [kg] | CoM (in link frame) [m] | Ixx, Iyy, Izz [kg m²] |
|---|---|---|---|
| base_link | 1.9059 | (-0.0106, 0.0002, -0.0077) | 0.02662, 0.02904, 0.04140 |
| ring_i | 0.0251 | ≈ gimbal centre | 6.77e-6, 6.78e-6, 9.78e-6 |
| sphere_i | 0.1017 | (0, 0, 0.0200) above gimbal centre | 3.55e-5, 3.56e-5, 1.15e-5 |
| rotor_i | 0.013 | 0 | 3.49e-5, 3.49e-5, 6.99e-5 (spin-averaged) |

Whole vehicle at zero tilt: CoM (-0.0082, 0, 0.0175) m from `base_link`.
`Ixx = 0.0644`, `Iyy = 0.0669`, `Izz = 0.1060 kg m²` (Ixz = -0.0008).

The CoM is 8 mm aft of the frame centre, mostly from the flight computer on
the rear platform and the GPS mast. In hover the rear motors run about 4 %
higher than the front ones (0.665 vs 0.638).

The tilt axes are **0.0665 m above the vehicle CoM**. The thesis model
(sec. 4.1) assumes no z offset, so a tilted rotor produces a small extra moment
in the simulation, as on the real vehicle. An allocator that ignores this
sees it as a disturbance.

## 6. Joints and servos

| Joint | Parent → child | Axis (model frame) | Limits |
|---|---|---|---|
| `ring_i_eta_joint` | base_link → ring_i | -x_R | ±45 deg, 0.49 N m, 20.94 rad/s |
| `sphere_i_beta_joint` | ring_i → sphere_i | -y_R | ±45 deg (DAT). Fixed joint in `omni_sat` |
| `rotor_i_joint` | sphere_i → rotor_i | z of the tilted motor | continuous |

Each tilt joint has a Gazebo `JointPositionController` in force mode: a PID with the
output limited to the servo stall torque (0.49 N m). Gains: Kp 1.0 N m/rad, Kd 0.023 N m s/rad,
Ki 2.0 with a ±0.2 N m integrator clamp. Kd is the stall torque divided by the no-load speed, so a
large step slews at up to about 21 rad/s, like the real servo. The integrator removes the steady
error from gravity and from motor reaction torque on a tilted rotor. In a step test, eta reached
45 deg in about 60 ms. In random 8-servo command tests (base pinned, motors at 900 rad/s) every
joint tracked within 0.01 rad. The first version used velocity-command mode, but a joint could
overshoot to its limit and stay stuck there, so it was replaced.
A `JointStatePublisher` publishes all
tilt angles on `/world/<world>/model/<name>/joint_state`.

## 7. Rotors

`gz-sim-multicopter-motor-model-system`, one per rotor:

| Parameter | Value | Source |
|---|---|---|
| motorConstant kT | 1.02e-5 N/(rad/s)² | Fig 6.8 experimental: 8.5 N at 8750 rpm |
| momentConstant kQ/kT | 0.0145 m | Fig 6.8: 0.123 N m at 8750 rpm |
| maxRotVelocity | 1100 rad/s | about 12.3 N per rotor (thesis static test: 13 N at 100 %) |
| time constants up/down | 0.0125 / 0.025 s | PX4 x500 |
| rotor drag, rolling moment | 8.06e-5, 1e-6 | PX4 x500 |

PX4 output mapping: `SIM_GZ_EC_MIN = 150`, `SIM_GZ_EC_MAX = 1100` rad/s. Hover
needs 770 rad/s, which is 0.65 throttle (`MPC_THR_HOVER`). Thrust-to-weight
is about 2.0.

## 8. Sensors and collisions

IMU (250 Hz), magnetometer, barometer and GPS are copied unchanged from PX4's
`x500_base` model, on `base_link`. Collision shapes come from the X500 CAD: one box
for the plate stack (0.144×0.144×0.032 m) and one box per landing skid,
including the foam feet (bottom 0.207 m below `base_link`), plus a thin box
per propeller. Gimbal parts have visuals only,
since `self_collide` is off.

## 9. Changing the model

1. Edit `P` in `generate_omni_quad.py` (or replace an STL in `models/omni_dat/meshes/`).
2. Run `python3 Tools/simulation/gz/tools/omni_quad/generate_omni_quad.py`.
   It prints part masses, the effective density, the rotor radius and the total mass.
3. If the rotor radius changed, update `CA_ROTOR*_PX/PY` in both airframes.
4. Rebuild (`make px4_sitl_default`) and fly.
