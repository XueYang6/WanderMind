<script setup lang="ts">
import type { AgentChatResponse, AgentStatus } from '~/types/api'

const config = useRuntimeConfig()
const { data: agentStatus } = await useFetch<AgentStatus>(`${config.public.apiBase}/agents/status`)
const prompt = ref('')
const answer = ref('')
const submitting = ref(false)
const requestError = ref('')

async function submitPrompt() {
  if (!prompt.value.trim() || submitting.value) return
  submitting.value = true
  answer.value = ''
  requestError.value = ''
  try {
    const response = await $fetch<AgentChatResponse>(`${config.public.apiBase}/agents/chat`, {
      method: 'POST',
      body: { message: prompt.value },
    })
    answer.value = response.answer
  }
  catch {
    requestError.value = '调用失败，请检查后端日志与模型配置。'
  }
  finally {
    submitting.value = false
  }
}

useSeoMeta({ title: 'Agent Lab', description: '调用与实验 WanderMind 的个人知识 Agent。' })
</script>

<template>
  <section class="page-section container agent-page">
    <header class="page-intro">
      <span class="eyebrow">AGENT LAB</span>
      <h1>与知识一起思考</h1>
      <p>这里是个人 Agent 的实验场。未来它会检索知识库、整理学习记录，并协助完成重复工作。</p>
    </header>

    <div class="agent-panel">
      <div class="agent-panel-header">
        <div>
          <span class="status-dot" :class="{ online: agentStatus?.configured }" />
          {{ agentStatus?.configured ? 'Agent 已就绪' : 'Agent 尚未配置' }}
        </div>
        <code>{{ agentStatus?.model || 'LLM_MODEL not set' }}</code>
      </div>

      <div v-if="!agentStatus?.configured" class="agent-empty">
        <span>✦</span>
        <h2>先连接一个模型</h2>
        <p>在 <code>backend/.env</code> 中设置 <code>LLM_MODEL</code> 与相应提供方密钥，然后重启后端。</p>
      </div>
      <div v-else class="agent-chat">
        <div v-if="answer" class="agent-answer">{{ answer }}</div>
        <div v-if="requestError" class="agent-error">{{ requestError }}</div>
        <form @submit.prevent="submitPrompt">
          <label for="agent-prompt">想一起思考什么？</label>
          <textarea
            id="agent-prompt"
            v-model="prompt"
            rows="5"
            maxlength="8000"
            placeholder="例如：帮我设计一个把学习记录整理成知识笔记的流程"
          />
          <button class="primary-button" type="submit" :disabled="submitting || !prompt.trim()">
            {{ submitting ? '思考中…' : '发送给 Agent' }}
          </button>
        </form>
      </div>
    </div>
  </section>
</template>
