# D8 落地：Mobian CI 交叉构建修好（fork 模板 + 一行 `-a arm64`）

> 时间：2026-12-04 20:2x–20:3x CST（UTC 12:1x–12:2x）。用户 20:2x 批准 salsa 外部写。
> 定因来自第十三轮 lane a：`archive/20261219-reports-old/t106-mobian-ci-20261204.md`。

## 1. 改了什么（可在 salsa 上复核）

| 对象 | 变化 | 复核入口 |
|---|---|---|
| fork `xuqianhui/packaging-tools`（id 120916，上游 `Mobian-team/packaging-tools` id 71379） | 提交 `4f42885`：① `ci/simple-ci.yml` 交叉分支加 `DPKG_BUILD_ARCH_OPTS="-a arm64"`，`dpkg-buildpackage` 行改用 `${DPKG_BUILD_ARCH_OPTS:-}`；② `mobian-ci.yml` 里 4 处子流水线 `remote:` URL 由硬编码 `Mobian-team/packaging-tools` 改为 `${MOBIAN_CI_PACKAGING_TOOLS:-Mobian-team/packaging-tools}`（默认值保持上游行为） | https://salsa.debian.org/xuqianhui/packaging-tools/-/commit/4f42885 |
| 本仓 `xuqianhui/qcom-linux`（id 120653） | ① 新增项目变量 `MOBIAN_CI_PACKAGING_TOOLS=xuqianhui/packaging-tools`；② `ci_config_path`：`mobian-ci.yml@Mobian-team/packaging-tools` → **`mobian-ci.yml@xuqianhui/packaging-tools`** | `GET /api/v4/projects/120653` 的 `ci_config_path`、`/variables` |

为什么必须两处都改：`mobian-ci.yml` 生成子流水线时**硬编码**上游 namespace 的 `ci/simple-ci.yml` URL
（只用 `CI_CONFIG_PATH` 冒号后的片段替换 branch 名），所以只把 `ci_config_path` 指到 fork 并不能让子流水线用上 fork 的模板。

## 2. 实测证据（改前 / 改后）

| 判据 | 改前（job 10766710，pipeline 1229028） | 改后（job 10771730，pipeline 1229766 → 子 1229767） |
|---|---|---|
| 交叉 job 里的 `dpkg-buildpackage` 行 | `eatmydata dpkg-buildpackage --build=${DB_BUILD_TYPE}` | `eatmydata dpkg-buildpackage ${DPKG_BUILD_ARCH_OPTS:-} --build=${DB_BUILD_TYPE}` |
| `dpkg-buildpackage: info: host architecture` | **amd64** | **arm64** |
| `dh_listpackages` 结果 | `for package in ; do`（空） | 正常构建（日志已进入内核编译：`DTC arch/arm64/boot/dts/...`） |
| 结局 | `dpkg-genbuildinfo: error: binary build with no binary artifacts found`（exit 25，5364 s） | 进行中（pipeline 1229766，预计 ≈1.5 h） |

子流水线里两条 `remote:` include 已确认指向 fork（`https://salsa.debian.org/xuqianhui/packaging-tools/-/raw/master/ci/{common-ci,simple-ci}.yml`）。

复跑命令：

```sh
TOK=$(secret-tool lookup server debian)
curl -sS --noproxy '*' -H "PRIVATE-TOKEN: $TOK" \
  'https://salsa.debian.org/api/v4/projects/120653/pipelines/1229766/jobs'
curl -sS --noproxy '*' -H "PRIVATE-TOKEN: $TOK" \
  'https://salsa.debian.org/api/v4/projects/120653/jobs/10771730/trace' \
  | sed 's/\x1b\[[0-9;]*m//g' | grep -E 'host architecture|dpkg-buildpackage \$\{'
```

## 3. 回退路径（一条命令级）

```sh
# 1) CI 配置回上游模板
curl -sS -X PUT -H "PRIVATE-TOKEN: $TOK" 'https://salsa.debian.org/api/v4/projects/120653' \
  --data-urlencode 'ci_config_path=mobian-ci.yml@Mobian-team/packaging-tools'
# 2) 删掉项目变量（模板回上游后不再用）
curl -sS -X DELETE -H "PRIVATE-TOKEN: $TOK" \
  'https://salsa.debian.org/api/v4/projects/120653/variables/MOBIAN_CI_PACKAGING_TOOLS'
```
fork 本身可以留着（不影响上游）；上游模板若自己修了，我们也能直接回退。

## 4. 后续（未做，需批准或等结果）

- **等 1229766 跑完**：绿 ⇒ D8 结项、T106 的「MR 投递前必须绿」解除；红 ⇒ 取新首错再定因（可能是 kernel 侧正式编译错误，与本次 CI 配置无关）。
- **可选上游贡献**：`mobian-ci.yml` 的 `MOBIAN_CI_PACKAGING_TOOLS` 是通用参数（无产品名、默认值不变），加上 `simple-ci.yml` 的 `-a arm64` 同样是通用修法，可以合成一个 MR 给 `Mobian-team/packaging-tools`（**未投**，需 §7 批准）。
- 边界：本改动只影响我们自己 fork 的 CI 路径；未触碰 `Mobian-team` 的任何对象（未评论、未建 MR、未改分支）。

## ★2026-12-05 验收（D8 结项）

| 判据 | 读数 | 命令 |
|---|---|---|
| 父流水线 | `1229766` **success**（`mobian-sm8750-7.2` @ `064079b8`，12-04T13:38:39Z 收尾） | `GET /projects/120653/pipelines/1229766` |
| 子流水线（foreign CI） | `1229767` **success**（同 sha，12-04T13:38:38Z） | `GET /projects/120653/pipelines/1229767` |
| build-arm64-cross | job `10771730` **success**，artifacts `build-arm64-cross_mobian-sm8750-7.2.zip` | `GET /pipelines/1229767/jobs` |
| **产物（原缺陷判据）** | zip 47 886 637 B / 6 项 / **2 枚 arm64 deb**：`linux-image-7.2-sm8750_7.2.15-1_arm64.deb`（38 554 400 B）、`linux-headers-7.2-sm8750_7.2.15-1_arm64.deb`（9 129 920 B） | `GET /jobs/10771730/artifacts` → `unzip -l` |

⇒ 12-04 的 `dpkg-genbuildinfo: error: binary build with no binary artifacts found` **不再出现**，交叉构建真的产出了 arm64 二进制包。
台账 `D8` = done（回退路径仍按本文 §3：把 `ci_config_path` 清空即回上游模板）。
