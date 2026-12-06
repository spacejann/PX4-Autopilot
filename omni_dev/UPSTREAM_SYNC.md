# Keeping omni-dev up to date with upstream PX4

Your work stays on your forks. Upstream PX4 is only ever fetched, never pushed:

```
PX4/PX4-Autopilot  ──fetch──▶  local clone  ──push──▶  spacejann/PX4-Autopilot   (omni-dev)
PX4/PX4-gazebo-models ─fetch─▶ Tools/simulation/gz ─push─▶ spacejann/PX4-gazebo-models (omni-dev)
```

Remotes in both clones:

| Remote | URL | Push |
|---|---|---|
| `origin` | your fork | allowed |
| `upstream` | PX4 | disabled (`DISABLED_do_not_push_to_upstream`) |

## When to sync

Merge each **stable release** (`vX.Y.Z`, roughly every 6 months, plus point
releases). Stable releases are flight-tested, and their `Tools/simulation/gz`
pointer is known to work with that firmware. Merging upstream `main` is
possible but moves fast. See https://github.com/PX4/PX4-Autopilot/releases.

To see whether a new release is out:

```bash
git fetch upstream --tags
git tag -l 'v*' --sort=-v:refname | grep -v -- - | head -3
```

## How to sync (script)

```bash
cd ~/px4-spacejann/PX4-Autopilot
omni_dev/sync_upstream.sh            # latest stable tag
omni_dev/sync_upstream.sh v1.19.0    # a specific tag
omni_dev/sync_upstream.sh main       # upstream main
```

The script:

1. fetches both upstreams and refuses to run with uncommitted changes
2. makes branch `sync/<tag>` from `omni-dev` in both repos
3. merges the tag into PX4-Autopilot
4. merges the PX4-gazebo-models commit that this release pins into your models fork
5. points `.gitmodules` and the submodule back at your fork
6. updates the other submodules, and prints build, test and push commands

Nothing is pushed. `omni-dev` is untouched until you fast-forward it. If the
result is bad, delete the `sync/<tag>` branches and nothing has changed.

If a merge conflicts, the script stops with the merge in progress. Resolve it
(`git status`, edit, `git add`, `git merge --continue`), then run
`omni_dev/sync_upstream.sh <tag> --continue`. Likely conflict spots:

| File | Resolution |
|---|---|
| `.gitmodules` | keep upstream's changes, but our gz `url`/`branch` lines |
| `Tools/simulation/gz` (submodule) | `git checkout --ours Tools/simulation/gz`. The script merges the models repo itself |
| `ROMFS/.../airframes/CMakeLists.txt` | keep both lists. Ours only adds the `22000/22001` lines |

## After merging: test checklist

```bash
source ~/px4-spacejann/sitl_env.sh
make distclean && make px4_sitl_default
python3 Tools/simulation/gz/tools/omni_quad/generate_omni_quad.py   # picks up any x500 sensor changes
make px4_sitl gz_omni_dat     # take off, hover, land
make px4_sitl gz_omni_sat
```

Also check the release notes for changes to the gz bridge (`SIM_GZ_*`
parameters, servo topics), control allocation, or the macOS build (see
`sitl_env.sh`, e.g. the OpenCV 4 pin).

## Publishing the sync

```bash
git -C Tools/simulation/gz checkout omni-dev
git -C Tools/simulation/gz merge --ff-only sync/<tag>
git -C Tools/simulation/gz push origin omni-dev      # push the models first
git checkout omni-dev && git merge --ff-only sync/<tag>
git push origin omni-dev
```

Push the models fork first, so the submodule commit that omni-dev points to
exists on GitHub.

## Manual equivalent

```bash
git fetch upstream --tags
git checkout -b sync/v1.19.0 omni-dev
git merge v1.19.0
UP=$(git ls-tree v1.19.0 Tools/simulation/gz | awk '{print $3}')
cd Tools/simulation/gz && git fetch upstream && git checkout -b sync/v1.19.0 omni-dev && git merge $UP && cd -
git add Tools/simulation/gz .gitmodules && git commit
```

## A fresh clone on another machine

```bash
git clone -b omni-dev https://github.com/spacejann/PX4-Autopilot.git
cd PX4-Autopilot
git submodule update --init --recursive     # gz submodule comes from spacejann/PX4-gazebo-models
git remote add upstream https://github.com/PX4/PX4-Autopilot.git
git remote set-url --push upstream DISABLED_do_not_push_to_upstream
git -C Tools/simulation/gz remote add upstream https://github.com/PX4/PX4-gazebo-models.git
git -C Tools/simulation/gz remote set-url --push upstream DISABLED_do_not_push_to_upstream
git -C Tools/simulation/gz checkout omni-dev
```
