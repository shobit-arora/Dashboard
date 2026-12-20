#!/usr/bin/env bash
# Pulls fresh calendar and photo data into the site before each deploy.
# Usage: fetch_data.sh <output_dir>
# Needs ALBUM_URL in the environment (the shared Google Photos album link).
set -u
OUT="${1:?output dir required}"
mkdir -p "$OUT"

UA="Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124 Safari/537.36"

fetch_ics () {
  local src="$1" name="$2" url
  case "$src" in
    http*) url="$src" ;;
    *)     url="https://calendar.google.com/calendar/ical/${src}/public/basic.ics" ;;
  esac
  if curl -sfL --retry 3 --max-time 60 -A "$UA" "$url" -o "$OUT/$name.tmp" \
     && grep -q "BEGIN:VCALENDAR" "$OUT/$name.tmp"; then
    mv "$OUT/$name.tmp" "$OUT/$name"
    echo "Calendar OK: $name ($(grep -c 'BEGIN:VEVENT' "$OUT/$name") events)"
  else
    rm -f "$OUT/$name.tmp"
    echo "::warning::Calendar fetch failed: $name. Check that it is still public."
  fi
}

fetch_ics "shashilandshobit%40gmail.com"                                   "cal-family.ics"
# HCEPTA comes straight from the PTA site (webcal:// link, fetched over https)
fetch_ics "https://hcepta.membershiptoolkit.com/subscription/9e5b53c77947f2058af9304ca0b5fc1e685635ba42d90e420db057c7c08125ce/cal/17749" "cal-hcepta.ics"

# Google Photos shared album: pull the photo links out of the public album page
if [ -n "${ALBUM_URL:-}" ]; then
  if curl -sfL --retry 3 --max-time 60 -A "$UA" "$ALBUM_URL" -o /tmp/album.html; then
    grep -oE 'https://lh3\.googleusercontent\.com/pw/[A-Za-z0-9_-]+' /tmp/album.html \
      | awk '!seen[$0]++' > /tmp/photos.txt
    python3 -c "import json,sys; print(json.dumps([l.strip() for l in open('/tmp/photos.txt') if l.strip()]))" \
      > "$OUT/photos.json"
    echo "Album OK: $(wc -l < /tmp/photos.txt) photos"
  else
    echo "::warning::Album fetch failed. Check that the album link is still shared."
  fi
else
  echo "No ALBUM_URL set; dashboard will use the repo photos."
fi
