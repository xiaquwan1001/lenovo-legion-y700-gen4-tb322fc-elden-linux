## #896 `LOCALVERSION=` 与 `.config` 里的 `CONFIG_LOCALVERSION` **叠加**，UTS 变成 `…-suspend-debug-vk189-suspend-g…`；而 `deploy-modules.sh` 用 `make kernelrelease` 推导 UTS（不含该 env）⇒ 模块装进另一个目录

**症状（2026-12-10 S1 抬基线 7.3.8 时）**

构建命令带了 `LOCALVERSION=-debug-vk189-suspend`，而树里的 `.config` 本来就有 `CONFIG_LOCALVERSION="-debug-vk189-suspend"`：

```
$ make -s kernelrelease          # 不带 env
7.3.8-debug-vk189-suspend-gab2e0847dca6
$ cat include/config/kernel.release   # 构建时带了 env
7.3.8-debug-vk189-suspend-debug-vk189-suspend-gab2e0847dca6
```

⇒ 内核对模块的期望目录是**双写**那一串，而 `scripts/deploy-modules.sh --from <树>` 推导 UTS 时**不继承调用方 env**
（它在自己的 shell 里跑 `make -s kernelrelease`）⇒ 装到单写目录，`find` 直接报「没有那个文件或目录」，
`local_n=0` 后 tar 为空。**判据：构建完先 `cat include/config/kernel.release`，再跟 `make -s kernelrelease` 逐字比**；
两串不一致就别往下部署（否则上机全是 probe deferring，见 #262）。

**正确写法（二选一，别同时给）**

- `.config` 已有 `CONFIG_LOCALVERSION` ⇒ 构建命令里**不要**再传 `LOCALVERSION=`（日常线就是这条）；
- 或者 `.config` 里留空、只在调用处传 `LOCALVERSION=`（此时所有构建入口都必须传同一个值）。

**为什么容易踩**：`scripts/env-build.sh` 的 `kbuild()` 有 `make … ${LOCALVERSION:+LOCALVERSION=$LOCALVERSION}`，
看起来"支持 env 覆盖"，但它**不会**清掉 `.config` 里的那份 ⇒ 两处叠加是静默的（编译、打包、符号守卫全绿，
只有 UTS 串变了）。同族坑：#262（LOCALVERSION 一改，设备上整棵模块树"消失"）、#332（UTS 写法）、#367（同 UTS 不同 config）。

**指针**：`reports/lts-738-s1-20261210.md` §3（本轮读数与返工经过）。
