savedcmd_pstore_pat.mod := printf '%s\n'   pstore_pat.o | awk '!x[$$0]++ { print("./"$$0) }' > pstore_pat.mod
