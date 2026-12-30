# Droidloom [#206](https://github.com/denialwm/droidloom/issues/206) · PipeWire 相机枚举与朝向

2026-12-28 15:21:27 UTC，由 `xiaquwan1001` 经用户确认发布 **1 条 Issue**。GitHub API 回读标题和正文与[投递原文](issue.md)一致。用户追加确认后，15:25:36 UTC 在同一条 Issue 发布 [1 条补丁评论](https://github.com/denialwm/droidloom/issues/206#issuecomment-8155106451)，回读与[评论原文](patch-comment.md)一致。两处均含 AI 辅助披露。读回时状态 open、评论数 1。

- 标题：PipeWire: libcamera sources without a framerate are skipped and facing can be lost
- 正文 SHA-256（LF，无末尾换行）：`0507179733253e0cc33b98b6aa42c69b80132795ba427b62050a2fda481a6b2f`
- 评论 SHA-256（LF，无末尾换行）：`0cd1a0d390064ad35a3ae5742c4a3b24a710b90c71104f523f050a297d3450c7`
- [GitHub Gist](https://gist.github.com/xiaquwan1001/0751d25825fe1ef996780dffeb896086) · [固定版本 ZIP](https://gist.github.com/xiaquwan1001/0751d25825fe1ef996780dffeb896086/archive/5b21b7f66e4b69abe5458c6a2b8d00e259dcae17.zip) · [补丁校验值](../../../reports/artifacts/camera-capture-20261228/attachments.sha256)
- [实机对照与测试](../../../reports/droidloom-74-camera-20261228.md) · [查重与基点](../../../reports/artifacts/camera-capture-20261228/upstream.txt) · [跟踪表](../../../../upstream/versions/upstream-watch.tsv)

附件路径：gh 2.108.0 的 `--attach` 仅支持图片和视频；GitHub [Issue artifact API](https://docs.github.com/en/rest/issues/artifacts) 的 POST 返回 404，GET 列表为空。改为同一评论链接 GitHub Gist 的两个独立原文件与一个 ZIP，不另开 Issue/PR。未登录下载后两份原件和 ZIP 内两份文件均与本地补丁逐字节一致。Gist 归档有目录前缀，整包哈希与本地平铺 ZIP 不同；以两枚补丁的 SHA-256 为准。

只读复查：

```sh
gh api repos/denialwm/droidloom/issues/206 --jq '[.html_url,.state,.title,.comments] | @tsv'
gh api repos/denialwm/droidloom/issues/comments/8155106451 | jq -j '.body | gsub("\r\n"; "\n")' | sha256sum
gh api repos/denialwm/droidloom/issues/206 | jq -j '.body | gsub("\r\n"; "\n")' | sha256sum
```
