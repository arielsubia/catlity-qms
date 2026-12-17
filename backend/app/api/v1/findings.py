import logging
from datetime import UTC, datetime
from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy.orm import Query as SqlQuery
from sqlalchemy.orm import Session

from app.core.database import get_db
from app.core.security import CurrentUser, get_current_user, require_role
from app.models.audit import Audit
from app.models.finding import Finding
from app.models.user import User
from app.schemas.finding import (
    FindingCreate,
    FindingListResponse,
    FindingResponse,
    FindingStatusUpdate,
    FindingType,
    FindingUpdate,
)
from app.services.notifications import get_notification_service
from app.services.tenant_visibility import (
    active_auditee_id,
    has_assigned_finding,
    scope_findings_to_caller,
)

router = APIRouter(tags=["findings"])
logger = logging.getLogger(__name__)

# The QA manager and the auditee consult findings and do not record them.
FINDING_EDITOR_ROLES = ["auditor", "admin", "lead_auditor"]
# One forward step while the assigned auditee is still correcting the finding.
WORK_NEXT = {
    "open": "in_progress",
    "in_progress": "resolved",
}
# Verification, rejection, and closing. Rejection returns the finding to work.
VERIFY_NEXT = {
    "resolved": frozenset({"verified", "in_progress"}),
    "verified": frozenset({"closed"}),
}
ADMIN_ROLES = frozenset({"admin"})
VERIFIER_ROLES = frozenset({"auditor", "lead_auditor", "admin"})


def _utcnow() -> datetime:
    return datetime.now(UTC)


def _holds_role(current_user: CurrentUser, roles: frozenset[str]) -> bool:
    """True when the token role or a Cognito group matches one of ``roles``."""
    held = {current_user.role, *current_user.groups}
    return not held.isdisjoint(roles)


def _is_assigned_auditee(db: Session, current_user: CurrentUser, finding: Finding) -> bool:
    """True when the caller is the active auditee stored on the finding."""
    if not current_user.sub or not finding.assignee_id:
        return False
    assignee = (
        db.query(User)
        .filter(
            User.id == finding.assignee_id,
            User.cognito_sub == current_user.sub,
            User.tenant_id == current_user.tenant_id,
            User.role == "auditee",
            User.is_active.is_(True),
        )
        .first()
    )
    return assignee is not None


def _allowed_status_targets(
    db: Session, current_user: CurrentUser, finding: Finding
) -> set[str]:
    """Return the statuses this caller may store from the finding's current one."""
    allowed: set[str] = set()
    if _holds_role(current_user, ADMIN_ROLES) or _is_assigned_auditee(
        db, current_user, finding
    ):
        step = WORK_NEXT.get(finding.status)
        if step:
            allowed.add(step)
    if _holds_role(current_user, VERIFIER_ROLES):
        allowed.update(VERIFY_NEXT.get(finding.status, ()))
    return allowed


def _get_tenant_audit(
    db: Session,
    audit_id: str,
    tenant_id: str,
    current_user: CurrentUser | None = None,
) -> Audit:
    """Return the audit when it belongs to the caller, otherwise 404.

    A missing row and a row owned by another tenant share the same response
    so the API does not reveal that the other tenant's audit exists.
    """
    audit = (
        db.query(Audit)
        .filter(Audit.id == audit_id, Audit.tenant_id == tenant_id)
        .first()
    )
    if audit is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Audit not found",
        )
    if current_user and current_user.role == "auditee":
        auditee_id = active_auditee_id(db, current_user)
        if auditee_id is None or not has_assigned_finding(
            db, tenant_id, audit_id, auditee_id
        ):
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="Audit not found",
            )
    return audit


def _get_tenant_auditee(db: Session, tenant_id: str, user_id: str) -> User:
    """Return an active auditee of this tenant, or 422 when the id does not match."""
    assignee = (
        db.query(User)
        .filter(
            User.id == user_id,
            User.tenant_id == tenant_id,
            User.role == "auditee",
            User.is_active.is_(True),
        )
        .first()
    )
    if assignee is None:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail="Assignee must be an active auditee in this tenant",
        )
    return assignee


def _get_tenant_finding(
    db: Session,
    finding_id: str,
    tenant_id: str,
    current_user: CurrentUser | None = None,
) -> Finding:
    """Return the finding when it belongs to the caller, otherwise 404."""
    query = db.query(Finding).filter(
        Finding.id == finding_id, Finding.tenant_id == tenant_id
    )
    if current_user and current_user.role == "auditee":
        auditee_id = active_auditee_id(db, current_user)
        query = query.filter(
            Finding.assignee_id == auditee_id if auditee_id else False
        )
    finding = query.first()
    if finding is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Finding not found",
        )
    return finding


