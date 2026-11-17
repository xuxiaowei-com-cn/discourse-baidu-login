# frozen_string_literal: true

# name: discourse-baidu-login
# about: 允许用户使用百度账号（Baidu）OAuth 2.0 登录到您的 Discourse 论坛。
# version: 0.1.0
# authors: 徐晓伟<xuxiaowei@xuxiaowei.com.cn>
# url: https://cnb.cool/xuxiaowei.com.cn/discourse-baidu-login

require_relative "lib/baidu_login/authenticator"
require_relative "lib/omniauth/strategies/baidu"

register_svg_icon "baidu" if respond_to?(:register_svg_icon)

enabled_site_setting :baidu_login_enabled

auth_provider title_setting: "baidu_login_button_title",
              icon: "baidu",
              authenticator: BaiduLogin::Authenticator.new
