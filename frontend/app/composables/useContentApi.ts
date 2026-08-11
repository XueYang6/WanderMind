import type { ContentKind, ContentListResponse } from '~/types/api'

export function useContentList(kind?: ContentKind, limit = 20) {
  const config = useRuntimeConfig()
  return useFetch<ContentListResponse>(`${config.public.apiBase}/content`, {
    query: { kind, limit },
  })
}
