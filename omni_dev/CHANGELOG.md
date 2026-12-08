# omni-dev changelog

Base: PX4 v1.18.0 (upstream tag), PX4-gazebo-models `bb0b9cf`.

## 2026-12-08: EKF2 honours EKF2_MAG_DECL when the geo lookup is off (SITL heading fix)

- Gazebo's magnetometer field at Baylands has a declination of **-19 deg**, the World Magnetic Model
  (what EKF2 uses by default) says **+12.8 deg**, so the SITL heading started 32 deg off.
- The intended fix is `param set EKF2_DECL_TYPE 0` + `param set EKF2_MAG_DECL -19`, but upstream
  v1.18 ignores `EKF2_MAG_DECL` unless bit 1 (save) is set, and bit 1 overwrites it with the WMM
  value at the first mag update. With type 0 the EKF fused a declination of **0** (heading 20 deg off).
- `mag_control.cpp`, three places: with bit 0 (geo lookup) clear, `getMagDeclination()`, the fused
  declination observation and the expected earth field vector now use `EKF2_MAG_DECL`, as the
  parameter description says. Behaviour with the default `EKF2_DECL_TYPE 3` is unchanged.
- Tested (omni_dat, Baylands, px4_ros2_omni `scripts/check_sitl_estimator.py`): heading error before
  take-off 0.0 deg (was +20 with type 0, +32 with the default), PX4 take-off yaw 90.0 deg = truth.
  In flight a 5-7 deg error still builds up once 3-D mag fusion starts; not investigated yet.
- The two params are set in the local SITL rootfs only (`build/.../rootfs/parameters.bson`).

## 2026-12-06: servo 5-8 angle renamed phi -> beta

- Matches the thesis nomenclature: servos 1-4 drive eta, servos 5-8 drive **beta**.
- Joints renamed `sphere_i_phi_joint` -> `sphere_i_beta_joint` (i = 0..3) in `omni_dat` and `omni_sat`.
  They appear under these names in `/world/<world>/model/<name>/joint_state`.
- Unchanged: servo topics `/model/<name>/servo_0..7`, PX4 functions 201-208, signs, limits and
  dynamics. Only names in the generator, models, airframe comments and docs changed.
- Entries below this one still say phi.

## 2026-12-06: Holybro X500 V2 frame from the manufacturer's STEP

- New `tools/omni_quad/x500_step_to_mesh.py` converts Holybro's X500 V2 STEP into
  `models/omni_dat/meshes/x500v2_frame.stl` (visual, 78k triangles) and `x500v2_frame_parts.json`
  (per-part volume, centroid, inertia). Needs `cadquery-ocp` (not needed to run the sim).
- The frame mesh replaces PX4's generic x500 mesh, with the stock motor mounts removed because the
  gimbal clamps sit on the bare tube ends.
- Frame mass and inertia are now summed part by part from the CAD (scaled to the 610 g BOM) instead
  of a box hub, arm rods and skids. Battery, flight computer, FC, comms and misc sit on the frame
  parts that carry them.
- Arm tube end measured at **0.229 m** from the frame centre (was the 0.255 m estimate), so the
  gimbal centre radius is now 0.339 m and `CA_ROTOR*_PX/PY` is ±0.240 in both airframes.
- Collisions are the CAD plate stack and landing skids.
- Results: total 2.465 kg (unchanged), CoM 8 mm aft, Ixx/Iyy/Izz 0.064/0.067/0.106 kg m².
- Tested: both airframes take off, hold 2.45 m at about 0.65 throttle (rear motors 0.665, front
  0.638), and land and disarm in headless SITL.

## 2026-12-06: servo model fix

- Bug (found by the ROS 2 offboard work): a tilt joint could overshoot to its ±45 deg limit and stay
  stuck there for every later command. It happened on ring_3 in SITL and on ring_0 in a standalone test.
  The cause was the Gazebo JointPositionController in velocity-command mode.
- Fix: servos now use a torque-limited PID (stall torque 0.49 N m; Kp 1.0, Kd 0.023, Ki 2.0), with
  the slew rate still capped near 21 rad/s. Servo order, signs and ±45 deg scaling are unchanged.
- Verified in standalone Gazebo: 16 random 8-servo command sets (with motors stopped, and at 900 rad/s
  with the base pinned), plus commands beyond the limits and back. Every joint tracked within 0.013 rad,
  and none stuck.

## 2026-12-06: DAT model from CAD, single-axis mode, forks, sync tooling

PX4-gazebo-models (`spacejann/PX4-gazebo-models`, branch `omni-dev`, newly forked):
- `models/omni_dat`: rebuilt from Jann's DAT CAD (clamp, ring, sphere STLs added under `meshes/`).
  - The CAD parts are now the gimbal visuals. Their inertias are integrated from the meshes and scaled to the 160 g BOM gimbal mass.
  - The gimbal centre moved to 0.365 m from the frame centre and 60 mm above the arm (was an estimated 0.29 m and 30 mm).
  - Servo 2 now rides inside the sphere. Servo 1 is in the clamp.
- `models/omni_sat`: now the DAT hardware with the phi joints fixed (single-axis mode), because there is no SAT CAD. It has the same mass and geometry as omni_dat, and 4 servos (eta).
- `tools/omni_quad/generate_omni_quad.py`: rewritten around the CAD parts. It prints part masses, effective density and rotor radius.

PX4-Autopilot (`spacejann/PX4-Autopilot`, branch `omni-dev`):
- `22000_gz_omni_sat`, `22001_gz_omni_dat`: `CA_ROTOR*_PX/PY` set to ±0.258 for the CAD arm length. SAT hover throttle is now 0.65 (same vehicle mass). The SAT airframe describes the single-axis mode.
- `.gitmodules`: the `Tools/simulation/gz` submodule now points to `spacejann/PX4-gazebo-models`, branch `omni-dev`.
- `omni_dev/`: these docs, and `sync_upstream.sh` for merging new PX4 releases.
- Local clones: the `upstream` push URL is disabled in both repos.

Confirmed by Jann: arm tube end at 0.255 m from the frame centre, and the CAD meshes may be public.

Unchanged from the first version: servo order and signs, ±45 deg scaling, motor mapping (`SIM_GZ_EC_MIN/MAX` 150/1100) and rotor coefficients.

Tested: both airframes take off, hold 2.5 m (throttle 0.65 on all four motors) and land in headless SITL. Servo 2 actuator test on omni_sat gives 45 deg.

## 2026-12-06: first Gazebo Harmonic models

PX4-gazebo-models (local branch `omni-dev`):
- `omni_sat` (single-axis tilt, 55 g gimbals, 2.045 kg) and `omni_dat` (dual-axes tilt, 2.465 kg), built from primitive shapes on the X500 mesh. Masses come from the thesis BOM and rotor coefficients from Fig 6.8. Gimbal placement was estimated (no drawings at the time).
- `tools/omni_quad/generate_omni_quad.py`: generator.

PX4-Autopilot (`omni-dev`):
- Airframes `22000_gz_omni_sat` and `22001_gz_omni_dat` (custom range 22000-22999), registered in `airframes/CMakeLists.txt`. Stock multicopter allocator. Servos on functions 201-208, ±45 deg.

Tested: SAT hover throttle 0.58 and DAT 0.65, both take off and land. Servo slew about 21 rad/s.
