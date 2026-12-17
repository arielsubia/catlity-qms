import { Badge, Button, Layout, Menu, Typography } from 'antd'
import { useCallback, useEffect, useMemo, useState } from 'react'
import { Link, Outlet, useLocation, useNavigate } from 'react-router-dom'

import { listFindings } from '../api/findings-api'
import { getCurrentProfile, type CurrentProfile } from '../api/profile-api'
import { useAuth } from '../auth/use-auth'
import { NormativeConversationProvider } from '../ai-agent/conversation-provider'
import { OpenFindingsContext } from '../findings/open-findings-context'
import { visibleNavItems } from './nav-items'
import { NotificationBell } from './notification-bell'
import { NotificationInboxContext } from './notification-inbox-context'

const { Content, Header, Sider } = Layout

interface ProfileState {
  key: string
  profile: CurrentProfile | null
  loaded: boolean
}

export const AppLayout = () => {
  const { user, signOut } = useAuth()
  const { pathname } = useLocation()
  const navigate = useNavigate()
  const [collapsed, setCollapsed] = useState(false)
  const [isCompact, setIsCompact] = useState(false)
  const [signingOut, setSigningOut] = useState(false)
  const [openCount, setOpenCount] = useState<number | null>(null)
  const [profileState, setProfileState] = useState<ProfileState>({
    key: '',
    profile: null,
    loaded: false,
  })
  const [openCountKey, setOpenCountKey] = useState(0)
  const refreshOpenFindings = useCallback(() => {
    setOpenCountKey((key) => key + 1)
  }, [])
  const openFindings = useMemo(() => ({ refresh: refreshOpenFindings }), [refreshOpenFindings])
  const [inboxRevision, setInboxRevision] = useState(0)
  const refreshInbox = useCallback(() => {
    setInboxRevision((revision) => revision + 1)
  }, [])
  const inbox = useMemo(
    () => ({ revision: inboxRevision, refresh: refreshInbox }),
    [inboxRevision, refreshInbox],
  )
  const profileKey = user ? `${user.tenantId}:${user.email}` : ''
  const profile = profileState.key === profileKey ? profileState.profile : null
  const profileLoaded = profileState.key === profileKey && profileState.loaded

  useEffect(() => {
    if (!user) {
      return
    }
    let active = true
    const loadOpenCount = () => {
      void listFindings({ skip: 0, limit: 1, status: 'open' })
        .then((result) => {
          if (active) {
            setOpenCount(result.total)
          }
        })
        .catch(() => {
          if (active) {
            setOpenCount(null)
          }
        })
    }
    const handleVisibilityChange = () => {
      if (document.visibilityState === 'visible') {
        loadOpenCount()
      }
    }
    loadOpenCount()
    window.addEventListener('focus', loadOpenCount)
    document.addEventListener('visibilitychange', handleVisibilityChange)
    return () => {
      active = false
      window.removeEventListener('focus', loadOpenCount)
      document.removeEventListener('visibilitychange', handleVisibilityChange)
    }
  }, [user, pathname, openCountKey])

  useEffect(() => {
    if (!user) {
      return
    }
    let active = true
    void getCurrentProfile()
      .then(
        (result) => {
          if (active) setProfileState({ key: profileKey, profile: result, loaded: true })
        },
        () => {
          if (active) setProfileState({ key: profileKey, profile: null, loaded: true })
        },
      )
    return () => {
      active = false
    }
  }, [user, profileKey])

  const handleSignOut = async () => {
    setSigningOut(true)
    try {
      await signOut()
      navigate('/login', { replace: true })
    } finally {
      setSigningOut(false)
    }
  }

  const menuItems = user ? visibleNavItems(user.role) : []

  const handleMenuClick = ({ key }: { key: string }) => {
    const item = menuItems.find((entry) => entry.path === key)
    if (!item) {
      return
    }
    navigate(item.path)
    if (isCompact) {
      setCollapsed(true)
    }
  }

  if (!user) {
    return null
  }

  return (
    <OpenFindingsContext.Provider value={openFindings}>
      <NotificationInboxContext.Provider value={inbox}>
        <Layout className="app-layout">
          <Header
            className="app-header"
            style={{
              display: 'flex',
              alignItems: 'center',
              gap: 16,
              height: 'auto',
              minHeight: 64,
              padding: '12px 16px',
              lineHeight: 1.4,
              background: '#fff',
              color: 'rgba(0, 0, 0, 0.88)',
            }}
          >
            {isCompact && (
              <Button onClick={() => setCollapsed((isCollapsed) => !isCollapsed)}>
                {collapsed ? 'Open menu' : 'Close menu'}
              </Button>
            )}
            <div className="app-header-user">
              <Typography.Text strong>
                Name: {profile?.full_name ?? user.email}
              </Typography.Text>
              <Typography.Text type="secondary">
                Role: <Typography.Text strong>{user.role}</Typography.Text>
              </Typography.Text>
              <Typography.Text>
                <Typography.Text type="secondary">Organization</Typography.Text>{' '}
                {profile?.organization_name ??
                  (profileLoaded ? 'Organization unavailable' : 'Loading...')}
              </Typography.Text>
            </div>
            <NotificationBell />
            <Button onClick={handleSignOut} loading={signingOut}>
              Sign out
            </Button>
          </Header>
          <Layout className="app-body">
            <Sider
              collapsible
              collapsed={collapsed}
              breakpoint="lg"
              collapsedWidth={0}
              trigger={isCompact ? null : undefined}
              onBreakpoint={setIsCompact}
              onCollapse={setCollapsed}
            >
              <div className="app-sider-brand">Catlity QMS</div>
              <Menu
                theme="dark"
                mode="inline"
                selectedKeys={[pathname]}
                items={menuItems.map((item) => ({
                  key: item.path,
                  label: (
                    <Link to={item.path}>
                      <span className="nav-item-label">
                        {item.label}
                        {item.path === '/findings' && openCount !== null && (
                          <Badge count={openCount} showZero className="nav-findings-count" />
                        )}
                      </span>
                    </Link>
                  ),
                }))}
                onClick={handleMenuClick}
              />
            </Sider>
            <Content className="app-content">
              <NormativeConversationProvider key={`${user.tenantId}:${user.email}`}>
                <Outlet />
              </NormativeConversationProvider>
            </Content>
          </Layout>
        </Layout>
      </NotificationInboxContext.Provider>
    </OpenFindingsContext.Provider>
  )
}
