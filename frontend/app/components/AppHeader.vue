<script setup lang="ts">
const route = useRoute()
const colorMode = useColorMode()

const navigation = [
  { label: '首页', to: '/' },
  { label: '博客', to: '/blog' },
  { label: '知识库', to: '/knowledge' },
  { label: '学习记录', to: '/learning' },
  { label: 'Agent', to: '/agents' },
]

function isActive(to: string) {
  return to === '/' ? route.path === '/' : route.path.startsWith(to)
}
</script>

<template>
  <header class="site-header">
    <div class="container header-inner">
      <NuxtLink to="/" class="brand" aria-label="WanderMind 首页">
        <span class="brand-mark">W</span>
        <span>WanderMind</span>
      </NuxtLink>

      <nav class="main-nav" aria-label="主导航">
        <NuxtLink
          v-for="item in navigation"
          :key="item.to"
          :to="item.to"
          :class="{ active: isActive(item.to) }"
        >
          {{ item.label }}
        </NuxtLink>
      </nav>

      <button
        class="theme-toggle"
        type="button"
        :aria-label="colorMode.value === 'dark' ? '切换到浅色模式' : '切换到深色模式'"
        @click="colorMode.preference = colorMode.value === 'dark' ? 'light' : 'dark'"
      >
        {{ colorMode.value === 'dark' ? '☀' : '☾' }}
      </button>
    </div>
  </header>
</template>
