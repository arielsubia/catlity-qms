import { apiRequest } from './http'

export interface AvailableAuditee {
  id: string
  full_name: string
}

export const listAuditees = (): Promise<AvailableAuditee[]> =>
  apiRequest<AvailableAuditee[]>('/api/v1/auditees/')
