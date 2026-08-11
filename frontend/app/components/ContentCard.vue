<script setup lang="ts">
import type { ContentSummary } from '~/types/api'

defineProps<{ item: ContentSummary }>()

const kindLabels = {
  blog: '博客',
  knowledge: '知识',
  learning: '学习',
}
</script>

<template>
  <article class="content-card">
    <div class="content-card-meta">
      <span class="eyebrow">{{ kindLabels[item.kind] }}</span>
      <time :datetime="item.published_at || item.created_at">
        {{ formatDate(item.published_at || item.created_at) }}
      </time>
    </div>
    <h3>
      <NuxtLink :to="`/content/${item.slug}`">{{ item.title }}</NuxtLink>
    </h3>
    <p>{{ item.summary }}</p>
    <ul class="tag-list" aria-label="标签">
      <li v-for="tag in item.tags" :key="tag">{{ tag }}</li>
    </ul>
  </article>
</template>
