#!/bin/sh
# Kurowa APT Repository setup (zenity GUI installer / CLI fallback)
# Usage:
#   curl -fsSL https://exfat-dev3.github.io/kurowa-apt/setup.sh | sh
#     Desktop with zenity: GUI installer (choose packages in a checklist).
#     No GUI: registers the repository only.
#   ... | sh -s -- --install   CLI: also install both apps
#   ... | sh -s -- --gui       force GUI (installs zenity if missing)
#   ... | sh -s -- --no-gui    force CLI
set -eu

REPO_URL="https://exfat-dev3.github.io/kurowa-apt"
KEY_URL="$REPO_URL/kurowa-archive-keyring.asc"
EXPECTED_FPR="B62409107FE28AB7085D74250519817D7E59A802"
KEYRING="${KUROWA_KEYRING_PATH:-/usr/share/keyrings/kurowa-archive-keyring.gpg}"
LIST_FILE="${KUROWA_LIST_PATH:-/etc/apt/sources.list.d/kurowa.list}"
ALL_PACKAGES="wassantask xfce-ijikurimasu"
PACKAGES=""
GUI_MODE="auto"
for arg in "$@"; do
  case "$arg" in
    --install) PACKAGES="$ALL_PACKAGES" ;;
    --gui) GUI_MODE="on" ;;
    --no-gui) GUI_MODE="off" ;;
    *) printf '不明なオプション: %s\n' "$arg" >&2; exit 2 ;;
  esac
done

say() { printf '%s\n' "$*"; }

command -v apt-get >/dev/null 2>&1 || {
  printf 'エラー: apt-get が見つかりません。Ubuntu / Debian 系で実行してください。\n' >&2
  exit 1
}

# Decide GUI or CLI.
GUI=0
if [ "$GUI_MODE" != "off" ] && { [ -n "${DISPLAY:-}" ] || [ -n "${WAYLAND_DISPLAY:-}" ]; }; then
  if command -v zenity >/dev/null 2>&1; then
    GUI=1
  elif [ "$GUI_MODE" = "on" ]; then
    GUI=1  # zenity gets installed below
  fi
fi

# Privilege escalation: root > pkexec (GUI password dialog) > sudo.
if [ "$(id -u)" -eq 0 ]; then
  SUDO=""
elif [ "$GUI" -eq 1 ] && command -v pkexec >/dev/null 2>&1; then
  SUDO="pkexec"
elif command -v sudo >/dev/null 2>&1; then
  SUDO="sudo"
else
  printf 'エラー: sudo / pkexec がありません。root で実行してください。\n' >&2
  exit 1
fi

if [ "$GUI" -eq 1 ] && ! command -v zenity >/dev/null 2>&1; then
  say "zenity を入れます..."
  $SUDO apt-get update
  $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y zenity
fi

die() {
  printf 'エラー: %s\n' "$*" >&2
  if [ "$GUI" -eq 1 ]; then
    zenity --error --title="Kurowa APT Repository" --text="$*" 2>/dev/null || true
  fi
  exit 1
}

# --- GUI dialogs -----------------------------------------------------------
if [ "$GUI" -eq 1 ]; then
  if ! zenity --question --title="Kurowa APT Repository" --width=420 \
      --ok-label="セットアップする" --cancel-label="やめる" \
      --text="Kurowa APT Repository をこのPCに登録します。\n\n署名鍵フィンガープリント:\n$EXPECTED_FPR\n\n途中で管理者パスワードを聞かれます。"; then
    say "キャンセルしました。"
    exit 0
  fi
  selected="$(zenity --list --checklist --title="Kurowa APT Repository" \
    --width=520 --height=260 \
    --text="一緒に入れるアプリを選んでね（選ばなければリポジトリ登録だけ）" \
    --ok-label="インストール" --cancel-label="やめる" \
    --column="入れる" --column="パッケージ" --column="説明" \
    --separator=" " \
    TRUE  wassantask        "プロセス監視タスクマネージャー" \
    TRUE  xfce-ijikurimasu  "Xfce 隠し設定ツール")" || {
    say "キャンセルしました。"
    exit 0
  }
  # Validate selection against the known package list.
  PACKAGES=""
  for pkg in $selected; do
    case " $ALL_PACKAGES " in
      *" $pkg "*) PACKAGES="$PACKAGES $pkg" ;;
    esac
  done
  PACKAGES="${PACKAGES# }"
fi

# --- Actual work -----------------------------------------------------------
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT INT TERM

do_work() {
  need=""
  command -v curl >/dev/null 2>&1 || command -v wget >/dev/null 2>&1 || need="$need curl"
  command -v gpg >/dev/null 2>&1 || need="$need gnupg"
  [ -e /etc/ssl/certs/ca-certificates.crt ] || need="$need ca-certificates"
  if [ -n "$need" ]; then
    say "必要なツールを入れます:$need"
    $SUDO apt-get update
    # shellcheck disable=SC2086
    $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y $need
  fi

  say "署名鍵を取得しています..."
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL "$KEY_URL" -o "$tmp/key.asc"
  else
    wget -qO "$tmp/key.asc" "$KEY_URL"
  fi

  fpr="$(gpg --batch --show-keys --with-colons "$tmp/key.asc" 2>/dev/null \
         | awk -F: '/^fpr:/{print $10; exit}')"
  [ "$fpr" = "$EXPECTED_FPR" ] || {
    say "エラー: 鍵のフィンガープリントが一致しません (got: ${fpr:-none})"
    return 1
  }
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

  if [ -n "$PACKAGES" ]; then
    say "インストール中: $PACKAGES"
    # shellcheck disable=SC2086
    $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y $PACKAGES
  fi
}

if [ "$GUI" -eq 1 ]; then
  ( do_work >"$tmp/log" 2>&1 || echo $? >"$tmp/status"
    [ -f "$tmp/status" ] || echo 0 >"$tmp/status" ) \
    | zenity --progress --pulsate --auto-close --no-cancel \
        --title="Kurowa APT Repository" --width=420 \
        --text="セットアップ中... しばらく待ってね" || true
  cat "$tmp/log"
  status="$(cat "$tmp/status" 2>/dev/null || echo 1)"
  if [ "$status" != "0" ]; then
    zenity --error --title="Kurowa APT Repository" --width=520 \
      --text="セットアップに失敗しました。\n\n$(tail -n 8 "$tmp/log")" || true
    exit "$status"
  fi
  if [ -n "$PACKAGES" ]; then
    msg="完了！ リポジトリ登録と $PACKAGES のインストールが終わったよ。"
  else
    msg="完了！ リポジトリを登録したよ。\n\nアプリは次で入れられます:\nsudo apt install wassantask xfce-ijikurimasu"
  fi
  zenity --info --title="Kurowa APT Repository" --width=420 --text="$msg" || true
  say "完了！"
else
  do_work || die "セットアップに失敗しました。"
  if [ -n "$PACKAGES" ]; then
    say "完了！ $PACKAGES を入れました。"
  else
    say "完了！ あとはこれで入れられます:"
    say "  sudo apt install wassantask xfce-ijikurimasu"
  fi
fi
