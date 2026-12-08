#!/usr/bin/env bash
# Regenerate the fork-publish branch from fork with the module path rewritten
# from meat.dev (upstream's vanity domain) to github.com/dwhjames/meat, so
# that
#   go install github.com/dwhjames/meat/cmd/meat@fork-publish
# works. The go toolchain verifies that the module path it fetched matches
# the one in go.mod, so the rename must cover go.mod and every import.
#
# The branch is regenerated (orphan branch + force push) rather than rebased:
# the rewrite touches every file containing imports, and regenerating avoids
# rebase conflicts with upstream changes entirely.
#
# Usage: scripts/publish-fork.sh
set -euo pipefail

BASE_REF=fork                 # source of truth (on remote dwhjames)
PUBLISH_BRANCH=fork-publish   # regenerated and force-pushed
UPSTREAM_MODULE=meat.dev
FORK_MODULE=github.com/dwhjames/meat

root=$(git rev-parse --show-toplevel)
cd "$root"
git fetch dwhjames "$BASE_REF" --quiet
base_ref=dwhjames/$BASE_REF

wt=$(mktemp -d)/worktree
cleanup() {
	cd "$root"
	git worktree remove --force "$wt" 2>/dev/null || true
	git worktree prune
	rm -rf "$(dirname "$wt")"
}
trap cleanup EXIT

git worktree add --detach "$wt" "$base_ref" --quiet
cd "$wt"
base_sha=$(git rev-parse --short HEAD)

# Rewrite the module declaration and every reference: imports, the install
# test's `go install` string, and the README. This module has no third-party
# dependencies and uses "meat.dev" nowhere else, so a blanket replace is
# safe. (Pathspecs exclude this script itself.)
git grep -l "$UPSTREAM_MODULE" -- '*.go' go.mod README.md |
	xargs sed -i.bak "s|$UPSTREAM_MODULE|$FORK_MODULE|g"
find . -name '*.bak' -delete

# Sanity-check the rewritten module before publishing it.
# (Signing is disabled for the test run: tests commit in throwaway repos.)
go build ./...
GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=commit.gpgsign GIT_CONFIG_VALUE_0=false go test ./...

# Publish as an orphan branch so history is just this one commit.
git branch -D "$PUBLISH_BRANCH" --quiet 2>/dev/null || true
git checkout --orphan "$PUBLISH_BRANCH" --quiet
git add -A
git commit --quiet -m "publish: rewrite module path to $FORK_MODULE

Regenerated from $base_ref ($base_sha) by scripts/publish-fork.sh.
Do not edit this branch by hand; change fork and re-run the script."
git push --force dwhjames "$PUBLISH_BRANCH"

echo
echo "Published $PUBLISH_BRANCH from $base_ref ($base_sha)."
echo "Install with:"
echo "  go install $FORK_MODULE/cmd/meat@$PUBLISH_BRANCH"
echo "(If the module proxy has not cached the new branch yet, use"
echo " GOPROXY=direct, or the commit sha instead of the branch name.)"