## #798 droidloom 的 cell 入口二进制是 `/usr/bin/droidloom-supervisor`，不是 `droidloomd`：只换 droidloomd 会**静默不生效**

**日期**：2026-11-30（T57 R1 实验中发现，physical-exec lane 自报 + 父代理按 sha/挂载数复核）

### 事实

- cell 的启动链是 `unshare … /usr/bin/droidloom-supervisor development-enter`，
  `enter_development_cell()`（`runtime/droidloom-supervisor/src/development.rs`）**只编进 `droidloom-supervisor`**。
- 因此改了 `development.rs` 后**只替换 `/usr/bin/droidloomd`**：进程照起、cell 照进、日志无错，
  但改动**完全不生效**（实测：mounts 计数仍是 92，与改前逐字相同）。
- 两件一起换（`droidloomd` + `droidloom-supervisor`）后改动才生效（92→31）。

### 判据（分辨「编进去了没」）

```bash
ssh elden-root 'sha256sum /usr/bin/droidloomd /usr/bin/droidloom-supervisor'
# 两件都必须是新 sha；只有一件变 = 改动不会生效
# 再看行为面：cell 内 adb shell 'grep -c droidloom /proc/self/mounts'  应随改动变化
```

### 处置

`archive/20261219-reports-old/droidloom-54-rebuild-20261129.md` §5.1/§5.2 的替换清单漏了 `droidloom-supervisor`；
今后**任何 `development.rs` 改动必须两件同批换**，并在部署后立刻用行为面读数确认（不要以「unit active」当成功）。

全账 = `archive/20261219-reports-old/t57-r1-mounts-20261130.md`、`archive/20261219-reports-old/t57-r0-selinux-refuted-20261130.md`。
