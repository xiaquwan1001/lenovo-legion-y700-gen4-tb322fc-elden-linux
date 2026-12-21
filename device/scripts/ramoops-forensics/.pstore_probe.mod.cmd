savedcmd_pstore_probe.mod := printf '%s\n'   pstore_probe.o | awk '!x[$$0]++ { print("./"$$0) }' > pstore_probe.mod
