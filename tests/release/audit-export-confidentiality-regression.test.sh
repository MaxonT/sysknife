#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/tests/release" "$tmp/docs" "$tmp/crates/sysknife-daemon/src"
cp "$repo_root/tests/release/audit-export-confidentiality.test.sh" "$tmp/tests/release/"
cp "$repo_root/crates/sysknife-daemon/src/dispatcher.rs" "$tmp/crates/sysknife-daemon/src/"

check="$tmp/tests/release/audit-export-confidentiality.test.sh"
cp "$repo_root/docs/"{cli.md,the-audit-chain.md} "$tmp/docs/"
bash "$check" >/dev/null
failures=0

reject_mutant() {
    local doc="$1" before="$2" after="$3" out="$tmp/output"
    cp "$repo_root/docs/"{cli.md,the-audit-chain.md} "$tmp/docs/"
    sed "s/$before/$after/" "$repo_root/docs/$doc" >"$tmp/docs/$doc"
    if cmp -s "$repo_root/docs/$doc" "$tmp/docs/$doc"; then
        printf 'FAIL: mutation did not change docs/%s\n' "$doc" >&2
        failures=$((failures + 1))
        return
    fi
    if bash "$check" >"$out" 2>&1; then
        printf 'FAIL: accepted wrong confidentiality statement in docs/%s\n' "$doc" >&2
        failures=$((failures + 1))
        return
    fi
    grep -Fq "docs/$doc" "$out" || { cat "$out" >&2; exit 1; }
}

reject_mutant the-audit-chain.md 'and is not a' 'and is a'
reject_mutant cli.md 'An export is not a redacted artifact' 'An export is a redacted artifact'
reject_mutant cli.md 'still not a redacted artifact' 'still a redacted artifact'
((failures == 0)) || exit 1
printf 'audit-export confidentiality check rejects all three mutations.\n'
