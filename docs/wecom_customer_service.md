# 微信客服渠道

微信客服渠道用于接收微信客服消息，并把消息同时交给 Chatwoot 和下游机器人：

```text
微信客服
    │
    ▼
Chatwoot 回调接口
    │
    ├── 同步消息并创建 Chatwoot 联系人、会话和消息
    └── 转发到机器人 Webhook

Chatwoot 管理员回复
    │
    ▼
微信客服发送消息接口
```

管理员可以在 Chatwoot 中查看和回复消息，下游机器人也可以使用同一条消息做自动化处理。

> 术语说明：本渠道在产品界面中称为“微信客服”；“企业微信”用于企业微信群消息渠道。代码中的 `wecom_customer_service` 是兼容现有路由和数据表的技术标识，不代表产品显示名称。

## 渠道配置

在 Chatwoot 的收件箱配置中填写：

| 配置项 | 说明 |
| --- | --- |
| `open_kfid` | 要接入的微信客服账号 ID |
| 读取消息的 Secret | 用于获取微信客服 API access token |
| 企业 ID | 用于调用微信客服接口的 Corp ID |
| 回调 Token | 用于校验回调签名 |
| EncodingAESKey | 用于解密微信客服回调内容，必须是 43 位字符串 |
| 收件箱 Agent Bot | 启用后，使用该 Bot 配置的 Webhook 地址投递客户消息和微信事件 |
| 欢迎语 | 用户进入会话事件的固定欢迎语，可选 |
| 接入会话话术 | 会话变更为接入客服（`change_type=1`）时的固定话术，可选 |
| 结束会话话术 | 会话变更为结束会话（`change_type=3`）时的固定话术，可选 |

收件箱创建后，Chatwoot 会生成回调地址：

```text
https://<chatwoot-domain>/webhooks/wecom_customer_service/<inbox-identifier>
```

在微信客服管理后台配置这个地址，并使用同一组 Token 和 EncodingAESKey 完成回调验证。

微信客服服务器无法访问 `localhost`。本地开发时需要使用公网 HTTPS 地址或内网穿透地址，例如：

```text
https://<public-domain>/webhooks/wecom_customer_service/<inbox-identifier>
```

## 客服链接与进线参数

自研和 ISV 模式均可在 **设置 → 收件箱 → 微信客服 → 配置 → 系统** 生成并复制客服链接。

