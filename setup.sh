#!/bin/sh
# Kurowa APT Repository setup
# Usage:
#   curl -fsSL https://exfat-dev3.github.io/kurowa-apt/setup.sh | sh
#   curl -fsSL https://exfat-dev3.github.io/kurowa-apt/setup.sh | sh -s -- --install
#     (--install also installs wassantask and xfce-ijikurimasu)
set -eu

REPO_URL="https://exfat-dev3.github.io/kurowa-apt"
KEY_URL="$REPO_URL/kurowa-archive-keyring.asc"
EXPECTED_FPR="B62409107FE28AB7085D74250519817D7E59A802"
KEYRING="${KUROWA_KEYRING_PATH:-/usr/share/keyrings/kurowa-archive-keyring.gpg}"
LIST_FILE="${KUROWA_LIST_PATH:-/etc/apt/sources.list.d/kurowa.list}"
INSTALL=0
[ "${1:-}" = "--install" ] && INSTALL=1

say() { printf '%s\n' "$*"; }
die() { printf 'エラー: %s\n' "$*" >&2; exit 1; }

command -v apt-get >/dev/null 2>&1 || die "apt-get が見つかりません。Ubuntu / Debian 系で実行してください。"

if [ "$(id -u)" -eq 0 ]; then
  SUDO=""
elif command -v sudo >/dev/null 2>&1; then
  SUDO="sudo"
else
  die "sudo がありません。root で実行してください。"
fi

# Make sure the tools we need exist (curl/wget, gpg, CA certificates).
need=""
command -v curl >/dev/null 2>&1 || command -v wget >/dev/null 2>&1 || need="$need curl"
command -v gpg >/dev/null 2>&1 || need="$need gnupg"
[ -e /etc/ssl/certs/ca-certificates.crt ] || need="$need ca-certificates"
if [ -n "$need" ]; then
  say "必要なツールを入れます:$need"
  $SUDO apt-get update
  # shellcheck disable=SC2086
  $SUDO apt-get install -y $need
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT INT TERM

say "署名鍵を取得しています..."
if command -v curl >/dev/null 2>&1; then
  curl -fsSL "$KEY_URL" -o "$tmp/key.asc"
else
  wget -qO "$tmp/key.asc" "$KEY_URL"
fi

fpr="$(gpg --batch --show-keys --with-colons "$tmp/key.asc" 2>/dev/null \
       | awk -F: '/^fpr:/{print $10; exit}')"
[ "$fpr" = "$EXPECTED_FPR" ] || die "鍵のフィンガープリントが一致しません (got: ${fpr:-none})"
say "鍵を確認しました: $fpr"

gpg --batch --yes --dearmor -o "$tmp/keyring.gpg" "$tmp/key.asc"
$SUDO mkdir -p "$(dirname "$KEYRING")" "$(dirname "$LIST_FILE")"
$SUDO install -m 0644 "$tmp/keyring.gpg" "$KEYRING"
printf 'deb [signed-by=%s] %s stable main\n' "$KEYRING" "$REPO_URL" \
  | $SUDO tee "$LIST_FILE" >/dev/null
say "リポジトリを登録しました: $LIST_FILE"

if [ "${KUROWA_SKIP_APT_UPDATE:-0}" != "1" ]; then
  $SUDO apt-get update
fi

if [ "$INSTALL" -eq 1 ]; then
  $SUDO apt-get install -y wassantask xfce-ijikurimasu
  say "完了！ wassantask と xfce-ijikurimasu を入れました。"
else
  say "完了！ あとはこれで入れられます:"
  say "  sudo apt install wassantask xfce-ijikurimasu"
fi
