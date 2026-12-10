from datetime import date, datetime

from pydantic import BaseModel, ConfigDict, Field, model_validator


class AnalyzeRequest(BaseModel):
    model_config = ConfigDict(populate_by_name=True)

    from_: date = Field(alias="from")
    to: date
    question: str | None = Field(default=None, max_length=500)
    force_refresh: bool = False

    @model_validator(mode="after")
    def _check_range(self) -> AnalyzeRequest:
        if self.from_ > self.to:
            raise ValueError("'from' must be on or before 'to'")
        return self


class AnalyzeResponse(BaseModel):
    summary: str
    cached: bool
    generated_at: datetime
