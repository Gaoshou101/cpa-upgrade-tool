#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
cmp upgrade.sh manage.sh
bash tests/cpa.sh
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export T HOME=$T PATH="$T:$PATH"
mkdir -p "$T/bundle/bin"
cat > "$T/curl" <<'STUB'
#!/usr/bin/env bash
echo "$*" >> "$T/requests"
case "$*" in
    *-sI*) exit 0 ;;
    *native-v2_v2.0.4_linux_amd64.tar.gz*) cp "$T/archive" "${!#}" ;;
    *api.github.com/repos/cpamp-hq/cpamp/releases*) cat "$T/api" ;;
    *github.com/cpamp-hq/cpamp/releases/expanded_assets/v1.14.15) cat "$T/assets" ;;
    *github.com/cpamp-hq/cpamp/releases) cat "$T/list" ;;
    *router-for-me/CLIProxyAPI*) echo '[{"tag_name":"v8","assets":[{"name":"cli_linux_amd64.tar.gz","browser_download_url":"ok"}]}]' ;;
    *) exit 22 ;;
esac
STUB
chmod +x "$T/curl"
bash upgrade.sh <<<3 | grep '已退出'
source <(sed '$d' upgrade.sh)
python3 - "$CPAMP_RELEASES" > "$T/api" <<'PY'
import sys,json
def row(t,prefix,**kw):
    names=[f'{prefix}_{t}_linux_{a}.tar.gz' for a in ['amd64','arm64']]
    return dict(tag_name=t,assets=[dict(name=n,browser_download_url=f'{sys.argv[1]}/download/{t}/{n}') for n in names],**kw)
p='cpa-manager-plus'
print(json.dumps([row('v2.0.4','cpamp-native-v2'),row('v2.0.4','cpamp-slot'),row('v1.15.0',p,prerelease=True),row('v1.14.18',p,draft=True),row('v1.14.17-rc1',p),row('v1.14.16','cpamp-slot'),row('v1.14.15',p)]))
PY
for CPAMP_ARCH in amd64 arm64; do
    name="cpa-manager-plus_v1.14.15_linux_$CPAMP_ARCH.tar.gz"
    url="$CPAMP_RELEASES/download/v1.14.15/$name"
    [[ $(resolve_cpamp_v1) == "v1.14.15|$name|$url|v1.14.15" ]]
    valid_cpamp_asset v1.14.15 "$name" "$url"
    if valid_cpamp_asset v1.14.15 "$name" "$url.bad"; then exit 1; fi
done
[[ $(resolve_cpa_asset router-for-me/CLIProxyAPI amd64) == 'v8|cli_linux_amd64.tar.gz|ok|v8' ]]
echo '[{"tag_name":"v2.0.4","assets":[]}]' > "$T/api"
if resolve_cpamp_v1; then exit 1; fi
: > "$T/api"
for tag in v2.0.4 v1.15.0-rc1 v1.14.15; do
    echo "<section><a href=\"/$CPAMP_REPO/releases/tag/$tag\"></a></section>"
done > "$T/list"
echo "<a href=\"${url#https://github.com}\">" > "$T/assets"
[[ $(resolve_cpamp_v1) == "v1.14.15|$name|$url|v1.14.15" ]]
: > "$T/assets"
if resolve_cpamp_v1; then exit 1; fi
CPAMP_ARCH=amd64
cat > "$T/bundle/cpampctl" <<STUB
#!/bin/bash
echo "\$*" >> "$T/log"
[[ ! -f "$T/fail-plan" ]] || exit 1
[[ \$* != *--confirm* || ! -f "$T/fail-run" ]]
STUB
touch "$T/bundle/bin/cpamp"
chmod +x "$T/bundle/"{cpampctl,bin/cpamp}
tar -czf "$T/archive" -C "$T/bundle" .
check_v1_service() { return 1; }
if main <<<4; then exit 1; fi
check_v1_service() { return 0; }
mktemp() { command mktemp -d "$T/stage.XXXXXXXX"; }
if migrate_cpamp <<<MIGRATE-1-TO-2; then exit 1; fi
[[ ! -f $T/log ]]
sha256sum() { cat >/dev/null; }
main <<< $'4\nno'
[[ $(wc -l < "$T/log") == 1 ]]
touch "$T/fail-plan"
if migrate_cpamp <<<MIGRATE-1-TO-2; then exit 1; fi
if grep -q -- --confirm "$T/log"; then exit 1; fi
rm "$T/fail-plan"
touch "$T/fail-run"
if migrate_cpamp <<<MIGRATE-1-TO-2 > "$T/output"; then exit 1; fi
grep -q -- '--rollback' "$T/output"
rm "$T/fail-run"
main <<< $'4\nMIGRATE-1-TO-2'
[[ $(grep -c -- '--confirm' "$T/log") == 2 ]]
grep -q 'migrate-from-v1 --from-home /opt/cpa-manager-plus .*--home /opt/cpamp .*--confirm' "$T/log"
echo PASS
