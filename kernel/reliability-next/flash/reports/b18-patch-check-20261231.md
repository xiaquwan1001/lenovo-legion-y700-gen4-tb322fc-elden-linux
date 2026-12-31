# B18 补丁格式核对（2026-12-31）

**4/4 与迁移前逐字节相同，3/4 可解析。** [11 月 13 日 libcamera 0001](../camera/patches/b18-flash-led-20261113/0001-libcamera-simple-expose-flash-subdevices-as-camera.patch#L36-L44) 的邮件分隔符后直接出现补丁正文，缺文件头；基线与迁后均在第 44 行返回 128。保留原件作历史对照，不直接应用。

仓根复核（只解析，不应用、不构建）：

~~~bash
base=c24fd58d7a9e98134ecfaf270754e318dce01f99
for file in kernel/reliability-next/flash/{camera,dts}/patches/b18-flash-led-*/*.patch; do
    old=$(git ls-tree -r --name-only "$base" -- kernel | grep -F "/${file#kernel/reliability-next/flash/}") || exit 1
    git show "$base:$old" | cmp - "$file" || exit 1
    LC_ALL=C git apply --numstat "$file" || printf 'rc=%s %s\n' "$?" "$file"
done
~~~

初版报 `error: patch fragment without header at line 44: @@ -341,6 +343,14 @@`。[11 月 17 日 libcamera 0001](../camera/patches/b18-flash-led-20261117/0001-libcamera-simple-expose-flash-subdevices-as-camera-controls.patch) 为 +142/−2；[11 月 13 日](../dts/patches/b18-flash-led-20261113/0002-arm64-dts-qcom-sm8750-lenovo-elden-add-flash-LED-NTC.patch)与[11 月 17 日](../dts/patches/b18-flash-led-20261117/0002-arm64-dts-qcom-sm8750-lenovo-elden-add-flash-LED-NTC.patch)的 DTS 均为 +32/−0。能解析不等于可应用到当前树，未上机、未部署。
