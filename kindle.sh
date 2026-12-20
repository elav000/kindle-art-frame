#!/bin/bash
set -euo pipefail

usage() {
    printf '%s\n' \
        'Usage:' \
        '  kindle.sh art PHOTO [portrait|landscape] [--to HOST] [upload options]' \
        '  kindle.sh send HOST [upload options] [--] FILE...' \
        '' \
        'Upload options:' \
        '  --dir DIR      Existing absolute directory on the Kindle (default: /mnt/us/)' \
        '  --port PORT    SSH port (default: 2222)' \
        '  --legacy-scp   Use legacy SCP instead of SFTP' \
        '' \
        'HOST is a hostname or IP address. Uploads connect as root.' \
        'Art saves locally and uploads only with --to HOST.'
}

die() { printf 'kindle.sh: %s\n' "$*" >&2; exit 1; }

host=''
remote_dir=/mnt/us/
port=2222
legacy=0
upload_options=0

# Parse a single upload option (including the value if it takes one).
set_upload_option() {
    upload_options=1
    case "$1" in
        --dir)
            [[ $# -ge 2 && -n $2 ]] || die '--dir requires a directory'
            remote_dir=$2 ;;
        --port)
            [[ $# -ge 2 && -n $2 ]] || die '--port requires a port number'
            port=$2 ;;
        --legacy-scp) legacy=1 ;;
    esac
}

prepare_upload() {
    # SCP needs brackets around IPv6 literals; accept them with or without brackets.
    local address=$host
    case "$address" in
        \[*\]) address=${address:1:${#address}-2} ;;
    esac
    if [[ $address == *:* && $address =~ ^[0-9A-Fa-f:]+([.][0-9]+)*(%[A-Za-z0-9_.-]+)?$ ]]; then
        host="[$address]"
    elif [[ $address == "$host" && $address =~ ^[A-Za-z0-9][A-Za-z0-9_.-]*$ ]]; then
        host=$address
    else
        die "invalid hostname or IP: $host"
    fi
    [[ $port =~ ^[0-9]{1,5}$ ]] && (( 10#$port >= 1 && 10#$port <= 65535 )) || die "invalid SSH port: $port"
    port=$((10#$port))
    [[ $remote_dir = /* && $remote_dir != *$'\n'* && $remote_dir != *$'\r'* ]] || die '--dir must be an absolute Kindle directory'
    remote_dir="${remote_dir%/}/"
}

upload() {
    local file target="root@$host:"
    local cmd=(scp -P "$port")
    local sources=()
    if (( legacy )); then
        cmd+=(-O)
        # Legacy SCP passes the path via a remote shell; quote it there, not for SFTP.
        target+="'${remote_dir//\'/\'\\\'\'}'"
    else
        target+="$remote_dir"
    fi
    for file in "$@"; do
        [[ -f $file ]] || die "file not found: $file"
        # An absolute path makes dashes and colons in local filenames unambiguous.
        [[ $file = /* ]] || file="$PWD/$file"
        sources+=("$file")
    done
    "${cmd[@]}" -- "${sources[@]}" "$target"
}

art() {
    [[ $# -gt 0 ]] || die 'art requires a photo'
    local photo=$1 orientation='' to_set=0 result script_dir
    shift
    while [[ $# -gt 0 ]]; do
        case "$1" in
            portrait|landscape)
                [[ -z $orientation ]] || die 'specify the orientation only once'
                orientation=$1; shift ;;
            --to)
                [[ $# -ge 2 && -n $2 ]] || die '--to requires a hostname or IP'
                host=$2; to_set=1; shift 2 ;;
            --dir|--port) set_upload_option "$@"; shift 2 ;;
            --legacy-scp) set_upload_option "$@"; shift ;;
            *) die "unexpected art argument: $1" ;;
        esac
    done
    if (( to_set )); then
        prepare_upload
    elif (( upload_options )); then
        die 'upload options require --to HOST with art'
    fi

    script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
    if (( ! to_set )); then
        "$script_dir/kindle-art.sh" "$photo" "${orientation:-portrait}"
        return
    fi
    result=$("$script_dir/kindle-art.sh" "$photo" "${orientation:-portrait}")
    printf '%s\n' "$result"
    [[ $result = 'Saved: '* ]] || die 'converter did not report an output file'
    upload "${result#Saved: }"
}

send() {
    [[ $# -gt 0 ]] || die 'send requires a hostname or IP and at least one file'
    host=$1
    shift
    local files=()
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --dir|--port) set_upload_option "$@"; shift 2 ;;
            --legacy-scp) set_upload_option "$@"; shift ;;
            --) shift; files+=("$@"); break ;;
            -*) die "unknown option: $1 (put -- before filenames starting with -)" ;;
            *) files+=("$1"); shift ;;
        esac
    done
    [[ ${#files[@]} -gt 0 ]] || die 'send requires at least one file'
    prepare_upload
    upload "${files[@]}"
}

case "${1:-}" in
    art) shift; art "$@" ;;
    send) shift; send "$@" ;;
    -h|--help|help) usage ;;
    *) usage >&2; exit 1 ;;
esac
