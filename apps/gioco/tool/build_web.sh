#!/usr/bin/env bash
# Produce only a staging artifact. No deploy and no production credentials.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
base_href="${1:-/}"
[[ "$base_href" =~ ^/[a-zA-Z0-9/_-]*$ && "$base_href" == */ ]] || {
  echo 'Il percorso base deve iniziare e finire con /.' >&2
  exit 2
}
flutter pub get
flutter build web --release --base-href "$base_href" --dart-define=ALLUSIVE_ASSET_CHUNKS=true
python3 tool/archivio_web.py build/web/assets/assets/dati/affinita.bin
find build/web -type f -size +25M -print | {
  if read -r oversized; then printf 'Asset troppo grande: %s\n' "$oversized" >&2; exit 1; fi
}
echo 'Pronto il pacchetto di test in apps/gioco/build/web (non pubblicato).'
