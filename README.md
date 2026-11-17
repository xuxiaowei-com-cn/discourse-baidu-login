# Discourse 百度登录插件

这个插件允许用户使用百度账号（Baidu）OAuth 2.0 登录 Discourse。

- 登录入口：`/auth/baidu`
- 回调地址：`https://你的论坛域名/auth/baidu/callback`
- 身份标识：`openid`（对当前应用唯一），缺失时回退 `unionid` / `userid`
- 用户资料：展示名、头像；百度 `basic` scope 不返回邮箱

## 安装

```shell
cd /var/www/discourse/plugins
git clone https://cnb.cool/xuxiaowei.com.cn/discourse-baidu-login.git
```

重启容器：

```shell
docker restart discourse-web-1
```

## 百度开发者中心配置

### 1. 创建应用

1. 登录 [百度开发者中心](https://developer.baidu.com/)；
2. 创建应用（OAuth 2.0 / 百度账号接入），填写应用名称、网站地址等信息；
3. 在「授权安全设置」里配置授权回调地址。

### 2. 获取 API Key / Secret Key

应用详情 → 基本信息：

- **API Key**（即 Client ID）
- **Secret Key**（即 Client Secret）

### 3. 配置授权回调地址

应用详情 → 授权安全设置 → 授权回调地址，填写：

```text
https://你的论坛域名/auth/baidu/callback
```

配置了「授权回调地址」时，`redirect_uri` 必须与其完全一致；未配置时则要求域名与应用登记的站点域名匹配。

### 4. 权限

默认 `basic` scope 即可获取 `openid`、展示名和头像，无需额外权限。

## Discourse 设置

后台 → 插件 → 百度登录 → 设置（或 后台 → 设置 → 登录与认证）：

| 设置 | 说明 |
|---|---|
| `baidu_login_enabled` | 总开关 |
| `baidu_login_client_id` | 百度应用 API Key |
| `baidu_login_client_secret` | 百度应用 Secret Key |
| `baidu_login_scope` | 授权 scope，空格分隔多个，默认 `basic` |
| `baidu_login_button_title` | 登录按钮文字，默认「百度登录」 |

- 总开关打开，并且 API Key / Secret Key 都已填写，登录按钮才会出现。

## 登录流程

```text
点击「百度登录」
  → https://openapi.baidu.com/oauth/2.0/authorize
      ?response_type=code
      &client_id=<API Key>
      &redirect_uri=.../auth/baidu/callback
      &scope=basic
      &state=...
  → 回调 /auth/baidu/callback?code=...
  → GET https://openapi.baidu.com/oauth/2.0/token
      grant_type=authorization_code&code=...&client_id=...&client_secret=...&redirect_uri=...
  → GET https://openapi.baidu.com/rest/2.0/passport/users/getInfo?access_token=...&get_unionid=1
  → 用 openid（或 unionid/userid）建立/关联 Discourse 账号
```

- token 接口按百度文档用 GET，响应含 `access_token`、`refresh_token`、`expires_in`、`session_key` 等。
- 用户信息接口的错误格式是 `error_code` / `error_msg`（HTTP 200），插件按此判断失败。
- `portrait` 是相对值，插件会拼成 `https://himg.bdimg.com/sys/portrait/item/{portrait}`；若已是完整 URL 则原样使用。

## 账号与邮箱

- 使用 `openid` 作为唯一标识（对当前应用唯一），回退 `unionid` / `userid`。
- `basic` scope 不返回邮箱，用户首次登录会进入注册页填写并验证邮箱。
- 插件不把百度资料当作已验证邮箱（`primary_email_verified?` 返回 `false`）。

## 常见问题

**登录按钮不显示？**
确认总开关已打开，且 API Key / Secret Key 都已填写。

**授权页报 redirect_uri 不合法？**
「授权安全设置」里的授权回调地址要与 `https://你的论坛域名/auth/baidu/callback` 完全一致；未配置时，`redirect_uri` 的域名必须与应用登记的站点域名一致。

**`invalid_grant` / `Invalid authorization code`？**
code 已使用或超过 10 分钟，重新发起登录。

**`error_code: 110` / Access token invalid？**
access_token 失效，重新登录。

**头像不显示？**
检查 `portrait` 是否为空；百度部分账号没有头像。

**日志排查**
搜索 `[baidu-login]`，插件会记录 token/userinfo 请求失败的原因（含 `error`、`error_code`）。

## 文档

- [百度 OAuth 接入指南](https://openauth.baidu.com/doc/doc.html)
- [Openid 介绍](https://openauth.baidu.com/doc/openid.html)

## License

[Apache License 2.0](LICENSE)
