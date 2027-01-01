#!/usr/bin/env bash
set -euo pipefail

# Exercise the real release script without publishing anything.
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/work" "$tmp/bin"
tar cf - prepare-release.sh build.xml README.md README.txt website/{index,sidebar}.html src/nu/xom/Info.java |
    tar xf - -C "$tmp/work"
printf '#!/bin/sh\nexit 0\n' > "$tmp/bin/gh"
chmod +x "$tmp/bin/gh"
export PATH="$tmp/bin:$PATH"
git init -q --bare "$tmp/origin"
cd "$tmp/work"
git init -q -b master
git config user.name Test
git config user.email test@example.org
git remote add origin "$tmp/origin"
git add .
git commit -qm baseline

# Simulate a replacement failure after build.xml has been written.
sed '/implementation/d' README.md > "$tmp/README.md"
mv "$tmp/README.md" README.md
if ./prepare-release.sh 1.5.0 2> "$tmp/error"; then
    exit 1
fi
grep -q "matched 0 times in README.md" "$tmp/error"
git diff --quiet build.xml && exit 1
test "$(git branch --show-current)" = prepare-release-1.5.0

git restore build.xml README.md
git switch -q master
if ./prepare-release.sh 1.5.0 2> "$tmp/error"; then
    exit 1
fi
grep -q 'Local branch' "$tmp/error"
git diff --exit-code

git push -q origin HEAD:refs/heads/prepare-release-1.5.2
if ./prepare-release.sh 1.5.2 2> "$tmp/error"; then
    exit 1
fi
grep -q 'Remote branch' "$tmp/error"
if ./prepare-release.sh invalid 2> "$tmp/error"; then
    exit 1
fi
test "$(git branch --show-current)" = master
test -z "$(git status --porcelain)"

./prepare-release.sh 1.5.1
git switch -q --detach origin/prepare-release-1.5.1
./prepare-release.sh --check 1.5.1
test -z "$(git branch --show-current)"
test -z "$(git status --porcelain)"
