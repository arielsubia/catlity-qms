"""Tenant scoped record visibility rules for authenticated users."""

from sqlalchemy.orm import Query, Session

from app.core.security import CurrentUser
from app.models.finding import Finding
from app.models.user import User


def active_auditee_id(db: Session, current_user: CurrentUser) -> str | None:
    """Return the active auditee profile id for the caller, if one exists."""
    if current_user.role != "auditee" or not current_user.sub:
        return None
    return (
        db.query(User.id)
        .filter(
            User.cognito_sub == current_user.sub,
            User.tenant_id == current_user.tenant_id,
            User.role == "auditee",
            User.is_active.is_(True),
        )
        .scalar()
    )


def has_assigned_finding(
    db: Session, tenant_id: str, audit_id: str, auditee_id: str
) -> bool:
    """Return whether this auditee has a finding on the audit."""
    return (
        db.query(Finding.id)
        .filter(
            Finding.tenant_id == tenant_id,
            Finding.audit_id == audit_id,
            Finding.assignee_id == auditee_id,
        )
        .first()
        is not None
    )


def scope_findings_to_caller(
    query: Query, db: Session, current_user: CurrentUser
) -> Query:
    """Restrict auditees to their own findings while preserving other roles."""
    if current_user.role != "auditee":
        return query
    auditee_id = active_auditee_id(db, current_user)
    if auditee_id is None:
        return query.filter(False)
    return query.filter(Finding.assignee_id == auditee_id)