def _assignee_names(
    db: Session, tenant_id: str, assignee_ids: list[str | None]
) -> dict[str, str]:
    """Resolve names only for users belonging to the finding tenant."""
    ids = {assignee_id for assignee_id in assignee_ids if assignee_id is not None}
    if not ids:
        return {}
    return dict(
        db.query(User.id, User.full_name)
        .filter(User.tenant_id == tenant_id, User.id.in_(ids))
        .all()
    )


def _finding_response(db: Session, finding: Finding) -> FindingResponse:
    """Build a finding response with a tenant-scoped assignee display name."""
    assignee_name = _assignee_names(
        db, finding.tenant_id, [finding.assignee_id]
    ).get(finding.assignee_id or "")
    return FindingResponse.model_validate(finding).model_copy(
        update={"assignee_name": assignee_name}
    )


def _page_findings(
    query: SqlQuery, db: Session, tenant_id: str, skip: int, limit: int
) -> FindingListResponse:
    """Return one tenant-scoped page with assignee names resolved in one query."""
    total = query.count()
    findings = (
        query.order_by(Finding.created_at.desc(), Finding.id.desc())
        .offset(skip)
        .limit(limit)
        .all()
    )
    names = _assignee_names(
        db, tenant_id, [finding.assignee_id for finding in findings]
    )
    items = [
        FindingResponse.model_validate(finding).model_copy(
            update={"assignee_name": names.get(finding.assignee_id or "")}
        )
        for finding in findings
    ]
    return FindingListResponse(items=items, total=total, skip=skip, limit=limit)


@router.post(
    "/audits/{audit_id}/findings",
    response_model=FindingResponse,
    status_code=status.HTTP_201_CREATED,
)
def create_finding(
    audit_id: str,
    finding_in: FindingCreate,
    current_user: CurrentUser = Depends(require_role(FINDING_EDITOR_ROLES)),
    db: Session = Depends(get_db),
) -> FindingResponse:
    """Create a finding on an audit that belongs to the caller's tenant.

    The new row always starts as ``open``. An optional ``assignee_id`` must
    be an active auditee of the same tenant. That person receives the
    finding-assigned email after the row is stored. A mail failure stays in
    the notification history and still returns the finding.
    """
    audit = _get_tenant_audit(
        db, audit_id, current_user.tenant_id, current_user
    )
    assignee = None
    if finding_in.assignee_id:
        assignee = _get_tenant_auditee(
            db, current_user.tenant_id, finding_in.assignee_id
        )
    finding = Finding(
        tenant_id=current_user.tenant_id,
        audit_id=audit_id,
        title=finding_in.title,
        description=finding_in.description,
        finding_type=finding_in.finding_type,
        severity=finding_in.severity,
        clause_reference=finding_in.clause_reference,
        status="open",
        assignee_id=assignee.id if assignee else None,
    )
    db.add(finding)
    db.commit()
    db.refresh(finding)
    if assignee is not None:
        try:
            get_notification_service().send_finding_assigned(
                tenant_id=current_user.tenant_id,
                finding_id=finding.id,
                recipient_email=assignee.email,
                recipient_name=assignee.full_name,
                finding_title=finding.title,
                audit_name=audit.title,
            )
        except Exception:
            logger.exception("finding %s assignment email was not recorded", finding.id)
    return _finding_response(db, finding)


