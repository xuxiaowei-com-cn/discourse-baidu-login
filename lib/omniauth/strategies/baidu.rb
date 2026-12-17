# frozen_string_literal: true

require "omniauth-oauth2"
require "json"
require "net/http"
require "uri"

# 百度账号（Baidu）OAuth 2.0 登录策略。
#
# 流程：
#   1. 跳转授权页 https://openapi.baidu.com/oauth/2.0/authorize
#      ?response_type=code&client_id=<API Key>&redirect_uri=...&scope=basic&state=...
#   2. 回调拿到 code，GET https://openapi.baidu.com/oauth/2.0/token
#      换取 access_token（百度文档即为 GET）
#   3. GET https://openapi.baidu.com/rest/2.0/passport/users/getInfo?access_token=...
#      拿到 openid/unionid、展示名、头像
#   4. 用 openid 建立/关联 Discourse 账号
#
# Docs:
#   https://openauth.baidu.com/doc/doc.html
#   https://openauth.baidu.com/doc/openid.html
class OmniAuth::Strategies::Baidu < ::OmniAuth::Strategies::OAuth2
  option :name, "baidu"

  AUTHORIZE_URL = "https://openapi.baidu.com/oauth/2.0/authorize"
  TOKEN_URL = "https://openapi.baidu.com/oauth/2.0/token"
  USERINFO_URL = "https://openapi.baidu.com/rest/2.0/passport/users/getInfo"
  DEFAULT_SCOPE = "basic"

  def client
    ::OAuth2::Client.new(
      options.client_id,
      options.client_secret,
      site: "https://openapi.baidu.com",
      authorize_url: AUTHORIZE_URL,
      token_url: "/oauth/2.0/token",
    )
  end

  def request_phase
    # authorize_params 会生成并保存 state，只能调用一次
    params = authorize_params.dup
    params[:response_type] = "code"
    params[:client_id] = options.client_id
    params[:redirect_uri] = callback_url

    query = URI.encode_www_form(params).gsub("+", "%20")
    redirect "#{AUTHORIZE_URL}?#{query}"
  end

  def authorize_params
    super.tap do |params|
      params[:client_id] = options.client_id
      params[:scope] = baidu_scope
    end
  end

  def build_access_token
    code = request.params["code"].to_s
    raise CallbackError.new(:missing_code, "Missing Baidu authorization code") if code.blank?

    params = {
      "grant_type" => "authorization_code",
      "code" => code,
      "client_id" => options.client_id.to_s,
      "client_secret" => options.client_secret.to_s,
      "redirect_uri" => callback_url,
    }
    response = http_get(TOKEN_URL, params)
    data = parse_json(response.body)

    unless response.is_a?(Net::HTTPSuccess) && data["access_token"].present? &&
             data["error"].blank?
      message =
        data["error_description"].presence || data["error"].presence ||
          "Baidu token request failed"
      log_warn("token request failed: status=#{response.status} error=#{data["error"]} #{message}")
      raise CallbackError.new(:baidu_token_error, message)
    end

    ::OAuth2::AccessToken.from_hash(
      client,
      access_token: data["access_token"],
      refresh_token: data["refresh_token"],
      expires_in: data["expires_in"],
    )
  rescue FinalDestination::RequestError => e
    log_warn("token request error: #{e.class}: #{e.message}")
    raise CallbackError.new(:baidu_connection_error, e.message)
  end

  uid do
    raw = raw_info
    raw["openid"].presence || raw["unionid"].presence || raw["userid"].to_s.presence
  end

  info do
    raw = raw_info

    {
      nickname: raw["screen_name"].presence || raw["username"],
      name: raw["screen_name"].presence || raw["username"],
      image: portrait_url(raw["portrait"]),
      email: raw["email"].presence,
    }
  end

  extra do
    { "raw_info" => raw_info }
  end

  def raw_info
    return @raw_info if defined?(@raw_info)

    params = { "access_token" => access_token.token, "get_unionid" => "1" }
    response = http_get(USERINFO_URL, params)
    data = parse_json(response.body)

    if response.is_a?(Net::HTTPSuccess) && data["error_code"].blank? && data["error"].blank? &&
         (data["openid"].present? || data["userid"].present?)
      @raw_info = data
    else
      message =
        data["error_msg"].presence || data["error_description"].presence ||
          data["error"].presence || "Baidu userinfo request failed"
      log_warn(
        "userinfo failed: status=#{response.status} error_code=#{data["error_code"]} #{message}",
      )
      raise CallbackError.new(:baidu_userinfo_error, message)
    end
  rescue FinalDestination::RequestError => e
    log_warn("userinfo request error: #{e.class}: #{e.message}")
    raise CallbackError.new(:baidu_connection_error, e.message)
  end

  def callback_url
    full_host + callback_path
  end

  private

  def http_get(url, params)
    uri = URI(url)
    uri.query = URI.encode_www_form(params)
    request = FinalDestination::HTTP::Get.new(uri)
    FinalDestination::HTTP.start(
      uri.hostname,
      uri.port,
      use_ssl: uri.scheme == "https",
      open_timeout: 5,
      read_timeout: 10,
      write_timeout: 10,
    ) { |http| http.request(request) }
  end

  # 百度头像字段是相对值，需要拼到固定前缀；已经是完整 URL 时直接使用
  def portrait_url(portrait)
    value = portrait.to_s.strip
    return nil if value.empty?
    return value if value.start_with?("http://", "https://")

    "https://himg.bdimg.com/sys/portrait/item/#{value}"
  end

  # 最小权限：basic 即可获取 openid 和展示名
  def baidu_scope
    scopes =
      SiteSetting.baidu_login_scope.to_s.split(/[\s,]+/).map(&:strip).reject(&:empty?).uniq

    scopes.empty? ? DEFAULT_SCOPE : scopes.join(" ")
  end

  def parse_json(body)
    JSON.parse(body.to_s)
  rescue JSON::ParserError
    {}
  end

  def log_warn(message)
    Rails.logger.warn("[baidu-login] #{message}")
  rescue StandardError
    nil
  end
end
