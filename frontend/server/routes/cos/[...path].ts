const FORWARDED_REQUEST_HEADERS = [
  'if-match',
  'if-modified-since',
  'if-none-match',
  'if-unmodified-since',
  'range',
]

export default defineEventHandler(async (event) => {
  const config = useRuntimeConfig(event)
  const proxyTarget = config.cosProxyTarget.trim()

  if (!proxyTarget) {
    throw createError({
      statusCode: 503,
      statusMessage: 'COS proxy is not configured',
    })
  }

  const method = getMethod(event)
  if (method !== 'GET' && method !== 'HEAD') {
    throw createError({ statusCode: 405, statusMessage: 'Method not allowed' })
  }

  const assetPath = (getRouterParam(event, 'path') || '').replace(/^\/+/, '')
  const baseUrl = proxyTarget.endsWith('/') ? proxyTarget : `${proxyTarget}/`
  const targetUrl = new URL(assetPath, baseUrl)
  targetUrl.search = getRequestURL(event).search

  const headers = new Headers()
  for (const name of FORWARDED_REQUEST_HEADERS) {
    const value = getRequestHeader(event, name)
    if (value) headers.set(name, value)
  }

  const response = await fetch(targetUrl, { method, headers, redirect: 'follow' })
  return sendWebResponse(event, response)
})
