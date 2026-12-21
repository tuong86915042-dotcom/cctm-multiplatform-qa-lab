#!/usr/bin/env bash
set -Eeuo pipefail
mkdir -p logs
: > logs/steps.tsv
finish(){ rc=$?; trap - EXIT; python3 - "$rc" <<'EOF'
import json,sys,pathlib
p=pathlib.Path('logs/steps.tsv');steps=p.read_text().splitlines()
json.dump({'exit':int(sys.argv[1]),'steps':steps,'status':'PASS' if sys.argv[1]=='0' and len(steps)==12 else 'FAIL'},open('logs/summary.json','w'),indent=2)
EOF
sha256sum logs/*.json logs/steps.tsv > logs/SHA256SUMS.txt
exit "$rc"; }
trap finish EXIT
ok(){ printf '%s\n' "$1" >> logs/steps.tsv; }
[[ "${GITHUB_ACTIONS:-}" == true && "${RUNNER_OS:-}" == Linux && "${GITHUB_EVENT_NAME:-}" == workflow_dispatch ]]
[[ "${GITHUB_REPOSITORY_VISIBILITY:-}" == public ]]
mapfile -t devices < <(adb devices | awk '$2=="device"{print $1}')
[[ ${#devices[@]} == 1 && "${devices[0]}" =~ ^emulator-[0-9]+$ ]]
export ANDROID_SERIAL="${devices[0]}"
A(){ adb -s "$ANDROID_SERIAL" "$@"; }
[[ "$(A shell getprop ro.kernel.qemu | tr -d '\r')" == 1 ]]
[[ "$(A shell getprop ro.build.version.sdk | tr -d '\r')" == 30 ]]
[[ -c /dev/kvm ]]
A shell getprop > logs/environment.txt
A shell dumpsys webviewupdate > logs/webview.txt
ok E01_ENV
P=lab.upgrade
vcode(){ A shell dumpsys package "$P" | sed -n 's/.*versionCode=\([0-9]*\).*/\1/p' | head -1; }
first(){ A shell dumpsys package "$P" | sed -n 's/.*firstInstallTime=//p' | head -1; }
nonce(){ python3 -c 'import secrets;print(secrets.token_hex(16))'; }
token=$(nonce)
probe(){ local mode=$1 vc=$2 added=$3 label=$4 req; req=$(nonce)
 A shell am force-stop "$P"
 A shell am start -W -n "$P/.MainActivity" --es mode "$mode" --es token "$token" --es request "$req" > "logs/$label.launch.txt"
 for ((i=0;i<60;i++)); do
   if A exec-out run-as "$P" cat files/report.json > "logs/$label.json" 2>/dev/null && python3 -c 'import json,sys;assert json.load(open(sys.argv[1]))["request"]==sys.argv[2]' "logs/$label.json" "$req" 2>/dev/null; then
      python3 scripts/check.py "logs/$label.json" "$token" "$req" "$vc" "$added"; return $?
   fi
   sleep 1
 done
 return 1
}
settle(){ A shell am force-stop "$P"; A shell sync; }
snapshot(){ local out; out=$(A emu avd snapshot "$1" "$2"); printf '%s\n' "$out"; [[ "$out" == *OK* && "$out" != *KO* ]]; }
boot(){ timeout 180 adb -s "$ANDROID_SERIAL" wait-for-device; for ((i=0;i<180;i++));do [[ "$(A shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" == 1 ]] && return 0; sleep 1; done;return 1; }
[[ -z "$(A shell pm path "$P")" ]]
sha256sum apks/*.apk > logs/apk-sha256.txt
A install apks/app-v2.apk
[[ $(vcode) == 2 ]]; original=$(first); [[ -n "$original" ]]; ok E02_INSTALL
probe seed 2 0 seed; probe read 2 0 before; ok E03_SEED
settle; snapshot save before_v2; ok E04_CHECKPOINT
A install -r apks/app-v4.apk; [[ $(vcode) == 4 && $(first) == "$original" ]]; ok E05_UPDATE
probe read 4 0 migrated; ok E06_PRESERVE
probe add 4 1 added; probe read 4 1 newdata; ok E07_NEW_DATA
settle; A reboot; boot; probe read 4 1 reboot; ok E08_REBOOT
settle; snapshot save after_v4; ok E09_POST_CHECKPOINT
# Intentional synthetic mutation only. Require fresh report and exact expected damaged state, not just any failure.
if probe damage 4 1 damaged; then echo 'False PASS' >&2; exit 1; fi
python3 - "$token" <<'EOF'
import json,sys
sys.path.insert(0,'scripts');from check import expected,match
x=json.load(open('logs/damaged.json'));e=expected(sys.argv[1],x['request'],4,True);e['rows']['kv'].pop(0)
assert match(x,e), 'not the intended mutation'
EOF
ok E10_MUTATION
settle; snapshot load after_v4; boot; [[ $(vcode) == 4 ]]; probe read 4 1 recovered_v4; ok E11_RECOVER_NEW
settle; snapshot load before_v2; boot; [[ $(vcode) == 2 ]]; probe read 2 0 recovered_v2; ok E12_RECOVER_OLD
