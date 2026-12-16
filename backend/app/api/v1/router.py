from fastapi import APIRouter

from app.api.v1.auditees import router as auditees_router
from app.api.v1.auditors import router as auditors_router
from app.api.v1.audits import router as audits_router
from app.api.v1.auth import router as auth_router
from app.api.v1.corrective_actions import router as corrective_actions_router
from app.api.v1.evidence import router as evidence_router
from app.api.v1.finding_evidence import router as finding_evidence_router
from app.api.v1.findings import router as findings_router
from app.api.v1.health import router as health_router
from app.api.v1.normative import router as normative_router
from app.api.v1.notifications import router as notifications_router
from app.api.v1.onboarding import router as onboarding_router
from app.api.v1.quicksight import router as quicksight_router
from app.api.v1.reports import router as reports_router
from app.api.v1.tenants import router as tenants_router

api_router = APIRouter(prefix="/api/v1")
api_router.include_router(health_router)
api_router.include_router(auth_router)
api_router.include_router(tenants_router)
api_router.include_router(audits_router)
api_router.include_router(auditors_router)
api_router.include_router(auditees_router)
api_router.include_router(findings_router)
api_router.include_router(finding_evidence_router)
api_router.include_router(corrective_actions_router)
api_router.include_router(evidence_router)
api_router.include_router(notifications_router)
api_router.include_router(onboarding_router)
api_router.include_router(quicksight_router)
api_router.include_router(normative_router)
api_router.include_router(reports_router)
