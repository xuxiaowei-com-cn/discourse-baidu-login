import { withPluginApi } from "discourse/lib/plugin-api";

export default {
  name: "baidu-admin-icon",

  initialize() {
    withPluginApi((api) => {
      // 后台侧边栏中插件入口默认使用齿轮图标，这里改为插件注册的百度 SVG 图标
      api.setAdminPluginIcon("discourse-baidu-login", "baidu");
    });
  },
};
