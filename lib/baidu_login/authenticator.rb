# frozen_string_literal: true

module BaiduLogin
  class Authenticator < ::Auth::ManagedAuthenticator
    def name
      "baidu"
    end

    def display_name
      I18n.t("baidu_login.name", default: "百度")
    end

    def provider_url
      "https://www.baidu.com"
    end

    def enabled?
      SiteSetting.baidu_login_enabled? &&
        SiteSetting.baidu_login_client_id.present? &&
        SiteSetting.baidu_login_client_secret.present?
    end

    def register_middleware(omniauth)
      omniauth.provider :baidu,
                        setup: lambda { |env|
                          strategy = env["omniauth.strategy"]
                          strategy.options[:client_id] = SiteSetting.baidu_login_client_id
                          strategy.options[:client_secret] =
                            SiteSetting.baidu_login_client_secret
                        }
    end

    # 百度 basic scope 不返回邮箱，注册时需要用户自行填写并验证。
    def primary_email_verified?(auth_token)
      false
    end
  end
end
