# Kurowa APT Repository

Ubuntu / Debian 用の自作 APT リポジトリ。
GitHub Pages で公開中: https://exfat-dev3.github.io/kurowa-apt/

## 入っているパッケージ

- `wassantask` 1.0.1 — プロセス監視タスクマネージャー
- `xfce-ijikurimasu` 1.0.1 — Xfce 隠し設定ツール

どちらも Architecture: all なので amd64 / arm64 両方で使える。

## 使い方（かんたん）

```sh
curl -fsSL https://exfat-dev3.github.io/kurowa-apt/setup.sh | sh
sudo apt install wassantask xfce-ijikurimasu
```

デスクトップ環境（zenity あり）では対話型インストーラーが開いて、
入れるアプリをチェックリストで選べる。GUI が無い環境では自動で
CLI モードになる（`--no-gui` で強制 CLI、`--gui` で強制 GUI）。
アプリまで一気に入れる CLI は `| sh -s -- --install`。
setup.sh は署名鍵のフィンガープリントを確認してから登録する。
公開しているのは公開鍵（kurowa-archive-keyring.asc）だけで、
秘密鍵は公開していない。
中身が気になる場合はブラウザで setup.sh を開いて読んでから実行してね。

## 使い方（手動）

```sh
curl -fsSL https://exfat-dev3.github.io/kurowa-apt/kurowa-archive-keyring.asc \
  | sudo gpg --dearmor -o /usr/share/keyrings/kurowa-archive-keyring.gpg
echo "deb [signed-by=/usr/share/keyrings/kurowa-archive-keyring.gpg] https://exfat-dev3.github.io/kurowa-apt stable main" \
  | sudo tee /etc/apt/sources.list.d/kurowa.list
sudo apt update
sudo apt install wassantask xfce-ijikurimasu
```

署名鍵フィンガープリント:
`B624 0910 7FE2 8AB7 085D 7425 0519 817D 7E59 A802`

## パッケージの追加・更新（管理者向け）

1. `.deb` を `pool/main/` に入れる（古い版は消してよい）
2. `KUROWA_REPO_KEY=<鍵ID> ./update-repo.sh` を実行する
3. 変更を push する（GitHub Pages に自動反映）

秘密鍵は公開しないこと。失くしたら新しい鍵を作って
利用者全員に公開鍵を入れ直してもらう必要がある。
