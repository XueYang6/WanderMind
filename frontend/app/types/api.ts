export type ContentKind = 'blog' | 'knowledge' | 'learning'
export type ContentStatus = 'draft' | 'published'

export interface ContentSummary {
  id: number
  title: string
  slug: string
  summary: string
  kind: ContentKind
  status: ContentStatus
  tags: string[]
  published_at: string | null
  created_at: string
}

export interface ContentDetail extends ContentSummary {
  body: string
  updated_at: string
}

export interface ContentListResponse {
  items: ContentSummary[]
  total: number
}

export interface AgentStatus {
  configured: boolean
  model: string | null
}

export interface AgentChatResponse {
  answer: string
  model: string
}
