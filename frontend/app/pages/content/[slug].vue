<script setup lang="ts">
import type { ContentDetail } from '~/types/api'

const route = useRoute()
const config = useRuntimeConfig()
const { data: item, error } = await useFetch<ContentDetail>(
  `${config.public.apiBase}/content/${route.params.slug}`,
)

if (error.value) {
  throw createError({ statusCode: 404, statusMessage: '没有找到这篇内容' })
}

useSeoMeta({
  title: () => item.value?.title || '内容',
  description: () => item.value?.summary || '',
})

const paragraphs = computed(() =>
  (item.value?.body || '')
    .split('\n')
    .map(line => line.trim())
    .filter(Boolean),
)
</script>

<template>
  <article v-if="item" class="article-page container">
    <header class="article-header">
      <span class="eyebrow">{{ item.kind }}</span>
      <h1>{{ item.title }}</h1>
      <p class="article-summary">{{ item.summary }}</p>
      <div class="article-meta">
        <time :datetime="item.published_at || item.created_at">
          {{ formatDate(item.published_at || item.created_at) }}
        </time>
        <span>·</span>
        <span>{{ item.tags.join(' / ') }}</span>
      </div>
    </header>
    <div class="article-body">
      <template v-for="(paragraph, index) in paragraphs" :key="index">
        <h2 v-if="paragraph.startsWith('# ') && index > 0">{{ paragraph.slice(2) }}</h2>
        <h2 v-else-if="paragraph.startsWith('## ')">{{ paragraph.slice(3) }}</h2>
        <ul v-else-if="paragraph.startsWith('- ')"><li>{{ paragraph.slice(2) }}</li></ul>
        <p v-else-if="!paragraph.startsWith('# ')">{{ paragraph }}</p>
      </template>
    </div>
  </article>
</template>
