#!/usr/bin/env bash
# Ask for the LUKS passphrase and cjmnuss's login password, print archinstall's
# creds JSON on stdout. Keep it off disk:
#   creds=$(./creds.sh) && archinstall --config fw13-fit.json --creds <(printf '%s' "$creds") --silent
# Prompts go to stderr; reads stdin, so the VM test can pipe the answers in.
set -euo pipefail

ask() {  # ask NAME LABEL: twice, no echo, non-empty
  local a b
  while :; do
    read -rsp "$2: " a; echo >&2
    read -rsp "$2 (again): " b; echo >&2
    if [ -z "$a" ]; then echo "empty, try again" >&2
    elif [ "$a" != "$b" ]; then echo "they differ, try again" >&2
    else printf -v "$1" '%s' "$a"; return
    fi
  done
}

ask luks 'LUKS passphrase'
ask login 'cjmnuss login password'
# printf is a builtin: the password never shows up in a process's argv
hash=$(printf '%s\n' "$login" | openssl passwd -6 -stdin)

# python for the JSON escaping (quotes, backslashes); env, not argv
LUKS=$luks HASH=$hash python3 -c '
import json, os
print(json.dumps({
    "encryption_password": os.environ["LUKS"],
    "users": [{"username": "cjmnuss", "sudo": True, "enc_password": os.environ["HASH"]}],
}))'
