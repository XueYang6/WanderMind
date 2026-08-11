const apiProxyTarget = process.env.NUXT_API_PROXY_TARGET || 'http://localhost:8000'

export default defineNuxtConfig({
  compatibilityDate: '2026-08-11',
  devtools: { enabled: true },
  modules: ['@nuxt/eslint', '@nuxtjs/color-mode'],
  css: ['~/assets/css/main.css'],
  colorMode: {
    classSuffix: '',
    preference: 'system',
    fallback: 'light',
  },
  runtimeConfig: {
    cosProxyTarget: '',
    public: {
      apiBase: '/api/v1',
      cosBaseUrl: '/cos',
    },
  },
  routeRules: {
    '/api/**': { proxy: `${apiProxyTarget}/api/**` },
  },
  app: {
    head: {
      htmlAttrs: { lang: 'zh-CN' },
      titleTemplate: '%s · WanderMind',
      meta: [
        { name: 'description', content: '记录学习、知识、博客与 Agent 实验的个人数字花园。' },
        { name: 'theme-color', content: '#f3f0e7' },
      ],
    },
  },
  typescript: {
    strict: true,
    typeCheck: true,
  },
})
