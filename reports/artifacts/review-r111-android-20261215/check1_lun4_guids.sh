#!/bin/sh
cd /home/xuqianhui/y700-elden || exit 1
P=reports/artifacts/review-r111-android-20261215/review_gpt.py
for f in \
  "stock:backup/official-rom-15.10.259/gpt_main4.bin" \
  "11-17-T1:backup/HA2EXB0E-16+512/edl-20261118/gpt4-primary.bin" \
  "11-18-success:out/edl-supermin-20261118/gpt4-main.bin" \
  "11-20-2208:backup/HA2EXB0E-16+512/edl-20261120-2208/gpt4-primary.bin" \
  "11-20-2235:backup/HA2EXB0E-16+512/edl-20261120-2235/gpt4-primary.bin" \
  "r110-pre:backup/android-a-slot-r110-20261215/pre/lun4-gpt-primary.bin" \
  "current:out/android-gpt-audit-r111-20261215/verify/lun4-primary.bin"; do
  name=${f%%:*}; path=${f#*:}
  echo "===== $name ($path)"
  sha256sum "$path" 2>/dev/null | cut -c1-16 | sed 's/^/  sha256[:16]=/'
  python3 "$P" show "$path" | awk -F'\t' '
    NR==1{print "  "$0}
    $2=="boot_a"{ba=$6; baa=$7} $2=="abl_a"{aa=$6; aaa=$7}
    $2=="boot_b"{bb=$6; bbb=$7} $2=="abl_b"{ab=$6; abb=$7}
    END{
      printf "  boot_a.type=%s abl_a.type=%s  a_equal=%s\n", ba, aa, (ba==aa?"YES(illegal)":"no(legal)");
      printf "  boot_b.type=%s abl_b.type=%s  b_equal=%s\n", bb, ab, (bb==ab?"YES(illegal)":"no(legal)");
      printf "  boot_a.uniq=%s abl_a.uniq=%s boot_b.uniq=%s abl_b.uniq=%s\n", baa, aaa, bbb, abb
    }'
done
