import type { CollectionConfig } from 'payload'
import { hasRole } from '../../access'

/**
 * I2 Match predictions: one per (match, member). Who wins (home · draw · away), open until kick-off; settled when the
 * match is over (right: +10 points). Written by the chat (`predict`); read by `predictions` (src/chat/predictions.ts).
 */
export const Predictions: CollectionConfig = {
  slug: 'predictions',
  admin: { group: 'Chat', defaultColumns: ['match', 'member', 'pick', 'result', 'points'] },
  access: {
    read: ({ req }) => hasRole(req.user as never, 'moderator'),
    create: () => false, update: () => false,
    delete: ({ req }) => hasRole(req.user as never, 'owner'),
  },
  fields: [
    { name: 'key', type: 'text', required: true, unique: true, index: true, admin: { readOnly: true } },   // '<match>|<member>'
    { name: 'match', type: 'relationship', relationTo: 'matches', required: true, index: true },
    { name: 'member', type: 'relationship', relationTo: 'members', required: true, index: true },
    { name: 'pick', type: 'select', required: true, options: ['home', 'draw', 'away'] },
    { name: 'result', type: 'select', defaultValue: 'waiting', index: true, options: ['waiting', 'right', 'wrong', 'void'] },
    { name: 'points', type: 'number', defaultValue: 0 },
  ],
}
