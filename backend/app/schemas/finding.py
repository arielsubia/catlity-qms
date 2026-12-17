from datetime import datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator

FindingType = Literal[
    "major_nc",
    "minor_nc",
    "observation",
    "improvement_opportunity",
]
FindingStatus = Literal[
    "open",
    "in_progress",
    "resolved",
    "verified",
    "closed",
]


class FindingCreate(BaseModel):
    """Fields the client may set when recording a finding.

    Status is not accepted here. The API always stores ``open``.
    ``assignee_id`` is optional. When it is set, the user must be an active
    auditee of the same tenant, and the API mails that person.
    """

    title: str = Field(..., min_length=1, max_length=255)
    description: str | None = None
    finding_type: FindingType = "minor_nc"
    severity: str = Field(default="medium", min_length=1, max_length=50)
    clause_reference: str | None = Field(None, max_length=100)
    assignee_id: str | None = Field(None, min_length=1, max_length=36)


class FindingUpdate(BaseModel):
    """Partial update of descriptive fields and optional assignee.

    Status and the parent audit stay out of this payload. ``assignee_id`` may
    be set to an active same-tenant auditee or explicitly cleared with null.
    """

    title: str | None = Field(None, min_length=1, max_length=255)
    description: str | None = None
    finding_type: FindingType | None = None
    severity: str | None = Field(None, min_length=1, max_length=50)
    clause_reference: str | None = Field(None, max_length=100)
    assignee_id: str | None = Field(None, min_length=1, max_length=36)

    @field_validator("title", "finding_type", "severity")
    @classmethod
    def reject_explicit_null(cls, value: str | None) -> str | None:
        """Keep non-nullable columns from being cleared with JSON null."""
        if value is None:
            raise ValueError("cannot be null")
        return value


class FindingStatusUpdate(BaseModel):
    """Target status for one allowed finding transition."""

    status: FindingStatus


class FindingResponse(BaseModel):
    """Finding returned to the client."""

    model_config = ConfigDict(from_attributes=True)

    id: str
    tenant_id: str
    audit_id: str
    title: str
    description: str | None
    finding_type: str
    severity: str
    status: str
    status_changed_at: datetime | None
    clause_reference: str | None
    assignee_id: str | None
    assignee_name: str | None = None
    created_at: datetime
    updated_at: datetime


class FindingListResponse(BaseModel):
    """One page of findings for the caller's tenant."""

    items: list[FindingResponse]
    total: int
    skip: int
    limit: int
