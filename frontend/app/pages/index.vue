<script setup lang="ts">
const config = useRuntimeConfig()
const { data: recent, status } = await useContentList(undefined, 3)
const { data: health } = await useFetch<{ agent_configured: boolean }>(
  `${config.public.apiBase}/health`,
)

const sections = [
  { number: '01', title: '博客', text: '完整的思考、经验与故事。', to: '/blog' },
  { number: '02', title: '知识库', text: '可复用、可连接的长期笔记。', to: '/knowledge' },
  { number: '03', title: '学习记录', text: '每天向前一点的真实轨迹。', to: '/learning' },
  { number: '04', title: 'Agent Lab', text: '让知识参与推理与行动。', to: '/agents' },
]

useSeoMeta({
  title: '首页',
  ogTitle: 'WanderMind · 个人数字花园',
  description: '记录学习、知识、博客与 Agent 实验的个人数字花园。',
})
</script>

<template>
  <div>
    <section class="hero container">
      <div class="hero-copy">
        <span class="eyebrow">A DIGITAL GARDEN</span>
        <h1>让思考留下痕迹，<br><em>让知识彼此相遇。</em></h1>
        <p>WanderMind 是我们的个人数字花园。记录正在学习的事，整理值得保留的知识，也让 Agent 帮助我们发现新的连接。</p>
        <div class="hero-actions">
          <NuxtLink to="/learning" class="primary-button">开始探索</NuxtLink>
          <NuxtLink to="/agents" class="text-link">走进 Agent Lab <span>→</span></NuxtLink>
        </div>
      </div>
      <div class="hero-orbit" aria-hidden="true">
        <div class="orbit orbit-one" />
        <div class="orbit orbit-two" />
        <div class="orbit-core">WM</div>
        <span class="orbit-note note-one">learn</span>
        <span class="orbit-note note-two">connect</span>
        <span class="orbit-note note-three">create</span>
      </div>
    </section>

    <section class="module-section container">
      <div class="section-heading">
        <span class="eyebrow">EXPLORE</span>
        <h2>四种方式，记录同一段成长</h2>
      </div>
      <div class="module-grid">
        <NuxtLink v-for="section in sections" :key="section.to" :to="section.to" class="module-card">
          <span class="module-number">{{ section.number }}</span>
          <div>
            <h3>{{ section.title }}</h3>
            <p>{{ section.text }}</p>
          </div>
          <span class="module-arrow">↗</span>
        </NuxtLink>
      </div>
    </section>

    <section class="recent-section container">
      <div class="section-heading heading-row">
        <div>
          <span class="eyebrow">RECENT NOTES</span>
          <h2>最近更新</h2>
        </div>
        <span class="service-status" :class="{ online: health }">
          <i /> {{ health ? '内容服务在线' : '正在连接' }}
        </span>
      </div>
      <div v-if="status === 'pending'" class="state-card">正在读取最近内容…</div>
      <div v-else class="content-grid">
        <ContentCard v-for="item in recent?.items" :key="item.id" :item="item" />
      </div>
    </section>
  </div>
</template>
