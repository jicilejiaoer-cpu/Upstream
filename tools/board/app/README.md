# 上游协作台 0.4.1

上游团队使用同一个云端看板。登录后可以发布和认领任务、查看前置依赖和进度。团队任务、成员资料和操作历史由云端保存。

- [云端协作台](https://zhaozhaoyue.top/qingshan/board/)
- [macOS 与 Windows 安装包及 SHA-256 校验文件](../installers/)
- 游戏仓库的 [AI 接入规范](../../../AGENTS.md) 和 [MCP 本地安装器](../mcp.py)

## 安装

在仓库运行 `git lfs pull --include="tools/board/installers/*"` 获取安装包。Apple 芯片 Mac 选择 arm64 DMG，Intel Mac 选择 x64 DMG。将应用拖入「应用程序」即可。Windows 选择与系统架构对应的 x64 或 arm64 EXE。校验值位于安装包目录的 `SHA256SUMS`。macOS 包使用临时签名，Windows 包未签名。

## 使用

打开本机的「上游协作台」App，用已有的云端账号和密码登录。默认测试账号为 `test1`、`test2`、`test3`。主看板和置顶小窗读取同一份云端数据。退出登录会收起小窗并回到登录页。已有会话须经云端验证才能恢复。网页版使用同一个账号和看板。网络中断时，重新连接后可继续提交。

团队任务显示每项的负责人、状态、完成百分比和开发前置。打开子任务可查看前置与后续任务、审阅人和进度记录。新建或编辑时可勾选多个前置，所有前置验收通过后才能开工。排期以相对工作日计算最早开始时间，箭头由前置指向后续。鼠标指向或键盘聚焦任务可突出相连的任务，点击查看详情。

我的任务包括本人负责和轮到本人审阅的工作。负责人更新 0–99% 进度并提交审阅。另一名指定成员通过后进度变为 100%，退回修改须填写意见。团队进度为各子任务完成百分比的算术平均，旁边列出已验收项数。悬浮窗优先显示待本人审阅和进行中的工作，点击条目返回最大化协作台。

工作记录可展开核对账号、渠道、版本与快照。删除任务保留原始记录，仍被其他任务依赖时须先调整依赖。查询访问记录独立分页。

## MCP

端点为 `https://zhaozhaoyue.top/qingshan/board/mcp`，支持 Streamable HTTP。仓库安装器将其接到本机 stdio harness。需要 Python 3.9 或更新版本，Windows 可用 `py -3`，macOS 可用 `python3`。在游戏仓库根目录运行以下命令，按提示用本人的协作台账号登录。

```sh
python3 tools/board/mcp.py install
```

密码在本机终端输入。安装器将会话写到当前用户配置目录，并合并仓库级 `.mcp.json`。harness 导入其中的 command 与 args 后重新载入。登录过期后重新运行安装命令。支持 HTTP 的客户端也可使用协作台账号密码的 HTTP Basic 认证，通过 HTTPS 连接。

| 工具 | 用法 |
| --- | --- |
| list_tasks / get_task | 查询版本、成员和任务，核对当前身份、前置与后续 |
| save_task | 新建或编辑，deps 为全部前置任务 ID 数组，例如 `["chen-test","charter-test"]`。空数组表示可独立开工 |
| claim_task | 以当前账号领取，版本冲突后重新读取 |
| update_progress / add_work_note | 记录实际百分比、GitHub PR 地址、提交或验证结果 |
| set_task_status | 提交 review，审阅人通过 done 或退回 doing |
| delete_task / list_history | 删除并按原任务 ID 追溯，kind=read 查询读取记录 |
| update_profile | 修改本人昵称、HTTPS 头像，登录账号固定 |

每次写入需要当前 revision 和新的 UUID requestId，重试同一次操作沿用该 UUID。

## 云端部署与验证

正式服务使用 `compose.cloud.yaml`，由 HTTPS 反向代理在 `/qingshan/board/` 下同时提供网页和 API。服务端通过 PostgreSQL 保存团队数据，浏览器只保留登录会话和界面偏好。

构建前运行 `npm ci`、`npm ci --prefix server` 和 `npm --prefix server run prisma:generate`。运行 `npm --prefix server test`、`npm run build` 和 `npm --prefix server run build` 验证修改。部署后可先检查 `/health` 的数据库状态，再用测试账号登录并载入团队看板。
