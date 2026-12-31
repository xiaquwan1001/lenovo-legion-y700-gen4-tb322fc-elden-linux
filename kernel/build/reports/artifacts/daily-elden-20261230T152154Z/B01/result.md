# B01 1/1

elden-20261230T152154Z · vk216 · [成品身份](../B01/identity.tsv) · [本次重放与编译复核](../recheck.txt) · 无真机 boot_id（主机项）。

[identity.tsv](identity.tsv) `94a54547b84fe65085b75874ea4a89a837fbfd279ffb72c08700e2c399697d54`。独立树 26/26 逐件重放，12/9 槽并行 build-kernel.sh，候选 Image.gz dtbs modules、反例 Image，均 rc=0、零新增诊断。NEG b90c29f486d2 仅撤 v3，[配置](final.config.txt) 字节相等；[O_DIRECT](assets.tsv) 9/9。--update 新增 1 改 0，--check=1（旧账 54 行）、--gate=0（旧 2 条 FAIL），前后输出均 cmp=0，新行 clean ok。
