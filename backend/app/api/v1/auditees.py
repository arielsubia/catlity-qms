from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.core.security import CurrentUser, require_role
from app.models.user import User
from app.schemas.auditee import AvailableAuditee

router = APIRouter(prefix="/auditees", tags=["auditees"])

AUDITEE_LIST_ROLES = ["admin", "qa_manager", "auditor", "lead_auditor"]


@router.get("/", response_model=list[AvailableAuditee])
def list_available_auditees(
    current_user: CurrentUser = Depends(require_role(AUDITEE_LIST_ROLES)),
    db: Session = Depends(get_db),
) -> list[User]:
    """List auditees within the caller's tenant for finding filters."""
    return (
        db.query(User)
        .filter(
            User.tenant_id == current_user.tenant_id,
            User.role == "auditee",
            User.is_active.is_(True),
        )
        .order_by(User.full_name, User.id)
        .all()
    )
