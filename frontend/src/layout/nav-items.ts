import { canViewDashboard } from '../dashboard/permissions'

export const NAV_ITEMS = [
  { key: 'dashboard', label: 'Dashboard', path: '/dashboard' },
  { key: 'audits', label: 'Audits', path: '/audits' },
  { key: 'findings', label: 'Findings', path: '/findings' },
  { key: 'evidence', label: 'Evidence', path: '/evidence' },
  { key: 'ai-agent', label: 'AI Agent ✨', path: '/ai-agent' },
  { key: 'settings', label: 'Settings', path: '/settings' },
] as const

export const visibleNavItems = (role: string) =>
  NAV_ITEMS.filter((item) => item.path !== '/dashboard' || canViewDashboard(role))
