# Run with LC_ALL=C on the stopped process's complete stdout + stderr, never grep -m1.
# Do not export unrelated output, addresses or a malformed marker as a good event.
/T383|D383|on_close_request/ {
    if ($0 == "on_close_request") { signals++; print }
    else if ($0 ~ /^T383 [0-9]+ [0-9]+ [a-z0-9 =-]+$/) print
    else fatal++
}
/showing the Dialog/ { shows++ }
/hiding the Dialog/ { hides++ }
/dismissing the Dialog/ { calls++ }
/JNI DETECTED|NoSuchMethod|Fatal signal|SIGABRT|SIGSEGV|Exception in thread/ { fatal++ }
/[Ee]rror|Exception|FATAL|Fatal|failed|not found/ { diagnostics++ }
END {
    printf "show=%d hide=%d dismiss_call=%d close_request=%d fatal=%d diagnostics=%d\n", \
           shows, hides, calls, signals, fatal, diagnostics
}
