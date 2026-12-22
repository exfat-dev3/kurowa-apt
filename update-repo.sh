#!/bin/sh
# Kurowa APT repository index updater.
# Usage: put .deb files in pool/main/, then run ./update-repo.sh
set -eu
cd "$(dirname "$0")"

for arch in amd64 arm64; do
  dir="dists/stable/main/binary-$arch"
  mkdir -p "$dir"
  apt-ftparchive packages pool/main > "$dir/Packages"
  # No Packages.gz: index is tiny and text-only pushes stay simple.
done

rm -f dists/stable/Release dists/stable/InRelease dists/stable/Release.gpg
tmp_release="$(mktemp)"
apt-ftparchive \
  -o APT::FTPArchive::Release::Origin="Kurowa" \
  -o APT::FTPArchive::Release::Label="Kurowa" \
  -o APT::FTPArchive::Release::Suite="stable" \
  -o APT::FTPArchive::Release::Codename="stable" \
  -o APT::FTPArchive::Release::Architectures="amd64 arm64" \
  -o APT::FTPArchive::Release::Components="main" \
  -o APT::FTPArchive::Release::Description="Kurowa apps for Ubuntu/Debian" \
  release dists/stable > "$tmp_release"
mv "$tmp_release" dists/stable/Release

# If a signing key exists, sign the Release file (InRelease + Release.gpg).
# Set KUROWA_REPO_KEY to the key id/fingerprint to enable signing.
if [ -n "${KUROWA_REPO_KEY:-}" ]; then
  gpg --batch --yes --default-key "$KUROWA_REPO_KEY" \
      --clearsign -o dists/stable/InRelease dists/stable/Release
  gpg --batch --yes --default-key "$KUROWA_REPO_KEY" \
      -abs -o dists/stable/Release.gpg dists/stable/Release
  echo "Signed with key $KUROWA_REPO_KEY"
else
  echo "Unsigned (set KUROWA_REPO_KEY to sign). Clients need [trusted=yes]."
fi

echo "Done. Packages:"
grep -h '^Package:' dists/stable/main/binary-amd64/Packages | sort -u
