<script setup lang="ts">
import type { ContentKind } from '~/types/api'

const props = defineProps<{
  kind: ContentKind
  eyebrow: string
  title: string
  description: string
}>()

const { data, status, error, refresh } = await useContentList(props.kind)
</script>

<template>
  <section class="page-section container">
    <header class="page-intro">
      <span class="eyebrow">{{ eyebrow }}</span>
      <h1>{{ title }}</h1>
      <p>{{ description }}</p>
    </header>

    <div v-if="status === 'pending'" class="state-card">正在整理内容…</div>
    <div v-else-if="error" class="state-card error-state">
      <p>暂时无法连接内容服务。</p>
      <button class="text-button" type="button" @click="refresh()">重试</button>
    </div>
    <div v-else-if="!data?.items.length" class="state-card">这里还没有内容。</div>
    <div v-else class="content-grid">
      <ContentCard v-for="item in data.items" :key="item.id" :item="item" />
    </div>
  </section>
</template>
