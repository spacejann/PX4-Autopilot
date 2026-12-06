#!/usr/bin/env bash
#
# Bring a new upstream PX4 release (or upstream main) into the omni-dev fork.
#
#   omni_dev/sync_upstream.sh            # merge the latest stable release tag (vX.Y.Z)
#   omni_dev/sync_upstream.sh v1.19.0    # merge a specific tag
#   omni_dev/sync_upstream.sh main       # merge upstream main (bleeding edge)
#
# What it does, all locally (nothing is pushed):
#   1. fetches PX4/PX4-Autopilot and PX4/PX4-gazebo-models ("upstream" remotes)
#   2. creates branch sync/<target> from omni-dev in both repos
#   3. merges the upstream target into PX4-Autopilot, then merges the
#      PX4-gazebo-models commit that this release pins into the models fork
#   4. re-points the Tools/simulation/gz submodule at the merged models commit
#   5. prints what to build, test and push
#
# If a merge conflicts, the script stops and leaves the merge in progress so you
# can resolve it (git status, edit, git add, git merge --continue) and re-run
# with --continue.
#
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GZ="$ROOT/Tools/simulation/gz"
BASE=omni-dev

die() { echo "ERROR: $*" >&2; exit 1; }

ensure_remote() {  # repo name url
	local repo=$1 name=$2 url=$3
	if ! git -C "$repo" remote get-url "$name" >/dev/null 2>&1; then
		git -C "$repo" remote add "$name" "$url"
	fi
	# never allow pushing to upstream
	git -C "$repo" remote set-url --push "$name" DISABLED_do_not_push_to_upstream
}

CONTINUE=0
TARGET=""
for a in "$@"; do
	case "$a" in
		--continue) CONTINUE=1 ;;
		*) TARGET="$a" ;;
	esac
done

ensure_remote "$ROOT" upstream https://github.com/PX4/PX4-Autopilot.git
ensure_remote "$GZ" upstream https://github.com/PX4/PX4-gazebo-models.git

echo "==> Fetching upstream"
git -C "$ROOT" fetch upstream --tags --quiet
git -C "$GZ" fetch upstream --quiet

if [ -z "$TARGET" ]; then
	TARGET=$(git -C "$ROOT" tag -l 'v[0-9]*.[0-9]*.[0-9]*' | grep -v -- '-' | sort -V | tail -1)
fi
if [ "$TARGET" = main ]; then
	REF=upstream/main
else
	REF="refs/tags/$TARGET"
	git -C "$ROOT" rev-parse -q --verify "$REF" >/dev/null || die "unknown tag $TARGET"
fi
SYNC="sync/$TARGET"
echo "==> Target: $TARGET"

if git -C "$ROOT" merge-base --is-ancestor "$REF" "$BASE" 2>/dev/null; then
	echo "omni-dev already contains $TARGET. Nothing to do."
	exit 0
fi

if [ "$CONTINUE" = 0 ]; then
	[ -z "$(git -C "$ROOT" status --porcelain --ignore-submodules=dirty)" ] || die "PX4-Autopilot has uncommitted changes"
	[ -z "$(git -C "$GZ" status --porcelain)" ] || die "Tools/simulation/gz has uncommitted changes"

	echo "==> PX4-Autopilot: $SYNC <- $TARGET"
	git -C "$ROOT" checkout -q -B "$SYNC" "$BASE"
	git -C "$GZ" checkout -q -B "$SYNC" "$BASE"
	if ! git -C "$ROOT" merge --no-ff --no-edit -m "Merge upstream $TARGET into omni-dev" "$REF"; then
		echo
		echo "Merge conflicts in PX4-Autopilot. Typical spots: .gitmodules (keep our gz url/branch),"
		echo "Tools/simulation/gz (handled by this script: 'git checkout --ours Tools/simulation/gz'),"
		echo "ROMFS/px4fmu_common/init.d-posix/airframes/CMakeLists.txt (keep both lists)."
		echo "Resolve, 'git merge --continue', then re-run: $0 $TARGET --continue"
		exit 1
	fi
fi

# PX4-gazebo-models commit pinned by the upstream release
UP_GZ=$(git -C "$ROOT" ls-tree "$REF" Tools/simulation/gz | awk '{print $3}')
[ -n "$UP_GZ" ] || die "could not find the gz submodule commit in $TARGET"
git -C "$GZ" cat-file -e "$UP_GZ^{commit}" 2>/dev/null || git -C "$GZ" fetch upstream "$UP_GZ" --quiet

echo "==> PX4-gazebo-models: $SYNC <- $UP_GZ (pinned by $TARGET)"
git -C "$GZ" checkout -q "$SYNC"
if ! git -C "$GZ" merge-base --is-ancestor "$UP_GZ" HEAD; then
	if ! git -C "$GZ" merge --no-ff --no-edit -m "Merge upstream PX4-gazebo-models $UP_GZ ($TARGET)" "$UP_GZ"; then
		echo "Merge conflicts in Tools/simulation/gz. Resolve there, 'git merge --continue',"
		echo "then re-run: $0 $TARGET --continue"
		exit 1
	fi
fi

# keep our .gitmodules entry for the models fork
git -C "$ROOT" config -f .gitmodules submodule.Tools/simulation/gz.url https://github.com/spacejann/PX4-gazebo-models.git
git -C "$ROOT" config -f .gitmodules submodule.Tools/simulation/gz.branch omni-dev
git -C "$ROOT" add .gitmodules Tools/simulation/gz
if ! git -C "$ROOT" diff --cached --quiet; then
	git -C "$ROOT" commit -q -m "chore(sim): point gz models submodule at omni-dev fork after $TARGET merge"
fi

echo "==> Updating the other submodules"
git -C "$ROOT" submodule update --init --recursive --quiet -- $(git -C "$ROOT" config -f .gitmodules --get-regexp path | awk '{print $2}' | grep -v '^Tools/simulation/gz$')

cat <<EOF

Done. Both repos are on branch $SYNC with $TARGET merged. Nothing was pushed.

Next:
  source ~/px4-spacejann/sitl_env.sh
  make distclean && make px4_sitl_default
  python3 Tools/simulation/gz/tools/omni_quad/generate_omni_quad.py   # if the x500 sensors changed
  make px4_sitl gz_omni_dat        # fly it (QGC or px4-commander takeoff)
  make px4_sitl gz_omni_sat

When happy, fast-forward omni-dev and push to your forks only:
  git -C Tools/simulation/gz checkout omni-dev && git -C Tools/simulation/gz merge --ff-only $SYNC
  git -C Tools/simulation/gz push origin omni-dev
  git checkout omni-dev && git merge --ff-only $SYNC
  git push origin omni-dev
EOF