@router.get(
    "/audits/{audit_id}/findings",
    response_model=FindingListResponse,
)
def list_audit_findings(
    audit_id: str,
    skip: Annotated[int, Query(ge=0)] = 0,
    limit: Annotated[int, Query(ge=1, le=100)] = 50,
    current_user: CurrentUser = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> FindingListResponse:
    """List findings recorded on one audit of the caller's tenant."""
    _get_tenant_audit(db, audit_id, current_user.tenant_id, current_user)
    query = db.query(Finding).filter(
        Finding.tenant_id == current_user.tenant_id,
        Finding.audit_id == audit_id,
    )
    query = scope_findings_to_caller(query, db, current_user)
    return _page_findings(query, db, current_user.tenant_id, skip, limit)


@router.get("/findings", response_model=FindingListResponse)
def list_findings(
    skip: Annotated[int, Query(ge=0)] = 0,
    limit: Annotated[int, Query(ge=1, le=100)] = 50,
    finding_type: Annotated[FindingType | None, Query()] = None,
    audit_id: Annotated[str | None, Query(max_length=36)] = None,
    finding_status: Annotated[str | None, Query(alias="status", max_length=50)] = None,
    responsible_id: Annotated[str | None, Query(max_length=36)] = None,
    current_user: CurrentUser = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> FindingListResponse:
    """List findings for the tenant claim ``custom:tenant_id``.

    ``skip`` and ``limit`` page the result. ``finding_type``, ``audit_id``,
    ``status``, and ``responsible_id`` are optional read filters. Auditees
    are always restricted to findings assigned to their profile.
    """
    query = db.query(Finding).filter(Finding.tenant_id == current_user.tenant_id)
    query = scope_findings_to_caller(query, db, current_user)
    if finding_type:
        query = query.filter(Finding.finding_type == finding_type)
    if audit_id:
        query = query.filter(Finding.audit_id == audit_id)
    if finding_status:
        query = query.filter(Finding.status == finding_status)
    if current_user.role != "auditee" and responsible_id == "unassigned":
        query = query.filter(Finding.assignee_id.is_(None))
    elif current_user.role != "auditee" and responsible_id:
        query = query.filter(Finding.assignee_id == responsible_id)
    return _page_findings(query, db, current_user.tenant_id, skip, limit)


@router.patch("/findings/{finding_id}", response_model=FindingResponse)
def update_finding(
    finding_id: str,
    finding_in: FindingUpdate,
    current_user: CurrentUser = Depends(require_role(FINDING_EDITOR_ROLES)),
    db: Session = Depends(get_db),
) -> FindingResponse:
    """Update a finding's descriptive fields and optional assignee."""
    finding = _get_tenant_finding(
        db, finding_id, current_user.tenant_id, current_user
    )
    update_data = finding_in.model_dump(exclude_unset=True)
    assignment_changed = "assignee_id" in update_data
    previous_assignee_id = finding.assignee_id
    previous_assignee = None
    new_assignee = None
    if assignment_changed and previous_assignee_id:
        previous_assignee = (
            db.query(User)
            .filter(
                User.id == previous_assignee_id,
                User.tenant_id == current_user.tenant_id,
            )
            .first()
        )
    assignee_id = update_data.get("assignee_id")
    if assignee_id:
        new_assignee = _get_tenant_auditee(
            db, current_user.tenant_id, assignee_id
        )
        update_data["assignee_id"] = new_assignee.id
    for field, value in update_data.items():
        setattr(finding, field, value)
    db.commit()
    db.refresh(finding)
    if assignment_changed and previous_assignee_id != finding.assignee_id:
        audit_title = (
            db.query(Audit.title)
            .filter(
                Audit.id == finding.audit_id,
                Audit.tenant_id == current_user.tenant_id,
            )
            .scalar()
            or ""
        )
        if new_assignee is not None:
            try:
                get_notification_service().send_finding_assigned(
                    tenant_id=current_user.tenant_id,
                    finding_id=finding.id,
                    recipient_email=new_assignee.email,
                    recipient_name=new_assignee.full_name,
                    finding_title=finding.title,
                    audit_name=audit_title,
                )
            except Exception:
                logger.exception("finding %s assignment notification failed", finding.id)
        if previous_assignee is not None:
            try:
                get_notification_service().record_finding_unassigned(
                    tenant_id=current_user.tenant_id,
                    finding_id=finding.id,
                    recipient_email=previous_assignee.email,
                    finding_title=finding.title,
                )
            except Exception:
                logger.exception("finding %s unassignment notification failed", finding.id)
    return _finding_response(db, finding)


@router.patch("/findings/{finding_id}/status", response_model=FindingResponse)
def update_finding_status(
    finding_id: str,
    status_in: FindingStatusUpdate,
    current_user: CurrentUser = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> FindingResponse:
    """Move a finding one allowed step and record the transition time.

    The assigned auditee, or a tenant admin, moves ``open`` to
    ``in_progress`` and ``in_progress`` to ``resolved``. An auditor, a
    lead auditor, or an admin moves ``resolved`` to ``verified``, rejects
    ``resolved`` back to ``in_progress``, or moves ``verified`` to
    ``closed``. Any other change returns 422.
    """
    finding = _get_tenant_finding(
        db, finding_id, current_user.tenant_id, current_user
    )
    allowed = _allowed_status_targets(db, current_user, finding)
    if status_in.status not in allowed:
        if allowed or _holds_role(current_user, ADMIN_ROLES):
            raise HTTPException(
                status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
                detail=(
                    f"Cannot change status from {finding.status} to {status_in.status}"
                ),
            )
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="You cannot change this finding's status",
        )
    finding.status = status_in.status
    finding.status_changed_at = _utcnow()
    db.commit()
    db.refresh(finding)
    return _finding_response(db, finding)
