import { useEffect, useState, type FormEvent } from 'react'
import { createRoot } from 'react-dom/client'
import type {
  AdminProfile,
  ApiResponse,
  AuthResult,
  HealthReport,
} from '@afk/shared-types'
import { apiUrl } from '@afk/shared-utils'
import '@fontsource/be-vietnam-pro/400.css'
import '@fontsource/be-vietnam-pro/500.css'
import '@fontsource/be-vietnam-pro/600.css'
import '@fontsource/be-vietnam-pro/700.css'
import '@fontsource-variable/lora'
import './style.css'

const navigation = {
  World: [
    'Players',
    'Characters',
    'Heroes',
    'Jobs',
    'Skills',
    'Monsters',
    'Maps',
    'Campaign',
  ],
  Balance: [
    'Items',
    'Equipment',
    'Combat Config',
    'AI Config',
    'AFK Config',
    'Summon Config',
    'Events',
  ],
  Operations: ['Assets', 'Localization', 'System Settings', 'Audit Logs'],
}
type Dashboard = {
  health: HealthReport
  environment: string
  configVersion: string
}
class RequestError extends Error {
  constructor(
    readonly status: number,
    message: string,
  ) {
    super(message)
  }
}
async function request<T>(
  path: string,
  method = 'GET',
  token?: string,
  body?: object,
) {
  const response = await fetch(
    apiUrl(import.meta.env.VITE_API_ORIGIN ?? '', 'admin/' + path),
    {
      method,
      credentials: 'include',
      headers: {
        ...(token ? { Authorization: 'Bearer ' + token } : {}),
        ...(body ? { 'Content-Type': 'application/json' } : {}),
      },
      body: body ? JSON.stringify(body) : undefined,
    },
  )
  const result: ApiResponse<T> = await response.json()
  if (!response.ok || !('data' in result)) {
    throw new RequestError(
      response.status,
      'error' in result ? result.error.message : 'Request failed',
    )
  }
  return result.data
}

function App() {
  const [auth, setAuth] = useState<AuthResult | null>(null)
  const [dashboard, setDashboard] = useState<Dashboard | null>(null)
  const [checking, setChecking] = useState(true)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState('')
  const profile = auth?.user as AdminProfile | undefined
  const canRead = profile?.permissions.includes('dashboard:read')

  useEffect(() => {
    let mounted = true
    request<AuthResult>('auth/refresh', 'POST')
      .then((session) => {
        if (mounted) setAuth(session)
      })
      .catch(() => undefined)
      .finally(() => {
        if (mounted) setChecking(false)
      })
    return () => {
      mounted = false
    }
  }, [])

  const token = auth?.accessToken
  useEffect(() => {
    if (!token || !canRead) return
    let mounted = true
    request<Dashboard>('dashboard', 'GET', token)
      .then((value) => {
        if (mounted) setDashboard(value)
      })
      .catch((failure: unknown) => {
        if (!mounted) return
        if (failure instanceof RequestError && failure.status === 401) {
          void request<AuthResult>('auth/refresh', 'POST')
            .then((session) => {
              if (mounted) setAuth(session)
            })
            .catch(() => {
              if (mounted) setAuth(null)
            })
        } else {
          setDashboard(null)
          setError(
            failure instanceof RequestError
              ? failure.message
              : 'Could not load system status.',
          )
        }
      })
    return () => {
      mounted = false
    }
  }, [token, canRead])

  async function login(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    setBusy(true)
    setError('')
    try {
      setAuth(
        await request<AuthResult>(
          'auth/login',
          'POST',
          undefined,
          Object.fromEntries(new FormData(event.currentTarget)),
        ),
      )
    } catch (failure) {
      setError(
        failure instanceof RequestError
          ? failure.message
          : 'Could not reach the administration API.',
      )
    } finally {
      setBusy(false)
    }
  }
  async function logout() {
    setBusy(true)
    setError('')
    try {
      await request('auth/logout', 'POST', auth?.accessToken)
      setAuth(null)
      setDashboard(null)
    } catch {
      setError('Could not sign out. Try again.')
    } finally {
      setBusy(false)
    }
  }
  if (checking)
    return (
      <main className="gate" role="status">
        Checking your session…
      </main>
    )
  if (!profile)
    return (
      <main className="gate">
        <section className="login">
          <div className="brand">Tinh Hải Ký</div>
          <h1>Admin sign-in</h1>
          <form onSubmit={login}>
            <label>
              Email
              <input
                required
                type="email"
                name="email"
                autoComplete="email"
                maxLength={254}
              />
            </label>
            <label>
              Password
              <input
                required
                type="password"
                name="password"
                autoComplete="current-password"
                maxLength={128}
              />
            </label>
            <button disabled={busy} type="submit">
              Sign in
            </button>
          </form>
          {error && <p role="alert">{error}</p>}
        </section>
      </main>
    )

  return (
    <div className="shell">
      <aside>
        <div className="brand">Tinh Hải Ký</div>
        <nav aria-label="Management">
          <a href="#dashboard" aria-current="page">
            Dashboard
          </a>
          {Object.entries(navigation).map(([group, entries]) => (
            <details key={group}>
              <summary>{group}</summary>
              <ul>
                {entries.map((entry) => (
                  <li key={entry}>
                    {entry} <small>Unavailable</small>
                  </li>
                ))}
              </ul>
            </details>
          ))}
        </nav>
      </aside>
      <div className="workspace">
        <header>
          <div>
            <strong>{profile.displayName}</strong>
            <span>{profile.email}</span>
          </div>
          <button disabled={busy} onClick={() => void logout()}>
            Sign out
          </button>
        </header>
        <main id="dashboard">
          <h1>System overview</h1>
          <p>{profile.roles.join(', ') || 'No roles assigned'}</p>
          {error && <p role="alert">{error}</p>}
          {!canRead ? (
            <p role="status">Your account lacks dashboard access.</p>
          ) : (
            <section
              className="cards"
              aria-label="System status"
              aria-busy={!dashboard && !error}
            >
              {dashboard ? (
                <>
                  <Status
                    title="Application"
                    value={dashboard.health.status}
                    detail={'Version ' + dashboard.health.version}
                  />
                  <Status
                    title="PostgreSQL"
                    value={dashboard.health.database}
                  />
                  <Status title="Redis" value={dashboard.health.redis} />
                  <Status
                    title="Environment"
                    value={dashboard.environment}
                    detail={'Config ' + dashboard.configVersion}
                  />
                </>
              ) : (
                !error && <p role="status">Checking service health…</p>
              )}
            </section>
          )}
        </main>
      </div>
    </div>
  )
}
function Status({
  title,
  value,
  detail,
}: {
  title: string
  value: string
  detail?: string
}) {
  return (
    <article>
      <h2>{title}</h2>
      <strong
        className={['down', 'degraded'].includes(value) ? 'degraded' : 'state'}
      >
        {value}
      </strong>
      {detail && <p>{detail}</p>}
    </article>
  )
}
const root = document.getElementById('root')
if (!root) throw new Error('Admin root element is required')
createRoot(root).render(<App />)
