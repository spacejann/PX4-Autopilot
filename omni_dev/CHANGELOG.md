# omni-dev changelog

Base: PX4 v1.18.0 (upstream tag), PX4-gazebo-models `bb0b9cf`.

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
