#!/bin/sh
cd /home/xuqianhui/y700-elden || exit 1
P=reports/artifacts/review-r111-android-20261215/review_gpt.py
for f in \
  "stock512G:backup/HA2EXB0E-16+512/edl-20261118/gpt0-primary.bin" \
  "11-18-success:out/edl-supermin-20261118/gpt0-main.bin" \
  "11-18-2009-post:backup/HA2EXB0E-16+512/edl-apply-readback-20261118-200922/gpt0-primary.bin" \
  "11-20-2208:backup/HA2EXB0E-16+512/edl-20261120-2208/gpt0-primary.bin" \
  "current:out/android-gpt-audit-r111-20261215/verify/lun0-primary.bin"; do
  name=${f%%:*}; path=${f#*:}
  echo "===== $name ($path)"
  sha256sum "$path" 2>/dev/null | cut -c1-16 | sed 's/^/  sha256[:16]=/'
  python3 "$P" show "$path" | awk -F'\t' '
    NR==1{print "  "$0}
    $2=="super"||$2=="userdata"||$2=="metadata"||$2=="linux17"||$2=="pstoredump"||$2=="pstoreblk"||$2=="elden-super"||$2=="elden-data"||$2=="vbmeta_system_a"||$2=="vbmeta_system_b"{
      printf "  [%s] %-16s %-22s %s %s %s uniq=%.8s b6=%s\n",$1,$2,$3,$4,$5,$6,$7,$8
    }'
done
