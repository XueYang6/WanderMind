export function useCosAssetUrl(path: string): string {
  const config = useRuntimeConfig()
  const baseUrl = config.public.cosBaseUrl.replace(/\/+$/, '')
  const assetPath = path.replace(/^\/+/, '')
  return `${baseUrl}/${assetPath}`
}
