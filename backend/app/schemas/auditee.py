from pydantic import BaseModel, ConfigDict


class AvailableAuditee(BaseModel):
    """A same-tenant auditee shown in the findings responsible filter."""

    model_config = ConfigDict(from_attributes=True)

    id: str
    full_name: str
