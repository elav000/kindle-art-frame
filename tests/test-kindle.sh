#!/bin/bash
set -euo pipefail

base=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
cli="$base/kindle.sh"
fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
[[ -x $cli ]] || fail "missing executable $cli"

tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
mkdir "$tmp/bin"
export SCP_CALL="$tmp/call"
export PATH="$tmp/bin:$PATH"
cat > "$tmp/bin/scp" <<'EOF'
#!/bin/bash
printf '%s\n' "$@" > "$SCP_CALL"
exit "${SCP_STATUS:-0}"
EOF
chmod +x "$tmp/bin/scp"
cd "$tmp"
: > 'photo one.png'
: > 'a:b.epub'
: > '-notes.txt'

assert_scp() { diff -u <(printf '%s\n' "$@") "$SCP_CALL"; }
reject() {
    rm -f "$SCP_CALL"
    if "$cli" "$@" > /dev/null 2>&1; then fail "unexpected success: $*"; fi
    [[ ! -e $SCP_CALL ]] || fail "rejected input still invoked scp: $*"
}

"$cli" send kindle-frame.local -- 'photo one.png' a:b.epub -notes.txt
assert_scp -P 2222 -- "$tmp/photo one.png" "$tmp/a:b.epub" "$tmp/-notes.txt" 'root@kindle-frame.local:/mnt/us/'
"$cli" send 192.0.2.10 --port 22 --legacy-scp --dir '/mnt/us/art work' a:b.epub
assert_scp -P 22 -O -- "$tmp/a:b.epub" "root@192.0.2.10:'/mnt/us/art work/'"
"$cli" send fe80::1234%en0 --dir "/mnt/us/Kid's Art/" a:b.epub
assert_scp -P 2222 -- "$tmp/a:b.epub" "root@[fe80::1234%en0]:/mnt/us/Kid's Art/"
reject send -oProxyCommand=bogus a:b.epub
reject send kindle-frame.local --port 65536 a:b.epub
reject send kindle-frame.local --port 0 a:b.epub
reject send kindle-frame.local --dir relative a:b.epub
reject send kindle-frame.local a:b.epub missing
reject art 'photo one.png' --dir /mnt/us
reject art 'photo one.png' --port 22
reject send kindle-frame.local

magick -size 16x16 gradient: art.png
"$cli" art art.png
[[ $(magick identify -format '%wx%h' art-kindle-portrait.png) = 1072x1448 ]]
[[ ! -e $SCP_CALL ]] || fail 'local-only art invoked scp'
"$cli" art art.png landscape --to kindle-frame.local --dir /mnt/us/artwork
[[ $(magick identify -format '%wx%h' art-kindle-landscape.png) = 1448x1072 ]]
assert_scp -P 2222 -- "$tmp/art-kindle-landscape.png" 'root@kindle-frame.local:/mnt/us/artwork/'
rm art-kindle-landscape.png
status=0
SCP_STATUS=17 "$cli" art art.png landscape --to kindle-frame.local --port 22 --legacy-scp || status=$?
[[ $status = 17 && -s art-kindle-landscape.png ]] || fail 'art upload failure lost the file or the SCP exit status'
assert_scp -P 22 -O -- "$tmp/art-kindle-landscape.png" "root@kindle-frame.local:'/mnt/us/'"
printf 'Kindle CLI tests passed\n'
