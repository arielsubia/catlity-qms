import { render, screen } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { useState } from 'react'
import { MemoryRouter } from 'react-router-dom'
import { beforeEach, describe, expect, it, vi } from 'vitest'

import { startOnboarding } from '../api/onboarding-api'
import { getEmbedUrl } from '../api/quicksight-api'
import { AuthContext, type AuthContextValue } from '../auth/auth-context'
import type { SessionUser } from '../auth/auth-service'
import { NAV_ITEMS } from '../layout/nav-items'
import { AppRoutes } from './app-routes'

vi.mock('../api/audits-api', () => ({
  listAudits: vi.fn().mockResolvedValue({ items: [], total: 0, skip: 0, limit: 10 }),
  listAuditors: vi.fn().mockResolvedValue([]),
  getAudit: vi.fn(),
  createAudit: vi.fn(),
  updateAudit: vi.fn(),
  assignAuditor: vi.fn(),
  updateAuditStatus: vi.fn(),
}))

vi.mock('../api/findings-api', () => ({
  listFindings: vi.fn().mockResolvedValue({ items: [], total: 0, skip: 0, limit: 1 }),
  createFinding: vi.fn(),
  updateFinding: vi.fn(),
  updateFindingStatus: vi.fn(),
}))

vi.mock('../api/normative-api', () => ({
  queryNormative: vi.fn(),
}))

vi.mock('../api/onboarding-api', async () => {
  const actual =
    await vi.importActual<typeof import('../api/onboarding-api')>('../api/onboarding-api')
  return {
    ...actual,
    startOnboarding: vi.fn(),
    sendOnboardingMessage: vi.fn(),
  }
})

vi.mock('../api/quicksight-api', () => ({
  getEmbedUrl: vi.fn(),
}))

vi.mock('../api/notifications-api', () => ({
  listNotifications: vi.fn().mockResolvedValue({ items: [], unread_count: 0 }),
  markNotificationRead: vi.fn(),
  markAllNotificationsRead: vi.fn(),
  findingPath: (findingId: string | null) =>
    findingId ? `/findings?finding=${findingId}` : '/findings',
}))

const signedInUser: SessionUser = {
  email: 'ana@acme.com',
  tenantId: 'tenant-acme',
  role: 'auditor',
}

const renderRoutes = (path: string, user: SessionUser | null) => {
  const value: AuthContextValue = {
    user,
    signIn: async () => undefined,
    signOut: async () => undefined,
  }
  render(
    <AuthContext.Provider value={value}>
      <MemoryRouter initialEntries={[path]}>
        <AppRoutes />
      </MemoryRouter>
    </AuthContext.Provider>,
  )
}

const AuthHarness = ({
  initialPath,
  initialUser,
}: {
  initialPath: string
  initialUser: SessionUser | null
}) => {
  const [user, setUser] = useState(initialUser)
  const value: AuthContextValue = {
    user,
    signIn: async () => {
      setUser(signedInUser)
    },
    signOut: async () => {
      setUser(null)
    },
  }

  return (
    <AuthContext.Provider value={value}>
      <MemoryRouter initialEntries={[initialPath]}>
        <AppRoutes />
      </MemoryRouter>
    </AuthContext.Provider>
  )
}

