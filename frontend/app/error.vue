<script setup lang="ts">
defineProps<{ error: { statusCode?: number, statusMessage?: string } }>()
</script>

<template>
  <main class="error-page container">
    <span class="eyebrow">LOST IN THOUGHT</span>
    <h1>{{ error.statusCode || 500 }}</h1>
    <p>{{ error.statusMessage || '页面暂时无法访问' }}</p>
    <button class="primary-button" type="button" @click="clearError({ redirect: '/' })">返回首页</button>
  </main>
</template>