- 两个输入都留空时生成普通客服链接。
- `scene` 最多 32 字节，支持英文字母、数字、下划线和连字符。
- `scene_param` 最多 128 字节，填写时需要同时提供 `scene`。Chatwoot 先调用 `kf/add_contact_way` 获取带 `enc_scene` 的链接，再将 URL 编码后的 `scene_param` 追加到链接上。 [企业微信客服链接文档](https://developer.work.weixin.qq.com/document/path/94665)

管理员也可调用 `POST /api/v1/accounts/:account_id/inboxes/:id/wecom_contact_link`，请求体接受 `scene`、`scene_param`，响应返回 `{ "url": "…" }`。生成时使用收件箱已保存的客服账号和凭据。

Chatwoot 从首次进线的 `enter_session.event` 读取 `scene` 和 `scene_param`。有值的字段存入本次会话的 `extensions.wecom_scene`，缺失或为空的字段省略。

- 微信会话窗口从首次进线事件或首条客户消息的时间开始，按客服渠道和客户区分。
- 同一窗口内再次打开客服链接时，原会话保留首次入口。如果 Chatwoot 在这期间另建会话，该会话的 `extensions` 省略 `wecom_scene`。
- 微信明确结束会话或窗口满 48 小时后，新进线开启新会话，只记录本次事件携带的入口。仍在接待的旧 Chatwoot 会话会被标为已解决。

部署此功能需执行迁移 `20261210090000`，用于记录微信会话的起止时间。

## 回调处理

实现对应微信客服 API 文档：

- [接收消息回调](https://developer.work.weixin.qq.com/document/path/94669)
- [读取消息](https://developer.work.weixin.qq.com/document/path/94670)
- [发送消息](https://developer.work.weixin.qq.com/document/path/94677)
- [发送欢迎语等事件响应消息](https://developer.work.weixin.qq.com/document/path/95122)
- `kf/customer/batchget`：获取微信客服客户详情
- `kf/servicer/list`：获取客服账号的接待状态
- `kf/service_state/get` 和 `kf/service_state/trans`：读取并变更客户会话状态

### GET 验证

`GET /webhooks/wecom_customer_service/:identifier` 会：

1. 使用回调 Token 校验 `msg_signature`、`timestamp`、`nonce` 和 `echostr`。
2. 使用 EncodingAESKey 解密 `echostr`。
3. 返回解密后的明文。

直接在浏览器打开不带参数的回调地址会返回 `401`，这是预期行为。

### POST 回调

`POST /webhooks/wecom_customer_service/:identifier` 会：

1. 校验回调签名。
2. 解密 XML 或 JSON 内容。
3. 验证事件类型为 `kf_msg_or_event`。
4. 验证回调中的 `OpenKfId` 与收件箱配置一致。
5. 将回调中的同步 `Token` 和 `OpenKfId` 加入 Sidekiq 任务。
6. 立即返回 `success`。

`success` 只表示回调已经验签并进入异步处理，不表示微信客服消息已经同步成功或机器人已经收到消息。

## 消息同步和 Chatwoot 展示

Sidekiq 任务使用微信客服接口读取消息，并处理所有同步条目：

```text
origin = 3  客户消息，创建入站消息并转发
origin = 5  人工客服消息，创建出站消息并转发
origin = 4  系统事件，按事件是否带客户 ID 创建消息并转发
其他值     保留原文并转发
```

每条客户消息、人工客服消息和可关联客户的事件会：

1. 使用 `external_userid` 调用企业微信 `kf/customer/batchget`，从返回的 `customer_list` 获取联系人昵称和头像，然后查找或创建 Chatwoot 联系人。
2. 为当前收件箱创建或复用 Contact Inbox。
3. 根据微信会话窗口和收件箱的单会话设置，创建或复用 Chatwoot 会话。
4. 客户消息创建一条 Chatwoot 入站消息；`origin=5` 的人工客服消息创建一条 Chatwoot 出站消息，并在消息扩展中保存 `servicer_userid`。
5. 使用微信客服 `msgid` 做幂等判断，避免重复创建消息。
6. 更新微信客服同步游标。

微信客服消息投递给 Agent Bot 时附带 `origin`、`content` 和 `raw_message`。缺少客户标识的事件直接投递给已启用的收件箱 Agent Bot，省略会话信息。

对于 `enter_session` 和 `session_status_change` 事件，配置的固定话术会立即通过 `kf/send_msg_on_event` 发送。Agent Bot 也可以创建私有文本命令触发同一接口：

```json
{
  "content": "欢迎语内容",
  "message_type": "outgoing",
  "content_type": "text",
  "private": true,
  "extensions": {
    "agent_bot_action": "wecom_event_response",
    "wecom_event_response": { "code": "WELCOME_CODE" }
  }
}
```

联系人会保存微信客服客户 ID，格式为：

```text
wecom:<corp_id>:<external_userid>
```

如果消息类型暂时没有对应的 Chatwoot 附件处理，消息正文会显示为类型占位文本，例如 `[图片消息]` 或 `[语音消息]`。

### 结束会话时关闭 Chatwoot 会话

`session_status_change` 事件的 `change_type=3` 表示平台会话结束。此时 Chatwoot 会先记录并转发该事件消息、按当前进线类型的配置下发结束动作（评价菜单和/或结束语），再把事件所属的 Chatwoot 会话标记为已解决（`resolved`）。之后同一客户的新消息会创建新的 Chatwoot 会话。

`change_type=1` 仍然只负责按“接入会话话术”发送事件响应消息；`change_type=4`（重新接入已结束或已转接会话）只记录并转发事件消息，不改变 Chatwoot 会话状态。

### 按进线类型配置自动结束与结束动作

配置入口：收件箱 → 配置 → 自动结束会话。每个进线类型一组配置，可分别设置自动结束超时、是否开启评价、评价话术、结束语话术：

| 进线类型 | config scope | 自动结束超时 | 结束动作 |
| --- | --- | --- | --- |
| AI接待 | `ai` | 有 | 系统自动结束 |
| 转人工会话 · 系统自动结束 | `handoff_auto` | 有 | 系统自动结束 |
| 转人工会话 · 客服手动结束 | `handoff_manual` | 无 | 客服在企业微信侧手动结束 |
| 直连人工会话 · 重复进线 | `direct` | 有 | 系统自动结束或客服手动结束（共用一套配置） |

进线类型判定（`WecomCustomerService::SessionScope`）：

- `ai`：回复来自 AI（AgentBot 或带 `kefu_ai_reply_task_id`），平台会话状态为 1。
- `handoff`：本系统调用过 `kf/service_state/trans` 把会话转为 2/3，会话扩展记录 `wecom_entry_type=handoff`。
- `direct`：会话进入时平台已是人工接待（3）且没有上面的标记，例如客户在 48 小时会话内再次进线或平台自动分配。

结束动作：

- 开启评价：下发事件菜单，`head_content = 结束语 + 评价话术`，选项为满意 / 一般 / 不满意，客户点选后写回一条私有评价消息。
- 未开启评价：若有结束语，下发一条文本结束语。
- 两者都没有：不下发。
- 企业微信对一次会话结束只允许一条事件响应，所以「结束语 + 评价」合并在菜单引导文案里下发；同一次结束（自动结束 + 随后的 `change_type=3` 事件）只下发一次，标记写在会话扩展 `wecom_session_ending`。
- 若所有进线类型的超时都为 0，Chatwoot 自身的自动解决规则重新对该收件箱生效。

## Agent Bot 与会话 Webhook

Agent Bot 从 `wecom_sync_message` 进线事件和 `message_created` 客户消息的 `conversation.extensions.wecom_scene` 读取入口信息。以下为进线事件的字段节选。

```json
{
  "event": "wecom_sync_message",
  "conversation": {
    "extensions": {
      "wecom_scene": {
        "scene": "link",
        "scene_param": "%E5%B0%8F%E7%A8%8B%E5%BA%8F"
      }
    }
  }
}
```

2026 年 12 月 11 日，ISV 线上验证确认进线事件和首条客户消息均带上了上述参数。Chatwoot 透传企微返回的原值，示例中的 `scene_param` 经 URL 解码为「小程序」。

会话状态事件（如 `conversation_status_changed`）从顶层 `extensions.wecom_scene` 读取。主动转人工、自动兜底和排队接入沿用原会话，已订阅相应事件的账户 Webhook 可读取同一组值。会话详情 API 也返回该字段。进线事件的 `raw_message.event` 省略 `scene` 和 `scene_param`，会话扩展是这两个值的读取入口。

## Agent Bot 转人工

Agent Bot 不直接调用企业微信 API，而是通过 Messages API 创建一条私有文本消息：

```json
{
  "content": "转人工",
  "message_type": "outgoing",
  "content_type": "text",
  "private": true,
  "extensions": {
    "agent_bot_action": "handoff",
    "handoff": {
      "event_content": "正在为您转接人工客服"
    }
  }
}
```

Chatwoot 异步读取该命令，使用微信客服凭证获取接待人员，并调用 `kf/service_state/trans`。有接待中的客服时以 `service_state=3` 转给指定人员；没有可用客服时以 `service_state=2` 进入待接入队列，并每 3 分钟重新查询一次坐席列表，直到有客服接待或会话结束。转接成功返回的 `msg_code` 会通过 `kf/send_msg_on_event` 发送事件话术（优先使用命令扩展中的 `handoff.event_content`，否则使用收件箱配置的接入会话话术）。转接状态、客服 ID 和 `msg_code` 会写回消息扩展，私有命令不会发送给客户。

分配时先排除暂停接待、达到接待上限的客服，再优先选择本地平台状态快照中当前接待人数最少的客服。人数相同时，优先选择最久没有被成功分配的客服；尚无分配记录的客服优先。分配记录按渠道保存在 Redis 中，所有 Web 和 Sidekiq 进程共享，客服列表顺序变化不影响排序。同一渠道的分配由数据库行锁串行执行。人数来自平台状态同步记录，平台侧操作在同步前可能尚未计入。

如果转接时微信客服返回 `95019 servicer offline`，Chatwoot 会刷新坐席列表，排除本次已尝试失败的客服，继续选择其他可用人员。只有微信接口确认转接成功后才更新分配时间。

`[WecomCustomerService::HandoffService] Servicer selection` 日志记录本次选择结果、客服接待状态、当前接待数、接待上限和本次已失败的客服 ID，便于排查分配不均或无人可接待的原因。

微信客服同步的事件会以 Chatwoot activity 消息展示，使用系统或坐席身份，并保留状态、坐席 ID 和事件码等字段。进线场景值在会话扩展中查看。

## Chatwoot 管理员回复

管理员在 Conversation 中发送回复后，Chatwoot 的 `SendReplyJob` 会调用微信客服发送消息接口：

```json
{
  "touser": "EXTERNAL_USERID",
  "open_kfid": "OPEN_KFID",
  "msgtype": "text",
  "text": {
    "content": "管理员回复内容"
  }
}
```

发送目标使用当前 Conversation 的 Contact Inbox `source_id`，即微信客服的 `external_userid`。

微信客服对消息发送有时间窗口、条数和客服账号 API 权限限制。如果微信客服 API 返回错误，Chatwoot 会查询当前会话状态，将原始错误和 `service_state` 写入消息失败原因，并在 Conversation 前端展示。只有 `service_state=0`（未处理）和 `1`（机器人接待中）可以通过 API 回复；`3` 表示当前由人工客服接待。

## 本地测试

将微信客服收到的 `postData` 原样保存为 `postData.xml`，并使用微信客服提供的签名参数：

```bash
CALLBACK_URL='http://localhost:3000/webhooks/wecom_customer_service/<inbox-identifier>'
MSG_SIGNATURE='<msgSignature>'
TIMESTAMP='<timeStamp>'
NONCE='<nonce>'

curl --noproxy localhost,127.0.0.1 -i -X POST \
  "${CALLBACK_URL}?msg_signature=${MSG_SIGNATURE}&timestamp=${TIMESTAMP}&nonce=${NONCE}" \
  -H 'Content-Type: text/xml; charset=utf-8' \
  --data-binary @postData.xml
```

预期回调响应：

```text
HTTP/1.1 200 OK

success
```

观察异步处理：

```bash
docker-compose -p chatwoot-preview \
  -f /tmp/chatwoot-preview-current.yml \
  logs -f rails sidekiq
```

完整链路需要同时确认：

1. Chatwoot 收件箱出现联系人、会话和客户消息。
2. 机器人 Webhook 收到转发内容。
3. 在 Chatwoot 回复后，微信客服客户收到回复。

## 常见问题

### 返回 `WeChat customer service does not match this channel`

检查解密后的 `OpenKfId` 是否和收件箱配置的 `open_kfid` 完全一致。URL 中的 `identifier` 与微信客服的 `OpenKfId` 不是同一个值。

### 回调返回 `success`，但 Chatwoot 没有消息

回调是异步处理的，先查看 Sidekiq 日志。检查 Rails 和 Sidekiq 容器是否可以解析并访问微信客服 API：

```bash
docker-compose -p chatwoot-preview \
  -f /tmp/chatwoot-preview-current.yml \
  exec sidekiq getent hosts qyapi.weixin.qq.com
```

如果容器返回 `bad address` 或 `getaddrinfo`，需要修复 Docker/Colima 的 DNS 配置和外网访问。修复后要重新发送回调，因为已经进入死信队列的任务不会自动恢复。

### Webhook 收不到消息

- 确认收件箱已绑定并启用 Agent Bot，且配置了 Webhook 地址。
- Sidekiq 是否能访问机器人 Webhook 域名。
- Webhook 是否返回 HTTP 2xx。
- 查看 Sidekiq 的 `AgentBots::WebhookJob` 投递和失败日志。

### 旧消息没有出现在 Chatwoot

只有消息同步任务在本特性代码下成功执行后，才会创建 Chatwoot 消息。请重新发送一条客户消息或重新执行一次微信客服回调。

## ISV 授权模式

部署本分支并执行数据库迁移后，在微信客服收件箱选择 **Third-party authorization (ISV)**。填写授权企业 CorpID、OpenKfId、第三方应用的回调 Token 和 EncodingAESKey。需要向机器人投递时，给收件箱绑定已配置 Webhook 的 Agent Bot。自研模式（`direct`）继续使用 CorpID 和 Secret。

在 Rails 和 Sidekiq 两个进程环境中设置：

```text
WECOM_ISV_CREDENTIAL_URL=https://内网授权服务地址
WECOM_ISV_CREDENTIAL_KEY=与授权服务CREDENTIAL_API_KEY一致的随机密钥
NO_PROXY=授权服务内网域名,localhost,127.0.0.1
```

授权服务已保存 Suite 凭证、最新 suite_ticket 与企业永久授权码；Chatwoot 通过受保护的 `POST /internal/corp-token` 获取企业 access_token。凭证由授权服务缓存和刷新，Chatwoot 不缓存 ISV token。限制服务间访问范围；跨机器应使用 TLS，不要把密钥提交到仓库。服务间使用 HTTP 时 Bearer 密钥和 access_token 都会明文传输。

将授权服务的 `callback_routes.json` 中对应 OpenKfId 映射到本收件箱回调地址。授权服务转发企业微信原始加密请求和验签参数，Chatwoot 仍执行原有验签解密并异步拉取消息；转发确认不代表消息已经同步成功。部署前需评估当前同步任务只处理最近 3 分钟消息的限制，避免延迟重试时丢弃消息。
