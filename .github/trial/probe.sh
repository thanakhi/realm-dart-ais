#!/usr/bin/env bash
# Trial-only. Run from packages/realm_dart. Usage: probe.sh single|full
set -u
part=${1:?part}
N=${N:-20}
out=$(mktemp -d)
TEST_NAME='freeze to exceed the version and then throw'

verdict_of() { # log exit_code
  if grep -a -q "$TEST_NAME (failed)" "$1"; then echo FAIL
  elif [ "$2" -eq 0 ]; then echo pass
  else echo "OTHER(exit=$2)"; fi
}

run_loop() { # label n mode file [dart test args...]
  local label=$1 n=$2 mode=$3 file=$4; shift 4
  local pass=0 fail=0 other=0 i log code v
  echo "::group::$label"
  for i in $(seq 1 "$n"); do
    log="$out/$label-$i.log"
    PROBE_MODE=$mode dart test --concurrency=1 "$@" --reporter=github $file >"$log" 2>&1
    code=$?
    v=$(verdict_of "$log" $code)
    case "$v" in pass) pass=$((pass+1));; FAIL) fail=$((fail+1));; *) other=$((other+1));; esac
    echo "PROBE-RUN $label #$i $v $(grep -a -h '^PROBE observe' "$log" | tr '\n' ' ')"
    if [ "$v" != pass ]; then grep -a -n "❌\|Expected:\|Actual:\|Which:\|tests passed" "$log" | head -8; fi
  done
  echo "::endgroup::"
  echo "PROBE-SUMMARY $label runs=$n pass=$pass fail=$fail other=$other"
}

echo "PROBE-ENV $(uname -srm) | $(dart --version 2>&1) | nproc=$(nproc)"

if [ "$part" = single ]; then
  echo "::group::mechanism probes"
  dart test --concurrency=1 --reporter=github test/active_versions_probe.dart 2>&1 | grep -a "^PROBE\|tests passed\|❌\|Some tests failed"
  echo "::endgroup::"

  run_loop orig-file-cov   "$N" original test/configuration_test.dart  --coverage=coverage/
  run_loop orig-file-nocov "$N" original test/configuration_test.dart
  run_loop copy-original-cov "$N" original test/configuration_probe.dart --coverage=coverage/
  run_loop copy-observe-cov  "$N" observe  test/configuration_probe.dart --coverage=coverage/
  run_loop copy-fixed-cov    "$N" fixed    test/configuration_probe.dart --coverage=coverage/

  vgc_loop() { # label n [dart test args...]
    local label=$1 n=$2 i log code; shift 2
    echo "::group::verbose gc $label (best effort)"
    for i in $(seq 1 "$n"); do
      log="$out/vgc-$label-$i.log"
      PROBE_MODE=observe dart --verbose_gc test --concurrency=1 "$@" --reporter=github test/configuration_probe.dart >"$log" 2>&1
      code=$?
      echo "PROBE-VGC $label #$i exit=$code gc_lines_in_test_isolate=$(grep -a -c '^\[ test_suite' "$log") $(grep -a -h '^PROBE observe' "$log")"
      # every GC event of the test isolate plus the window markers, in log order
      grep -a -n '^\[ test_suite\|PROBE-MARK' "$log" | cut -c1-150 | sed "s/^/PROBE-VGC-LINE $label #$i /"
    done
    echo "::endgroup::"
  }
  vgc_loop cov 10 --coverage=coverage/
  vgc_loop nocov 5
fi

full_loop() { # label n [vm flags...]   (runs the exact dart test command CI uses)
  local label=$1 n=$2 pass=0 fail=0 other=0 i log code v; shift 2
  for i in $(seq 1 "$n"); do
    log="$out/$label-$i.log"
    dart "$@" test --concurrency=1 --coverage=coverage/ --file-reporter=json:test-results.json --reporter=github >"$log" 2>&1
    code=$?
    v=$(verdict_of "$log" $code)
    case "$v" in pass) pass=$((pass+1));; FAIL) fail=$((fail+1));; *) other=$((other+1));; esac
    echo "PROBE-RUN $label #$i $v | $(grep -a 'tests passed' "$log" | tail -1) | $(grep -a -c '❌' "$log") failed-lines | $(grep -a -h '^PROBE observe' "$log" | tr '\n' ' ')"
    grep -a "❌" "$log" | head -5
    if grep -a -q '^\[ ' "$log"; then
      # GC events (all isolates) around the window of the observed test, in log order
      grep -a -n '^\[ \|PROBE-MARK\|PROBE observe' "$log" | grep -a -B8 -A4 'PROBE-MARK window-begin' | cut -c1-190 | sed "s/^/PROBE-VGC-LINE $label #$i /"
    fi
  done
  echo "PROBE-SUMMARY $label runs=$n pass=$pass fail=$fail other=$other"
}

if [ "$part" = full ]; then
  full_loop full-original 6
  sed -i 's/^    realm\.freeze();$/    freezeRealm(realm);/' test/configuration_test.dart
  git --no-pager diff -- test/configuration_test.dart
  full_loop full-fixed 6
fi

if [ "$part" = full-original ]; then
  full_loop full-original "$N"
fi

if [ "$part" = full-fixed ]; then
  sed -i 's/^    realm\.freeze();$/    freezeRealm(realm);/' test/configuration_test.dart
  git --no-pager diff -- test/configuration_test.dart
  full_loop full-fixed "$N"
fi

# The observe parts swap in the probe copy, so the real suite runs with the last
# test reporting whether each frozen Realm was collected before the final write.
if [ "$part" = full-observe ]; then
  cp test/configuration_probe.dart test/configuration_test.dart
  export PROBE_MODE=observe
  full_loop full-observe "$N"
fi

if [ "$part" = full-observe-vgc ]; then
  cp test/configuration_probe.dart test/configuration_test.dart
  export PROBE_MODE=observe
  full_loop full-observe-vgc "$N" --verbose_gc
fi
exit 0
