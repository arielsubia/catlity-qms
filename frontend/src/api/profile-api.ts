import { apiRequest } from './http'

export interface CurrentProfile {
  tenant_id: string
  role: string
  full_name: string
  organization_name: string
}

export const getCurrentProfile = (): Promise<CurrentProfile> =>
  apiRequest<CurrentProfile>('/api/v1/auth/me')
