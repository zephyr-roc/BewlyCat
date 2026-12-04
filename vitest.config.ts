import { defineConfig } from 'vitest/config'

import { createSharedConfig } from './vite.config.ts'

// 上游 vite.config.ts 不再提供默认导出，Safari 兼容层的单元测试复用共享配置。
export default defineConfig({
  ...createSharedConfig(),
})
