# r108 lane E · MDSS-KRZK 回执

## 1 结论

- Krzysztof 对 v7 1/3 的疑问成立：v7 在共享 `mdss-common.yaml` 放宽 `resets` 到 2 枚，却没给
  其余 28 个单 reset 平台加限制；本系列里只有 SM8750 需要两枚 reset。
- 已实证唯一同时满足「SM8750 两枚合法 + 其余平台各自受限」的 schema 合法形态：共享 schema
  `minItems: 1` + 两条通用 description；28 个其余平台 schema 各加 `resets: maxItems: 1`；
  `qcom,sm8750-mdss.yaml` 加 `resets: minItems: 2` + example 两枚 reset。
- v8 修订备料已就地更新（**未外发，待发/待批**）；回信已实发（2026-12-15T05:51:48Z，
  MID `<179731390898.2248249.1404454949053631449@mail.ustc.edu.cn>`）。

## 2 产物

- 主报告：`reports/m8-krzysztof-r108-20261215.md`
- 门读数与原始日志：`reports/artifacts/mdss-krzysztof/gates.txt`、
  `reports/artifacts/mdss-krzysztof/{dt-doc-validate-all30.log,dt-binding-check-full-raw.log,dt-binding-check-recheck.log,dt-validate-positive-all.log,dt-validate-control-*.log,sm*-*.dts}`
- 备料目录：`patches/upstream/m8-mdss-v8-20261213/`（1/3 + cover 重出，2/3、3/3 不变；
  `README.md` / `GATES.md` / `BASELINE.tsv` / `SEND.sh` 已同步）
- 回信与 SENT 账：`out/mail-r108-mdss/SENT.md`、`out/mail-r108-mdss/reply-krzk-mdss.txt`、
  `out/mail-r108-mdss/logs/sent-reply-krzk-20261215T1358Z.txt`、
  `out/mail-r108-mdss/krzk-20261215-raw{,-14046}.eml`
- 其他日志副本：`out/upstream-r108-mdss/`、`out/mail-r108-mdss/{gates.txt,dt-logs/}`

## 3 关键数字

- 1/3 改动：30 文件，+92 −2（mdss-common 3/1；28 个平台各 3/0；sm8750 5/1）
- 全系列 diffstat：32 files changed, 95 insertions(+), 6 deletions(-)
- `dt-doc-validate`（mdss-common + 29 平台）：30/30 rc=0，0 字节
- 完整 `dt_binding_check`（5420 example）：0 条 meta error；唯一诊断 = 既有 `display/imx` 噪声
- `dt-validate` 数据层正例：29/29 mdss example dtb rc=0 / 0 字节
- 负控：sm8650 两枚 → `is too long`（from `qcom,sm8650-mdss.yaml`）；sm8750 一枚 →
  `is too short`；sm8750 三枚 → `is too long`；父还原单枚上限后 sm8750 两枚 → `is too long`
- checkpatch --strict：1/3 0E/0W/0C（281 行）、2/3 0E/0W/0C（16 行）、3/3 0E/0W/0C（9 行）
- msg-style：4 件全 GREEN；回信 reply 模式 GREEN（自有 6 行 / 引用 3 行）
- 回信：14 行 / 652 B / 纯 ASCII / 11 收件人；rate.py --check rc=0（7 键 clear）
- 指纹（sha256）：
  - cover `796513929104b8226351589944abbd82129e5c293a7f627f87e624ff22890a37`
  - 1/3 `66672fc7d9b76c7e4166719fc20c176a30fdc4feb8161c3a19d11029124b2e81`
  - 2/3 `b18c4de8ae7a293bea6120242b6414d88b5aaaf1a6d9509e3c9a9a8700f4803f`
  - 3/3 `8fd218682d5d349981adb807f9f9a94a833fbdbe820482e544382e46130e2bee`

## 4 复现命令

```bash
# 临时树（已 release；复现先重建）：
# bash scripts/tree-lease.sh take y700-elden:r108-mdss-krzysztof r108-mdss-dt \
#   --base ~/elden-cache/build/replay-20261129/pristine-7.3.6 --sha a2a317968 --ttl 86400
# git -C $TREE apply patches/upstream/m8-mdss-v8-20261213/v8-000[123]-*.patch
TREE=~/elden-cache/trees/active/r108-mdss-dt
# meta schema 30 份
cd $TREE && export PATH=$HOME/.local/bin:$PATH
for f in Documentation/devicetree/bindings/display/msm/mdss-common.yaml \
         $(grep -l mdss-common.yaml Documentation/devicetree/bindings/display/msm/qcom,*-mdss.yaml); do
  dt-doc-validate -u Documentation/devicetree/bindings "$f"
done
# 全套 binding check（判据看诊断文本，不看 rc）
make O=/tmp/r108-mdss-out -j$(nproc) dt_binding_check
# 数据层正例（29 个 example dtb）
PS=/tmp/r108-mdss-out/Documentation/devicetree/bindings/processed-schema.json
for d in /tmp/r108-mdss-out/Documentation/devicetree/bindings/display/msm/qcom,*-mdss.example.dtb; do
  dt-validate -s $PS "$d"
done
# 负控（dts 在 reports/artifacts/mdss-krzysztof/，dtb 同 out/upstream-r108-mdss/）
dt-validate -s $PS out/upstream-r108-mdss/sm8650-two-resets.dtb      # is too long (own schema)
dt-validate -s $PS out/upstream-r108-mdss/sm8750-three-resets.dtb    # is too long
dt-validate -s $PS out/upstream-r108-mdss/sm8750-one-reset.dtb       # is too short
# 补丁门
for p in patches/upstream/m8-mdss-v8-20261213/v8-000[123]-*.patch; do
  git -C ~/elden-cache/wt/lts-74 apply --check "$PWD/$p"
  ~/elden-cache/wt/lts-74/scripts/checkpatch.pl --no-tree --strict < "$p" | grep '^total:'
done
python3 scripts/msg-style-check.py patches/upstream/m8-mdss-v8-20261213/
# 回信检查
python3 scripts/msg-style-check.py --reply out/mail-r108-mdss/reply-krzk-mdss.txt
```
