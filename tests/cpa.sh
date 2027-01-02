#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export T HOME=$T PATH="$T:$PATH"
cat > "$T/curl" <<'STUB'
#!/bin/bash
echo "$*" >> "$T/requests"
case "$*" in
    *-sI*) exit 0 ;;
    *releases/download/*)
        if [[ -f $T/corrupt ]]; then printf bad > "${!#}"; exit 0; fi
        echo download >> "$T/actions"; exit 22 ;;
    *releases/tags/v8.1.44) [[ -f $T/api ]] && cat "$T/api" || exit 22 ;;
    *expanded_assets/v8.1.44) cat "$T/html" ;;
    *CLIProxyAPI/releases\?per_page*) [[ -f $T/latest ]] && cat "$T/latest" || exit 22 ;;
    *CLIProxyAPI/releases) cat "$T/list" ;;
    *expanded_assets/v8.2.0) cat "$T/latesthtml" ;;
    *) exit 22 ;;
esac
STUB
cat > "$T/systemctl" <<'STUB'
#!/bin/bash
case "$*" in
    *list-unit-files*|*is-active*|*cat*|*show*) exit 1 ;;
    *) echo "service $*" >> "$T/actions"; exit 1 ;;
esac
STUB
for name in sudo pkill killall nohup; do cp "$T/systemctl" "$T/$name"; done
printf '#!/bin/bash\nexit 1\n' > "$T/pgrep"
chmod +x "$T"/*
source <(sed '$d' upgrade.sh)
repo=router-for-me/CLIProxyAPI
for CPA_ARCH in amd64 aarch64; do
    for variant in default no-plugin; do
        suffix=''
        if [[ $variant == no-plugin ]]; then suffix=_no-plugin; fi
        name="CLIProxyAPI_8.1.44_linux_${CPA_ARCH}${suffix}.tar.gz"
        path="/$repo/releases/download/v8.1.44/$name"
        expected="v8.1.44|$name|https://github.com$path|v8.1.44"
        echo "{\"tag_name\":\"v8.1.44\",\"draft\":false,\"prerelease\":false,\"assets\":[{\"name\":\"$name\",\"browser_download_url\":\"https://github.com$path\"}]}" > "$T/api"
        sed 's/8\.1\.44/8.2.0/g' "$T/api" > "$T/new"
        printf '[%s,%s]' "$(cat "$T/new")" "$(cat "$T/api")" > "$T/latest"
        printf '<a href="%s">\n' "$path" > "$T/html"
        sed 's/8\.1\.44/8.2.0/g' "$T/html" > "$T/latesthtml"
        printf '<a href="/%s/releases/tag/v8.2.0"><a href="/%s/releases/tag/v8.1.44">' "$repo" "$repo" > "$T/list"
        for mode in api html; do
            [[ $(resolve_cpa_asset "$repo" "$CPA_ARCH" "$variant" legacy) == "$expected" ]]
            [[ $(resolve_cpa_asset "$repo" "$CPA_ARCH" "$variant" latest) == v8.2.0\|* ]]
            if [[ $mode == api ]]; then
                sed -i 's/"prerelease":false/"prerelease":true/' "$T/api"
                if resolve_cpa_asset "$repo" "$CPA_ARCH" "$variant" legacy; then exit 1; fi
                rm "$T/api" "$T/latest"
            fi
        done
        cp "$T/new" "$T/api"
        if resolve_cpa_asset "$repo" "$CPA_ARCH" "$variant" legacy; then exit 1; fi
        rm "$T/api"
        cp "$T/latesthtml" "$T/html"
        if resolve_cpa_asset "$repo" "$CPA_ARCH" "$variant" legacy; then exit 1; fi
        if download_cpa legacy "$variant" v8.1.44 "$name" "https://github.com$path.bad" "$T"; then exit 1; fi
    done
done
mkdir "$T/cliproxyapi"
# Bash 可执行文本模拟真实二进制的版本输出。无 shebang，避免被脚本的 wrapper 检测跳过。
bin=$T/cliproxyapi/cli-proxy-api
printf 'echo "CLIProxyAPI Version: $(cat "$T/version"), Commit: test"\n' > "$bin"
chmod +x "$bin"
echo 8.1.43 > "$T/version"
echo 8.0.0 > "$T/cliproxyapi/version.txt"
reject() {
    : > "$T/requests"
    if bash "$1" <<< "$2" > "$T/output" 2>&1; then cat "$T/output"; exit 1; fi
    grep -q "$3" "$T/output" || { cat "$T/output"; exit 1; }
    [[ ! -e $T/actions ]]
}
reject upgrade.sh $'1\n\n1' '未找到所选通道的 CPA 升级包'
grep -q 'tags/v8.1.44' "$T/requests"
reject manage.sh $'2\n1\n' '拒绝覆盖'
reject upgrade.sh $'2\n1\n~/newdir' '未找到所选通道的 CPA 安装包'
grep -q 'expanded_assets/v8.1.44' "$T/requests"
mkdir "$T/cpa-manager-plus"
reject upgrade.sh $'1\n2\n1\ny' '未找到所选通道的 CPA 升级包'
grep -q 'tags/v8.1.44' "$T/requests"
reject manage.sh $'2\n2\n~/newdir\ny' '未找到所选通道的 CPA 安装包'
grep -q 'tags/v8.1.44' "$T/requests"
echo unknown > "$T/version"
reject upgrade.sh $'1\n1\n1' '无法从 CPA'
echo 8.2.0 > "$T/version"
arch=$(uname -m)
case $arch in x86_64|amd64) arch=amd64 ;; *) arch=aarch64 ;; esac
for suffix in '' _no-plugin; do
    echo "<a href=\"/$repo/releases/download/v8.1.44/CLIProxyAPI_8.1.44_linux_${arch}${suffix}.tar.gz\">"
done > "$T/html"
reject upgrade.sh $'1\n1\n1' '拒绝降级'
reject manage.sh $'1\n2\n1' '拒绝降级'
[[ $(cat "$T/cliproxyapi/version.txt") == 8.0.0 ]]
echo 8.1.43 > "$T/version"
touch "$T/corrupt"
reject upgrade.sh $'1\n1\n1' '下载或校验失败'
grep -q '/download/v8.1.44/' "$T/requests"
[[ $(cat "$T/cliproxyapi/version.txt") == 8.0.0 ]]
# 未检测到面板时，明确确认才允许独立通道。
legacy_panel_present() { return 1; }
[[ $(choose_cpa_channel solo <<< y) == latest ]]
[[ $(choose_cpa_channel solo <<< '') == legacy ]]
[[ $(choose_cpa_channel suite <<< y) == legacy ]]
echo 'CPA PASS'
