import { withPayload } from '@payloadcms/next/withPayload'
import type { NextConfig } from 'next'
import path from 'path'
import { fileURLToPath } from 'url'

const __filename = fileURLToPath(import.meta.url)
const dirname = path.dirname(__filename)

const nextConfig: NextConfig = {
  images: {
    localPatterns: [
      {
        pathname: '/api/media/file/**',
      },
    ],
  },
  webpack: (webpackConfig) => {
    webpackConfig.resolve.extensionAlias = {
      '.cjs': ['.cts', '.cjs'],
      '.js': ['.ts', '.tsx', '.js', '.jsx'],
      '.mjs': ['.mts', '.mjs'],
    }

    return webpackConfig
  },
  // back-office server actions receive chat avatar photos (up to 5 MB)
  experimental: { serverActions: { bodySizeLimit: '6mb' } },
  // the monorepo's root: the shared package (packages/shared) lives outside this app's folder
  turbopack: {
    root: path.resolve(dirname, '../..'),
  },
  outputFileTracingRoot: path.resolve(dirname, '../..'),
  transpilePackages: ['@oddsclub/shared'],
}

export default withPayload(nextConfig, { devBundleServerPackages: false })
