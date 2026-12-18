/** Restrict the inherited DSH file-tool family for every Agent in this preset. @module */

export const name = 'portable-file-tools'
export const inject = ['tools']

const FILE_TOOLS = Object.freeze([
  'read',
  'read_image',
  'write',
  'edit',
  'apply_patch',
  'glob',
  'grep',
])

/**
 * Apply the configured profile-wide file-tool restriction to each Agent scope.
 * @param ctx - scoped plugin context.
 * @returns nothing; Cordis owns every registration through the plugin effect lifecycle.
 */
export function apply(ctx) {
  if (process.env.PORTABLE_BUILTIN_FILE_TOOLS !== '0') return
  ctx.on('agent/created', ({ agent }) => {
    const deny = FILE_TOOLS.filter(name => agent.ctx.tools.get(name, agent) !== undefined)
    if (deny.length > 0) agent.ctx.tools.restrict({ deny })
  }, { global: true })
}
