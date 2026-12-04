/** @type {import('next').NextConfig} */
const nextConfig = {
  reactStrictMode: true,
}

// `npm run build:ring` sets RING_EXPORT to build a static copy in its own folder,
// so it never touches the dev server's .next
if (process.env.RING_EXPORT) {
  nextConfig.output = 'export'
  nextConfig.distDir = '.next-ring'
  nextConfig.images = { unoptimized: true }
}

module.exports = nextConfig
