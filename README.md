# Claude Code → Apple Watch 通知方案

把 Claude Code 的"任务完成"事件，通过 [Bark](https://github.com/Finb/Bark) → APNs 推送到 iPhone，自动镜像到 Apple Watch（手腕震动 + 屏幕亮起）。

> 适用场景：长任务跑着，离开电脑也能立刻知道 Claude 已经停了在等你输入。

---

## 为什么不用系统自带的 Continuity（接力）

macOS → iPhone 通知镜像本来是 Apple 自带的方案（系统设置 → 通用 → 隔空播放与接力 → 接力）。但很多公司机/学校机会被 **MDM 描述文件**强制关闭。例如阿里巴巴下发的 `ALIBABA HANDOFF FROBIDDEN PROFILE`：

```text
profile name: ALIBABA  HANDOFF FROBIDDEN PROFILE
type: com.apple.applicationaccess
installedByMDM: TRUE
```

这种情况下系统设置里那个开关是灰的，写着「此设置已由描述文件配置」，普通用户改不了。本方案绕过 Continuity，**走 APNs 推送**——完全不依赖任何 MDM 控制的本地设置。

---

## 方案架构

```
┌──────────────┐  Stop hook   ┌────────────┐  HTTPS   ┌──────────────┐
│ Claude Code  │ ───────────▶ │ Bark API   │ ───────▶ │  Apple APNs  │
│  (Mac)       │   curl POST  │ day.app    │          │              │
└──────────────┘              └────────────┘          └──────┬───────┘
                                                             │
                                                             ▼
                                                    ┌────────────────┐
                                                    │   iPhone       │
                                                    │   Bark App     │
                                                    └───────┬────────┘
                                                            │ 自动镜像
                                                            ▼
                                                    ┌────────────────┐
                                                    │  Apple Watch   │
                                                    │  震动 + 显示    │
                                                    └────────────────┘
```

- **Stop hook**：Claude Code 每次"停止响应"时自动触发的 shell 命令（`~/.claude/settings.json` 配置）
- **Bark**：免费的 iOS 推送工具，提供一个 HTTP 接口，访问就推送一条通知到你的 iPhone
- **APNs**：Apple 官方推送，公司 MDM 管不了
- **Apple Watch**：iPhone 收到的通知会自动按你 Watch 上的镜像规则同步

---

## 准备工作

### 1. iPhone 装 Bark

App Store 搜 **「Bark - 给你的手机发推送」** → 下载 → 打开 App。

首页会有一行你专属的 URL：

```
https://api.day.app/{你的 22 位 key}/
```

点 URL 自动复制，或点右上角 ⓘ 查看。

### 2. 测试一下 key 能用

```bash
curl -s "https://api.day.app/YOUR_BARK_KEY/Hello/Test"
# 期望返回： {"code":200,"message":"success","timestamp":...}
```

如果返回 `failed to get device token`，说明 Bark App 还没成功注册，**先打开一次 App 等几秒**再试。

---

## 配置 Stop hook

编辑 `~/.claude/settings.json`，在 `hooks.Stop` 数组里加一条（保留你已有的其他 Stop hook）：

```json
{
  "hooks": {
    "Stop": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "curl -s -m 5 -G 'https://api.day.app/YOUR_BARK_KEY/Claude%20Code/任务完成' --data-urlencode 'sound=glass' --data-urlencode 'group=ClaudeCode' --data-urlencode 'level=timeSensitive' --data-urlencode 'icon=https://raw.githubusercontent.com/pangpangDaddy/claude-apple-watch-notify/main/icons/qiuqiu-256.png' --data-urlencode \"subtitle=$(basename \"$PWD\")\" >/dev/null 2>&1 || true"
          }
        ]
      }
    ]
  }
}
```

- 把 `YOUR_BARK_KEY` 替换成你的 Bark key
- 改完后**新会话生效**（或 `/hooks` 命令 reload）

完整可拷贝的 hook 块见 [`examples/stop-hook.json`](examples/stop-hook.json)。

如果你想把推送命令抽成脚本（方便维护、还能在别的地方复用），见 [`scripts/bark-notify.sh`](scripts/bark-notify.sh)。

---

## 关键参数说明

| 参数 | 作用 | 取值示例 |
|---|---|---|
| `sound` | 提示音 | `glass`, `bell`, `birdsong`, `silence`（静音）等，[完整列表](https://bark.day.app/#/tutorial?id=自定义铃声) |
| `group` | 通知分组 | 同 group 的会在 iPhone 折叠成一组 |
| `level` | 通知级别 | `passive` / `active`（默认）/ `timeSensitive` / `critical` |
| `icon` | 图标 URL | 必须是公网可达的图片 URL，iPhone 会下载并缓存 |
| `subtitle` | 副标题 | 这里动态注入了当前项目目录名 |
| `url` | 点击跳转 | 比如点击通知打开某个网页 |
| `isArchive` | 是否归档 | `1` 归档到历史，`0` 阅后即焚 |
| `autoCopy` + `copy` | 自动复制 | 通知收到自动复制 `copy` 到剪贴板 |

完整参数：https://bark.day.app/#/tutorial

### timeSensitive 的额外要求

把 `level=timeSensitive` 加上后还要在 iPhone 端授权，否则会被降级成普通通知：

1. **设置 → 通知 → Bark → 时效性通知** ✅
2. **设置 → 专注 → 工作（或勿扰）→ 应用 → 允许的应用 → 加上 Bark**

这样在专注模式下也能响 + Apple Watch 必振。

---

## Apple Watch 端

### 镜像 iPhone 通知（最简单）

iPhone → **Watch app → 我的手表 → 通知**：
- 找到 **Bark** → 设置为「**镜像我的 iPhone**」

### 仅 Watch 显示（需要更细控制时）

把 Watch 上的 Bark 通知规则单独配置（声音、提醒方式等）。

> 第一次推送后，Bark 才会出现在 Watch 通知列表。如果列表里没有，先随便发一条。

---

## 自定义图标

本仓库提供了一个示例图标（`icons/qiuqiu-256.png`），URL：

```
https://raw.githubusercontent.com/pangpangDaddy/claude-apple-watch-notify/main/icons/qiuqiu-256.png
```

**换成你自己的**：

1. 准备一张 256×256 PNG（最佳尺寸；过大浪费流量，太小模糊）
   ```bash
   sips -Z 256 your-icon.png --out icon-256.png
   ```
2. 上传到任何公网可达的位置：
   - 个人公开 GitHub 仓库（`raw.githubusercontent.com`）✅ 推荐
   - 自己的 OSS / S3 / 图床
3. 把 hook 里 `icon=` 后面的 URL 替换掉

> ⚠️ Bark 在 iPhone 上拿到图标会缓存，**所以即使 URL 失效，已显示过的通知图标依然存在**。但换 iPhone / 重装 Bark 会丢——所以图标 URL 最好长期有效。

---

## 常见问题

### 1. `failed to get device token`

Bark App 还没成功在 day.app 上注册。打开 App 等 5 秒重试。如果还不行，杀进程重开。

### 2. `Cloud Shell 拦截：网站不在安全策略允许范围`（仅阿里 Mac）

Mac 上访问图床/外网被云壳拦了。**不影响 Bark 推送**——`api.day.app` 是允许的。但上传图标到外部图床会被拦，建议传到 **GitHub 公开仓库** 用 raw URL（云壳放行）。

### 3. 推送收到了但 Watch 没振动

- iPhone 没解锁也没戴 Watch → 通知会发到 iPhone（Watch 解锁时不振动是 iOS 默认行为）
- 戴着 Watch 但没振 → 检查 Watch app → 通知 → Bark 是否「镜像我的 iPhone」
- 通知中心有但没即时振 → `level=timeSensitive` 没设，或没开"时效性通知"权限

### 4. 想关掉某些场景的推送

Stop hook 里加条件判断，比如只在某些项目目录下推送：

```bash
# 只对 dashscope 项目推
[[ "$PWD" == *dashscope* ]] && curl ...
```

### 5. 中文乱码 / URL encoding

用 `--data-urlencode` 传参，curl 会自动编码。不要手动拼 query string。

---

## 进阶：抽成脚本

把 hook 命令塞进一个脚本（[`scripts/bark-notify.sh`](scripts/bark-notify.sh)），settings.json 里只调脚本：

```json
{
  "type": "command",
  "command": "/Users/YOU/path/to/bark-notify.sh '任务完成' || true"
}
```

好处：改参数不用碰 settings.json；可以加更复杂逻辑（按 exit code 区分成功/失败、按时长决定是否推送）。

---

## 文件结构

```
.
├── README.md                  # 本文件
├── examples/
│   └── stop-hook.json         # 可直接拷贝的 hook 配置
├── scripts/
│   └── bark-notify.sh         # 可复用的推送脚本
└── icons/
    ├── qiuqiu.png             # 1024×1024 原图
    └── qiuqiu-256.png         # 256×256 通知用
```

---

## License

MIT