describe('AppRoutes', () => {
  beforeEach(() => {
    vi.mocked(startOnboarding).mockResolvedValue({
      session_id: 'session-1',
      reply: 'Send the organization name and the industry, separated by a comma.',
      industry_selected: false,
      kb_assigned: false,
      checklists_created: false,
      admin_created: false,
      password_requested: false,
      knowledge_base_ids: null,
      tenant_id: null,
    })
  })

  it.each(NAV_ITEMS.map((item) => item.path))(
    'sends %s to login when there is no session',
    (path) => {
      renderRoutes(path, null)

      expect(screen.getByText('Sign in to Catlity QMS')).toBeInTheDocument()
      expect(screen.queryByText('This section is not available yet.')).not.toBeInTheDocument()
    },
  )

  it.each(
    NAV_ITEMS.filter(
      (item) => item.path !== '/audits' && item.path !== '/findings' && item.path !== '/ai-agent',
    ).map((item) => [item.path, item.label] as const),
  )('renders the %s placeholder for a signed-in user', (path, label) => {
    renderRoutes(path, signedInUser)

    expect(screen.getByRole('heading', { level: 2, name: label })).toBeInTheDocument()
    expect(screen.getByText('This section is not available yet.')).toBeInTheDocument()
  })

  it('shows the dashboard iframe for an admin', async () => {
    vi.mocked(getEmbedUrl).mockResolvedValue({
      embed_url: 'https://quicksight.aws.example/embed/one',
      expires_at: new Date(Date.now() + 15 * 60 * 1000).toISOString(),
    })

    renderRoutes('/dashboard', { ...signedInUser, role: 'admin' })

    expect(await screen.findByTitle('Compliance dashboard')).toHaveAttribute(
      'src',
      'https://quicksight.aws.example/embed/one',
    )
    expect(screen.queryByText('This section is not available yet.')).not.toBeInTheDocument()
  })

  it('renders the audits screen for a signed-in user', async () => {
    renderRoutes('/audits', signedInUser)

    expect(await screen.findByRole('heading', { level: 2, name: 'Audits' })).toBeInTheDocument()
    expect(screen.queryByText('This section is not available yet.')).not.toBeInTheDocument()
  })

  it('renders the AI agent chat for a signed-in user', () => {
    renderRoutes('/ai-agent', signedInUser)

    expect(screen.getByRole('heading', { level: 2, name: 'AI Agent ✨' })).toBeInTheDocument()
    expect(screen.getByRole('textbox', { name: 'Question' })).toBeInTheDocument()
    expect(screen.getByRole('button', { name: 'Send' })).toBeInTheDocument()
    expect(screen.queryByText('This section is not available yet.')).not.toBeInTheDocument()
  })

  it('sends /notifications to login when there is no session', () => {
    renderRoutes('/notifications', null)

    expect(screen.getByText('Sign in to Catlity QMS')).toBeInTheDocument()
  })

  it('renders the notification center for a signed-in user', async () => {
    renderRoutes('/notifications', signedInUser)

    expect(
      await screen.findByRole('heading', { level: 2, name: 'Notifications' }),
    ).toBeInTheDocument()
    expect(await screen.findByText('No notifications')).toBeInTheDocument()
  })

  it('renders the findings screen for a signed-in user', async () => {
    renderRoutes('/findings', signedInUser)

    expect(await screen.findByRole('heading', { level: 2, name: 'Findings' })).toBeInTheDocument()
    expect(screen.getByRole('button', { name: 'New finding' })).toBeInTheDocument()
    expect(screen.queryByText('This section is not available yet.')).not.toBeInTheDocument()
  })

  it.each(['/', '/missing'])('sends %s to login without a session', (path) => {
    renderRoutes(path, null)
    expect(screen.getByText('Sign in to Catlity QMS')).toBeInTheDocument()
  })

  it.each(['/', '/missing'])('sends %s to the dashboard with a session', (path) => {
    renderRoutes(path, signedInUser)
    expect(screen.getByRole('heading', { level: 2, name: 'Dashboard' })).toBeInTheDocument()
  })

  it('opens onboarding outside the authenticated layout', async () => {
    renderRoutes('/onboarding', null)

    expect(
      await screen.findByRole('heading', { level: 2, name: 'Register your organization' }),
    ).toBeInTheDocument()
    expect(screen.getByRole('heading', { name: 'Catlity QMS' })).toBeInTheDocument()
    expect(screen.queryByRole('button', { name: 'Sign out' })).not.toBeInTheDocument()
  })

  it('sends a signed-in user from /onboarding to the dashboard', () => {
    renderRoutes('/onboarding', signedInUser)

    expect(screen.getByRole('heading', { level: 2, name: 'Dashboard' })).toBeInTheDocument()
    expect(
      screen.queryByRole('heading', { level: 2, name: 'Register your organization' }),
    ).not.toBeInTheDocument()
  })

  it.each(['/login', '/register'])('sends a signed-in user from %s to the dashboard', (path) => {
    renderRoutes(path, signedInUser)
    expect(screen.getByRole('heading', { level: 2, name: 'Dashboard' })).toBeInTheDocument()
  })

  it('opens the dashboard after a successful sign-in', async () => {
    render(<AuthHarness initialPath="/login" initialUser={null} />)

    await userEvent.type(screen.getByLabelText('Email'), 'ana@acme.com')
    await userEvent.type(screen.getByLabelText('Password'), 'SuperSecret123!')
    await userEvent.click(screen.getByRole('button', { name: 'Sign in' }))

    expect(await screen.findByRole('heading', { level: 2, name: 'Dashboard' })).toBeInTheDocument()
  })

  it('returns to login after sign-out', async () => {
    render(<AuthHarness initialPath="/audits" initialUser={signedInUser} />)

    await userEvent.click(screen.getByRole('button', { name: 'Sign out' }))

    expect(await screen.findByText('Sign in to Catlity QMS')).toBeInTheDocument()
    expect(screen.queryByRole('heading', { level: 2, name: 'Audits' })).not.toBeInTheDocument()
  })

  it('moves between login and register by url', async () => {
    renderRoutes('/login', null)

    await userEvent.click(screen.getByRole('button', { name: 'Create one' }))
    expect(screen.getByText('Create your account')).toBeInTheDocument()

    await userEvent.click(screen.getByRole('button', { name: 'Sign in' }))
    expect(screen.getByText('Sign in to Catlity QMS')).toBeInTheDocument()
  })
})
